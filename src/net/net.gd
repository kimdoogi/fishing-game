extends Node
## Multiplayer session: who is connected, the host-authoritative crew state, the
## boat, and everyone's avatars. See docs/design/multiplayer.md.
##
## Solo play is just a host nobody has joined: Godot's default OfflineMultiplayerPeer
## makes us peer 1 and the server, so every code path is the same.
##
## Crew state (money, hold, boat, upgrades, encyclopedia, chart) is owned by the
## host. A guest applies its own actions locally right away (so the UI answers at
## once) and sends the same action to the host; the host's snapshot then
## overwrites the guest's copy. Each player's body, fishing and hunger are their own.

signal roster_changed
signal session_started
signal session_ended(reason: String)
signal toast(text: String)
signal hook_answer(result: String)

const AvatarScript := preload("res://src/net/avatar.gd")
const Data := preload("res://src/data.gd")

const PORT := 24565
const MAX_PLAYERS := 4
const VERSION := 3
const BOAT_HZ := 20.0
const BODY_HZ := 15.0

var main: Node        # Main (game, boat, player, fishing, ocean, hud)
var my_key := ""      # steam id, or --name for local tests
var my_name := ""
var my_slot := 0
## peer id -> {"key", "name", "slot"}
var peers: Dictionary = {}
## player key -> personal dict (host only; saved with the crew)
var personal: Dictionary = {}
var ghost_visitors: Dictionary = {}
var helm_peer := 0    # who has the wheel (0 = nobody)
var in_session := false

var _avatars: Dictionary = {}     # peer id -> avatar node
var _crew_dirty := false
var _crew_t := 0.0
var _chart_t := 0.0
var _chart_sent := -1
var _boat_t := 0.0
var _body_t := 0.0
var _personal_t := 0.0
var _helm_wait := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _end("배에 오르지 못했다 (연결 실패)"))
	multiplayer.server_disconnected.connect(func() -> void: _end("방장이 항구로 돌아갔다"))


# --- Who am I ----------------------------------------------------------------

func is_host() -> bool:
	return multiplayer.is_server()


func online() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func me() -> int:
	return multiplayer.get_unique_id()


func player_count() -> int:
	return peers.size()


func name_of(peer: int) -> String:
	return peers.get(peer, {}).get("name", "선원")


# --- Starting and ending ------------------------------------------------------

## Host over a given peer (ENet for local tests, Steam for release). Solo = null peer.
func host(peer: MultiplayerPeer) -> void:
	if peer:
		multiplayer.multiplayer_peer = peer
	peers = {me(): {"key": my_key, "name": my_name, "slot": 0}}
	my_slot = 0
	in_session = true
	if not personal.has(my_key):
		personal[my_key] = main.game.personal_dict()
	main.game.changed.connect(_on_game_changed)
	roster_changed.emit()
	session_started.emit()


func host_local() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		return err
	host(peer)
	return OK


func join(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer


func join_local(address: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, PORT)
	if err != OK:
		return err
	join(peer)
	return OK


func leave() -> void:
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear_avatars()
	peers.clear()
	ghost_visitors.clear()
	in_session = false
	helm_peer = 0


func _end(reason: String) -> void:
	leave()
	session_ended.emit(reason)


# --- Joining handshake --------------------------------------------------------

func _on_connected() -> void:
	_hello.rpc_id(1, VERSION, my_key, my_name)


@rpc("any_peer", "reliable")
func _hello(version: int, key: String, pname: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION:
		_refuse.rpc_id(id, "게임 버전이 다르다 — 스팀에서 업데이트하자")
		return
	if peers.size() >= MAX_PLAYERS:
		_refuse.rpc_id(id, "배가 꽉 찼다 (최대 %d명)" % MAX_PLAYERS)
		return
	var used: Array = peers.values().map(func(p): return p["slot"])
	var slot := 0
	while used.has(slot):
		slot += 1
	peers[id] = {"key": key, "name": pname, "slot": slot}
	if not personal.has(key):
		personal[key] = {"fullness": 100.0, "snacks": {"kimbap": 1, "cup_noodle": 0}, "buffs": {}}
	_welcome.rpc_id(id, slot, main.game.crew_dict(true), _boat_state(), personal[key])
	_roster.rpc(peers)
	_say_all.rpc("%s 님이 배에 올랐다" % pname)


@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	_end(reason)


@rpc("authority", "reliable")
func _welcome(slot: int, crew: Dictionary, boat_state: Dictionary, mine: Dictionary) -> void:
	my_slot = slot
	in_session = true
	main.game.load_crew(crew)
	main.game.load_personal(mine)
	main.boat.puppet = true
	_apply_boat(boat_state, true)
	main.on_joined()
	session_started.emit()


@rpc("authority", "reliable", "call_local")
func _roster(list: Dictionary) -> void:
	peers = list
	# Drop avatars of people who left, make ones for newcomers.
	for id in _avatars.keys():
		if not peers.has(id):
			_avatars[id].queue_free()
			_avatars.erase(id)
	for id in peers:
		if id != me() and not _avatars.has(id):
			_make_avatar(id)
	roster_changed.emit()


func _on_peer_connected(_id: int) -> void:
	pass   # wait for _hello


func _on_peer_disconnected(id: int) -> void:
	if not is_host():
		return
	if peers.has(id):
		var pname: String = peers[id]["name"]
		peers.erase(id)
		ghost_visitors.erase(id)
		if helm_peer == id:
			helm_peer = 0
			main.boat.rudder = 0.0
			main.boat.row = 0.0
		_roster.rpc(peers)
		_say_all.rpc("%s 님이 내렸다" % pname)


# --- Crew state ---------------------------------------------------------------

func _on_game_changed() -> void:
	if is_host():
		_crew_dirty = true


@rpc("authority", "reliable")
func _crew(crew: Dictionary) -> void:
	main.game.load_crew(crew)


@rpc("authority", "unreliable_ordered")
func _chart(blob: String) -> void:
	main.game.load_chart(blob)


## Do a crew action. Locally at once (so menus answer immediately); the host does
## it for real. Returns the local result.
const SAVE_ACTIONS := ["rename_boat", "sell_all", "buy", "buy_boat", "discover", "buy_bait", "craft_bait", "record"]

func act(action: String, args: Array = []) -> Variant:
	var result: Variant = _apply(action, args, true)
	if not is_host():
		_request.rpc_id(1, action, args)
	elif action in SAVE_ACTIONS:
		main.request_save()
	return result


@rpc("any_peer", "reliable")
func _request(action: String, args: Array) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	_apply(action, args, false, id)
	_crew_dirty = true
	if action in SAVE_ACTIONS:
		main.request_save()


## `mine` = it is this machine's own player doing it (so personal effects apply here).
func _apply(action: String, args: Array, mine: bool, from := 1) -> Variant:
	var g: Node = main.game
	match action:
		"rename_boat":
			return g.rename_boat(args[0], args[1])
		"discover":
			g.discover(args[0])
		"buy_bait":
			return g.buy_bait(args[0])
		"craft_bait":
			return g.craft_bait(args[0], args[1])
		"sell_all":
			var got: int = g.sell_all()
			if is_host() and got > 0 and player_count() > 1:
				_say_all.rpc("%s  +%s원" % [name_of(from if not mine else me()), _commas(got)])
			return got
		"buy":
			return g.buy(args[0])
		"buy_boat":
			return g.buy_boat(args[0])
		"buy_snack":
			if mine:
				return g.buy_snack(args[0])
			var price: int = Data.SNACKS[args[0]]["price"]
			if g.money < price:
				return false
			g.money -= price
			g.changed.emit()
			return true
		"catch":
			# [fish id, cm, price, variant]
			var fish := Data.fish_by_id(args[0])
			return g.add_catch(fish, float(args[1]), int(args[2]), args[3])
		"record":
			var fish := Data.fish_by_id(args[0])
			var rec: Dictionary = g.record(fish, float(args[1]), args[2])
			if is_host():
				var who := name_of(me() if mine else from)
				var tag := ""
				for v in Data.VARIANTS:
					if v[0] == args[2]:
						tag = v[1] + " "
				if player_count() > 1:
					_say_all.rpc("%s  %s%s %dcm!" % [who, tag, fish["name"], int(args[1])])
				if not mine:
					_show_catch.rpc(from, args[0], float(args[1]), args[2])
			return rec
		"eat":
			# [food id, [hold items]]
			if mine:
				return g.eat(args[0], args[1])
			g.remove_items(args[1])
			return {}
		"nap":
			if mine:
				g.nap()
			else:
				g.stamina = g.stamina_max()
				g.changed.emit()
			return true
		"tow":
			if main.regions.ghost_ship.tied:
				return 0
			var fee: int = g.pay_tow()
			if is_host():
				main.boat.return_to_berth()
				_say_all.rpc("견인 완료  -%d원" % fee)
			return fee
	return null


func resolve_hook(pos: Vector3, bait: String, near_ghost: bool) -> String:
	if is_host():
		return _roll_hook(pos, bait, near_ghost)
	_request_hook.rpc_id(1, pos, bait, near_ghost)
	return await hook_answer


func _roll_hook(pos: Vector3, bait: String, near_ghost: bool) -> String:
	var result: String = main.game.hook_result(Data.zone_at(pos), bait, near_ghost)
	main.request_save()
	return result


@rpc("any_peer", "reliable")
func _request_hook(pos: Vector3, bait: String, near_ghost: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if is_host() and peers.has(sender):
		_hook_reply.rpc_id(sender, _roll_hook(pos, bait, near_ghost))


@rpc("authority", "reliable")
func _hook_reply(result: String) -> void:
	hook_answer.emit(result)


@rpc("authority", "reliable", "call_local")
func _say_all(text: String) -> void:
	toast.emit(text)


@rpc("authority", "reliable", "call_local")
func _show_catch(peer: int, fish_id: String, cm: float, variant: String) -> void:
	if _avatars.has(peer):
		_avatars[peer].show_catch(fish_id, cm, variant)


# --- Boat ---------------------------------------------------------------------

func _boat_state() -> Dictionary:
	var b: Node3D = main.boat
	return {
		"p": [b.global_position.x, b.global_position.z], "y": b.yaw, "s": b.speed, "g": b.gear,
		"e": b.engine, "m": b.moored, "r": b.rudder, "o": b.row, "h": helm_peer,
		"f": main.game.fuel, "st": main.game.stamina, "t": main.ocean.time, "hull": b.hull_id,
		"ghost_phase": main.regions.ghost_ship.phase, "tied": main.regions.ghost_ship.tied, "side": main.regions.ghost_ship.dock_side,
	}


@rpc("authority", "unreliable_ordered")
func _boat(state: Dictionary) -> void:
	_apply_boat(state, false)


func _apply_boat(st: Dictionary, snap: bool) -> void:
	var b: Node3D = main.boat
	if st["hull"] != b.hull_id:
		return   # the crew snapshot will swap the hull first
	var ship: Node3D = main.regions.ghost_ship
	ship.dock_side = st["side"]
	ship.tied = st["tied"]
	ship.phase = st["ghost_phase"]
	ship.update_pose()
	b.net_target(Vector3(st["p"][0], 0.0, st["p"][1]), st["y"], st["s"], snap)
	b.gear = st["g"]
	b.engine = st["e"]
	b.moored = st["m"]
	if helm_peer != me() or st["h"] != me():
		b.rudder = st["r"]
		b.row = st["o"]
	helm_peer = st["h"]
	main.game.fuel = st["f"]
	main.game.stamina = st["st"]
	# Keep the waves in step with the host's ocean.
	var drift: float = st["t"] - main.ocean.time
	if snap or absf(drift) > 2.0:
		main.ocean.time = st["t"]
	else:
		main.ocean.time += drift * 0.1


## Engine, gears, mooring and the like. The host runs them; guests ask.
func boat_cmd(cmd: String, arg := 0) -> void:
	if is_host():
		_boat_cmd_here(cmd, arg, 1)
	else:
		_boat_cmd.rpc_id(1, cmd, arg)


@rpc("any_peer", "reliable")
func _boat_cmd(cmd: String, arg: int) -> void:
	if is_host():
		_boat_cmd_here(cmd, arg, multiplayer.get_remote_sender_id())


func _boat_cmd_here(cmd: String, arg: int, who: int) -> void:
	var b: Node3D = main.boat
	var ship: Node3D = main.regions.ghost_ship
	if cmd == "tie":
		if not b.has_boat() or ship.tied or not main.regions.near_ghost(b.global_position, 42):
			return
		b.moor()
		b.moored = false
		b.speed = 0
		helm_peer = 0
		main.player.at_helm = false
		ship.dock_side = 1.0 if ship.to_local(b.global_position).x > 0 else -1.0
		ship.tied = true
		ship.update_pose()
		return
	if ship.tied:
		match cmd:
			"untie":
				if ghost_visitors.is_empty():
					ship.tied = false
				else:
					if who == me():
						toast.emit("선원이 유령선에 남아 있다")
					else:
						_ghost_notice.rpc_id(who)
			"board_ghost", "return_ship":
				var boarding := cmd == "board_ghost"
				if boarding == ghost_visitors.has(who):
					return
				if boarding:
					_claim_here(false, who)
					ghost_visitors[who] = true
				else:
					ghost_visitors.erase(who)
				if who == me():
					main.cross_gangway(boarding)
				else:
					_cross.rpc_id(who, boarding, ship.phase, ship.dock_side)
		return
	match cmd:
		"engine":
			b.toggle_engine()
		"shift":
			b.shift(arg)
		"stop":
			b.gear = 0
		"moor":
			b.moor()


@rpc("authority", "reliable")
func _cross(boarding: bool, phase: float, side: float) -> void:
	var ship: Node3D = main.regions.ghost_ship
	ship.tied = true
	ship.dock_side = side
	ship.phase = phase
	ship.update_pose()
	main.cross_gangway(boarding)


@rpc("authority", "reliable")
func _ghost_notice() -> void:
	toast.emit("선원이 유령선에 남아 있다")


## Ask for (or give up) the wheel. Returns false if someone else has it.
func claim_helm(take: bool) -> bool:
	if is_host():
		return _claim_here(take, 1)
	if take and helm_peer != 0 and helm_peer != me():
		return false
	_claim.rpc_id(1, take)
	if take:
		_helm_wait = 1.0
	return true


@rpc("any_peer", "reliable")
func _claim(take: bool) -> void:
	if is_host():
		_claim_here(take, multiplayer.get_remote_sender_id())


func _claim_here(take: bool, who: int) -> bool:
	if take:
		if helm_peer != 0 and helm_peer != who and peers.has(helm_peer):
			return false
		helm_peer = who
	elif helm_peer == who:
		helm_peer = 0
		main.boat.rudder = 0.0
		main.boat.row = 0.0
	return true


@rpc("any_peer", "unreliable_ordered")
func _controls(rudder: float, row: float) -> void:
	if is_host() and multiplayer.get_remote_sender_id() == helm_peer:
		main.boat.rudder = rudder
		main.boat.row = row


# --- Bodies -------------------------------------------------------------------

@rpc("any_peer", "unreliable_ordered")
func _body(state: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _avatars.has(id):
		_avatars[id].apply(state)
	# The host fills in the chart wherever anyone is.
	if is_host():
		var p: Vector3 = _avatars[id].global_position if _avatars.has(id) else Vector3.ZERO
		main.game.reveal(Vector2(p.x, p.z))


func mark_high_bait_seen() -> void:
	main.game.seen_high_bait = true
	if is_host():
		main.request_save()
	else:
		_personal.rpc_id(1, main.game.personal_dict())


@rpc("any_peer", "reliable")
func _personal(d: Dictionary) -> void:
	if is_host():
		var id := multiplayer.get_remote_sender_id()
		if peers.has(id):
			var key: String = peers[id]["key"]
			if d.get("seen_high_bait", false) and not personal.get(key, {}).get("seen_high_bait", false):
				main.request_save()
			personal[key] = d


func _make_avatar(id: int) -> void:
	var a: Node3D = AvatarScript.new()
	a.name = "Avatar%d" % id
	a.boat = main.boat
	a.ocean = main.ocean
	a.setup(peers[id]["name"], peers[id]["slot"])
	main.add_child(a)
	_avatars[id] = a


func _clear_avatars() -> void:
	for a in _avatars.values():
		a.queue_free()
	_avatars.clear()


func avatars() -> Array:
	return _avatars.values()


# --- Per frame ----------------------------------------------------------------

func _process(dt: float) -> void:
	if not in_session or not online():
		return
	var p: Node3D = main.player
	if is_host():
		_crew_t -= dt
		if _crew_dirty and _crew_t <= 0.0:
			_crew_dirty = false
			_crew_t = 0.15
			_crew.rpc(main.game.crew_dict(false))
		_chart_t -= dt
		if _chart_t <= 0.0:
			_chart_t = 5.0
			if main.game.explored_version != _chart_sent:
				_chart_sent = main.game.explored_version
				_chart.rpc(main.game.chart_blob())
		_boat_t -= dt
		if _boat_t <= 0.0:
			_boat_t = 1.0 / BOAT_HZ
			_boat.rpc(_boat_state())
		# Keep the host's own personal record fresh for saving.
		personal[my_key] = main.game.personal_dict()
	else:
		# The wheel: if the host gave it to someone else, step back.
		_helm_wait = maxf(0.0, _helm_wait - dt)
		if p.at_helm and _helm_wait <= 0.0 and helm_peer != me():
			p.at_helm = false
			p.say("%s 님이 키를 잡고 있다" % name_of(helm_peer))
		if p.at_helm:
			_controls.rpc_id(1, main.boat.rudder, main.boat.row)
		_personal_t -= dt
		if _personal_t <= 0.0:
			_personal_t = 5.0
			_personal.rpc_id(1, main.game.personal_dict())
	_body_t -= dt
	if _body_t <= 0.0:
		_body_t = 1.0 / BODY_HZ
		_body.rpc(_body_state())


func _body_state() -> Dictionary:
	var p: Node3D = main.player
	var pos: Vector3 = p.local_position() if p.aboard else p.body.global_position
	var d := {
		"a": p.aboard, "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"y": snappedf(p.look_yaw, 0.01), "h": p.at_helm,
		"v": snappedf(Vector2(p.body.velocity.x, p.body.velocity.z).length(), 0.1),
	}
	d.merge(main.fishing.net_view())
	return d


func _commas(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
