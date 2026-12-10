extends Node3D
## Prototype bootstrap: builds the world in code so there is one place to read.
##
## Debug flags (after `--` on the command line):
##   --shot=PATH      save a screenshot to PATH after --frames frames, then quit
##   --frames=N       frames to wait before the screenshot (default 150)
##   --look=YAW,PITCH first-person look direction in degrees
##   --ext=X,Y,Z      use an outside camera at this offset from the boat
##   --waves=X        wave height multiplier
##   --aboard         start on the boat instead of on the quay
##   --helm           start at the wheel
##   --gear=N         start with the engine running in gear N (-1..3), boat under way
##   --rudder=X       start with the rudder at X (-1..1)
##   --colliders      draw the deck colliders over the boat model
##   --scene=WHAT     put the rod in a moment: charge, bite, fight
##   --fish=INDEX,CM  start already holding a catch (index into Data.FISH)
##   --caught=N       mark the first N species as caught in the encyclopedia
##   --open=WHAT      open an overlay: market, shop, map, dex
##   --money=N        start with N won
##   --at=ZONE[,DX,DZ] put the boat (with you on deck) in a zone, e.g. --at=coral
##   --boat=ID        own this boat from the start (rowboat, motorboat, trawler)
##   --hold=N         start with N random fish in the hold
##   --peek           start leaning over the live-well
##   --upgrade=KEY,LV set an upgrade level, e.g. --upgrade=hull,3
##   --selftest       drive the game with synthetic input, print results, quit

const OceanScript := preload("res://src/ocean/ocean.gd")
const BoatScript := preload("res://src/boat/boat.gd")
const PlayerScript := preload("res://src/player/player.gd")
const FishingScript := preload("res://src/fishing/fishing.gd")
const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")
const HarborScript := preload("res://src/harbor.gd")
const GameScript := preload("res://src/game.gd")
const MenuScript := preload("res://src/ui/menu.gd")
const HudScript := preload("res://src/ui/hud.gd")
const ChartScript := preload("res://src/ui/chart.gd")
const DexScript := preload("res://src/ui/dex.gd")
const ThumbsScript := preload("res://src/ui/thumbs.gd")
const TankScript := preload("res://src/world/hold_tank.gd")
const RegionsScript := preload("res://src/world/regions.gd")
const AtmosphereScript := preload("res://src/world/atmosphere.gd")
const TRADE_REACH := 4.5

var ocean: Node3D
var boat: Node3D
var player: Node3D
var fishing: Node3D
var harbor: Node3D
var game: Node
var hud: CanvasLayer
var menu: CanvasLayer
var chart: CanvasLayer
var dex: CanvasLayer
var thumbs: Node
var dock_tank: Node3D
var boat_tank: Node3D
var _reveal_t := 0.0
var _was_moored := true
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var regions: Node3D
var atmosphere: Node3D

var _buoy: Node3D
var _shark: Node3D
var _shark_ang := 0.0

var _shot_path := ""
var _shot_frames := 150
var _frame := 0
var _ext_cam: Camera3D
var _ext_offset := Vector3.ZERO


func _ready() -> void:
	_setup_input()
	_setup_environment()

	game = GameScript.new()
	game.name = "Game"
	add_child(game)
	game.bonus_fish = ["전갱이", "고등어", "우럭", "참돔"].pick_random()

	ocean = OceanScript.new()
	ocean.name = "Ocean"
	ocean.process_priority = -20
	add_child(ocean)

	boat = BoatScript.new()
	boat.name = "Boat"
	boat.ocean = ocean
	boat.game = game
	boat.process_priority = -10
	boat.gate = func(p: Vector3) -> String: return game.zone_block(Data.zone_at(p))
	add_child(boat)
	boat_tank = TankScript.new()
	boat_tank.name = "BoatTank"
	boat.add_child(boat_tank)
	boat.set_hull(game.boat)
	_fit_boat_tank()

	regions = RegionsScript.new()
	regions.name = "Regions"
	regions.ocean = ocean
	add_child(regions)

	atmosphere = AtmosphereScript.new()
	atmosphere.name = "Atmosphere"
	atmosphere.env = env
	atmosphere.sky_mat = sky_mat
	atmosphere.sun = sun
	atmosphere.ocean = ocean
	add_child(atmosphere)

	harbor = HarborScript.new()
	harbor.name = "Harbor"
	harbor.ocean = ocean
	add_child(harbor)

	player = PlayerScript.new()
	player.name = "Player"
	player.boat = boat
	player.respawn_point = harbor.spawn_point
	player.pier_exit = harbor.pier_exit
	player.look_yaw = harbor.spawn_yaw
	add_child(player)

	fishing = FishingScript.new()
	fishing.name = "Fishing"
	fishing.player = player
	fishing.ocean = ocean
	fishing.game = game
	player.add_child(fishing)

	thumbs = ThumbsScript.new()
	thumbs.name = "Thumbs"
	add_child(thumbs)

	hud = HudScript.new()
	hud.thumbs = thumbs
	hud.name = "Hud"
	hud.game = game
	hud.player = player
	hud.boat = boat
	hud.fishing = fishing
	add_child(hud)

	menu = MenuScript.new()
	menu.name = "Menu"
	menu.game = game
	menu.player = player
	menu.thumbs = thumbs
	add_child(menu)

	chart = ChartScript.new()
	chart.name = "Chart"
	chart.game = game
	chart.player = player
	chart.boat = boat
	chart.thumbs = thumbs
	add_child(chart)

	dex = DexScript.new()
	dex.name = "Dex"
	dex.game = game
	dex.player = player
	dex.thumbs = thumbs
	add_child(dex)

	game.changed.connect(_on_game_changed)
	boat.bumped.connect(_on_bumped)
	boat.blocked.connect(func(reason: String) -> void: player.say(reason))
	boat.ran_dry.connect(_on_ran_dry)
	player.find_tank = _near_tank
	_setup_scenery()
	_parse_args()
	# Grab the mouse straight away; Esc frees it and a click grabs it again.
	if _shot_path == "" and not _overlay_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("sprint", KEY_SHIFT)
	_add_key("interact", KEY_E)
	_add_key("engine", KEY_R)
	_add_key("rod", KEY_Q)
	_add_key("map", KEY_M)
	_add_key("dex", KEY_TAB)
	_add_key("tow", KEY_T)


func _setup_environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.52, 0.90)
	sky_mat.sky_horizon_color = Color(0.72, 0.90, 0.97)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color(0.72, 0.90, 0.97)
	sky_mat.ground_bottom_color = Color(0.10, 0.45, 0.60)
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.90, 0.97)
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.4
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 145.0, 0.0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_blur = 1.2
	add_child(sun)


func _setup_scenery() -> void:
	# The cooler on the pier: where catches go before there is a boat.
	dock_tank = TankScript.new()
	dock_tank.name = "DockTank"
	dock_tank.size = Vector3(0.9, 0.55, 0.6)
	dock_tank.style = "cooler"
	add_child(dock_tank)
	dock_tank.global_position = Vector3(6.7, HarborScript.GROUND_Y, 3.5)
	dock_tank.rotation.y = PI * 0.5

	var island := Assets.load_fitted("island_village", 260.0)
	if island:
		island.position = Vector3(Data.ISLAND.x, -3.0, Data.ISLAND.y)
		island.rotation_degrees.y = 150.0
		add_child(island)

	_buoy = Assets.load_fitted("buoy", 2.6)
	if _buoy:
		_buoy.position = Vector3(-22.0, 0.0, -34.0)
		add_child(_buoy)

	_shark = Assets.load_fitted("shark", 4.2)
	if _shark:
		add_child(_shark)



func _play_loop(model: Node3D, anim: String) -> void:
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation(anim):
		ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		ap.play(anim)


func _fit_boat_tank() -> void:
	boat_tank.visible = boat.has_boat()
	if not boat.has_boat():
		return
	boat_tank.configure(boat.hull["tank_size"], "cooler" if boat.rowing else "glass")
	boat_tank.position = boat.tank_local


## The live-well within reach, if any.
func _near_tank() -> Node3D:
	var here: Vector3 = player.body.global_position
	if player.aboard and boat.has_boat():
		var local: Vector3 = player.local_position()
		var d := Vector2(local.x - boat.tank_local.x, local.z - boat.tank_local.z).length()
		return boat_tank if d < 1.5 else null
	var dd := Vector2(here.x - dock_tank.global_position.x, here.z - dock_tank.global_position.z).length()
	return dock_tank if dd < 1.6 else null


func give_boat(id: String) -> void:
	game.boat = id
	game.fuel = game.fuel_max()
	game.stamina = game.stamina_max()
	boat.set_hull(id)
	_fit_boat_tank()
	game.changed.emit()


func _on_ran_dry(what: String) -> void:
	if what == "fuel":
		player.say("연료가 바닥났다! [T]로 구조 요청 (견인비 %d원)" % game.tow_fee())
	else:
		player.say("팔이 떨어질 것 같다… 잠깐 쉬면 회복된다. 급하면 [T] 구조 요청")


func _tow() -> void:
	var fee: int = game.pay_tow()
	boat.return_to_berth()
	player.at_helm = false
	player._place(true, BoatScript.GHOST_ORIGIN + boat.spawn_local)
	player.say("털보네 견인선이 항구까지 끌어 줬다. 견인비 %d원" % fee)


func _overlay_open() -> bool:
	return menu.is_open or chart.is_open or dex.is_open


func _toggle(o: CanvasLayer) -> void:
	if o.is_open:
		o.close()
	elif not _overlay_open() and fishing.state != FishingScript.State.BITE \
			and fishing.state != FishingScript.State.FIGHT:
		o.open()


func _input(event: InputEvent) -> void:
	if player.peeking() and (event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")):
		player.peek_tank = null
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("tow") and player.aboard and boat.has_boat() and not boat.moored \
			and not _overlay_open():
		_tow()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map"):
		_toggle(chart)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dex"):
		_toggle(dex)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _overlay_open() and player.input_enabled \
			and not fishing.busy():
		if _near(harbor.market_point):
			menu.open("market")
			get_viewport().set_input_as_handled()
		elif _near(harbor.shop_point):
			menu.open("shop")
			get_viewport().set_input_as_handled()


func _near(point: Vector3) -> bool:
	if player.aboard:
		return false
	var d: Vector3 = player.body.global_position - point
	d.y = 0.0
	return d.length() < TRADE_REACH


func _on_bumped(strength: float) -> void:
	player.shake(clampf(strength * 0.12, 0.15, 0.8))
	player.say("쿵! 배가 부딪쳤다")


func _on_game_changed() -> void:
	boat.speed_mult = 1.0 + 0.25 * game.level("engine")
	# A new boat was bought: swap it in at the berth.
	if game.boat != boat.hull_id:
		if player.aboard:
			player.at_helm = false
			player._place(false, harbor.pier_exit)
		boat.set_hull(game.boat)
		_fit_boat_tank()


func _hint() -> String:
	if _overlay_open() or player.at_helm:
		return ""
	if fishing.busy():
		return fishing.status
	if player.peeking():
		return "[E] 그만 보기"
	if _near_tank():
		return "[E] 어창 들여다보기  (%d/%d)" % [game.hold.size(), game.hold_capacity()]
	if player.aboard and boat.has_boat() and not boat.moored and \
			((boat.rowing and game.stamina <= 0.0) or (not boat.rowing and game.fuel <= 0.0)):
		return "[T] 구조 요청  (견인비 %d원)" % game.tow_fee()
	if player.near_helm():
		return "[E] 노 잡기" if boat.rowing else "[E] 키 잡기"
	if _near(harbor.market_point):
		return "[E] 수산시장 — 물고기 팔기 (어창 %d마리)" % game.hold.size()
	if _near(harbor.shop_point):
		return "[E] 낚시점 — 장비·배 업그레이드"
	if player.can_board():
		return "[E] 배에 타기"
	if player.can_disembark():
		return "[E] 부두에 내리기"
	return fishing.status


func _process(dt: float) -> void:
	if _ext_cam:
		_ext_cam.global_position = boat.global_position + _ext_offset
		_ext_cam.look_at(boat.global_position + Vector3(0.0, 1.5, 0.0))

	if _buoy:
		_buoy.position.y = ocean.get_height(_buoy.position.x, _buoy.position.z) - 0.5
	if _shark:
		# Lazy circle, dorsal fin just breaking the surface. Stays outside the
		# breakwater until the boat comes out to it.
		_shark_ang += dt * 0.22
		var c := Vector3(-30.0, 0.0, -150.0)
		if boat.global_position.z < -110.0:
			c = boat.global_position
		var sp := Vector3(c.x + cos(_shark_ang) * 15.0, 0.0, c.z + sin(_shark_ang) * 15.0)
		sp.y = ocean.get_height(sp.x, sp.z) - 1.5
		_shark.position = sp
		_shark.rotation.y = -_shark_ang

	# Fill in the chart where we have been, and drop breadcrumbs behind the boat.
	_reveal_t -= dt
	if _reveal_t <= 0.0:
		_reveal_t = 0.4
		var here: Vector3 = player.global_position
		game.reveal(Vector2(here.x, here.z))
		if not boat.moored:
			game.add_trail(Vector2(boat.global_position.x, boat.global_position.z))

	# Live-wells show what is in the hold.
	dock_tank.show_items(game.hold)
	if boat.has_boat():
		boat_tank.show_items(game.hold)
	# Back at the berth: top up the tank and rest the arms.
	if boat.has_boat() and boat.moored and not _was_moored:
		var r: Array = game.refuel()
		if r[0] > 0.05:
			player.say("주유 %.1f분 — %d원" % [r[0], r[1]])
	_was_moored = boat.moored
	hud.peek_open = player.peeking()

	hud.hint_text = _hint()
	hud.message_text = fishing.message if fishing.message != "" else player.notice
	hud.set_overlay_open(_overlay_open())

	if _shot_path != "":
		_frame += 1
		if _frame == _shot_frames:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_shot_path)
			get_tree().quit()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		var key := kv[0]
		var val := kv[1] if kv.size() > 1 else ""
		match key:
			"--shot":
				_shot_path = val
				player.input_enabled = false
			"--frames":
				_shot_frames = int(val)
			"--money":
				game.money = int(val)
			"--caught":
				for i in int(val):
					var f: Dictionary = Data.FISH[i]
					game.record(f, lerpf(f["min"], f["max"], 0.6))
					game.record(f, lerpf(f["min"], f["max"], 0.3))
			"--open":
				if val == "boats":
					menu._tab = "boats"
					menu.open("shop")
				elif val == "market" or val == "shop":
					for i in 5:
						var f: Dictionary = Data.FISH[i % 4]
						game.add_catch(f, f["min"] + 6.0 * i, f["price"] + 15 * i)
					menu.open(val)
				elif val == "map":
					chart.open()
				elif val == "dex":
					dex.open()
			"--selftest":
				_selftest()
			"--boat":
				give_boat(val)
			"--upgrade":
				var u := val.split(",")
				game.levels[u[0]] = int(u[1])
				game.changed.emit()
			"--hold":
				var rng := RandomNumberGenerator.new()
				rng.seed = 3
				for i in int(val):
					var f: Dictionary = Data.FISH[rng.randi_range(0, Data.FISH.size() - 2)]
					var v: String = ["normal", "normal", "normal", "giant", "gold", "rainbow"][i % 6]
					game.add_catch(f, lerpf(f["min"], f["max"], rng.randf()), f["price"], v)
			"--peek":
				player.peek_tank = boat_tank if player.aboard and boat.has_boat() else dock_tank
			"--aboard":
				player._place(true, BoatScript.GHOST_ORIGIN + boat.spawn_local)
				player.look_yaw = 0.0
			"--helm":
				player._place(true, BoatScript.GHOST_ORIGIN + boat.helm_local)
				player.at_helm = true
				player.look_yaw = 0.0
				player.look_pitch = -0.12
			"--gear":
				boat.moored = false
				boat.engine = BoatScript.EngineState.ON
				boat.gear = int(val)
				boat.speed = BoatScript.GEAR_SPEED[boat.gear + 1] * boat.max_speed
			"--rudder":
				boat.rudder = float(val)
			"--waves":
				atmosphere.wave_override = float(val)
			"--at":
				var at := val.split(",")
				var c: Vector2 = Data.ZONES[at[0]].get("center", Vector2(0.0, -300.0))
				if at.size() >= 3:
					c += Vector2(float(at[1]), float(at[2]))
				boat.moored = false
				boat.global_position = Vector3(c.x, 0.0, c.y)
				player._place(true, BoatScript.GHOST_ORIGIN + boat.spawn_local)
				player.look_yaw = 0.0
			"--look":
				var parts := val.split(",")
				player.look_yaw = deg_to_rad(float(parts[0]))
				if parts.size() > 1:
					player.look_pitch = deg_to_rad(float(parts[1]))
			"--colliders":
				boat.show_colliders()
			"--scene":
				fishing.debug_scene(val)
			"--fish":
				var f := val.split(",")
				fishing.debug_land(int(f[0]), float(f[1]), f[2] if f.size() > 2 else "normal")
			"--ext":
				var p := val.split(",")
				_ext_offset = Vector3(float(p[0]), float(p[1]), float(p[2]))
				_ext_cam = Camera3D.new()
				_ext_cam.fov = 60.0
				_ext_cam.far = 8000.0
				add_child(_ext_cam)
				_ext_cam.make_current()


## Synthetic input helpers: these go through Input exactly like a real keyboard/mouse.
func _tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await get_tree().physics_frame


func _mouse(button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(e)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _selftest() -> void:
	await _wait(0.6)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Start of the ladder: no boat, fish from the pier, save up for a rowboat.
	player._place(false, harbor.pier_exit)
	await _wait(0.2)
	print("SELFTEST no_boat can_board=", player.can_board(), " hold_cap=", game.hold_capacity())
	game.money = 1000
	print("SELFTEST buy_rowboat=", game.buy_boat("rowboat"), " money=", game.money)
	await _wait(0.3)
	print("SELFTEST boat_now=", boat.hull_id, " can_board=", player.can_board(), " cap=", game.hold_capacity(),
		" island_block='", game.zone_block("island"), "'")
	await _tap("interact")
	player._place(true, BoatScript.GHOST_ORIGIN + boat.helm_local + Vector3(0.0, 0.0, -0.3))
	await _wait(0.2)
	await _tap("interact")
	print("SELFTEST at_oars=", player.at_helm, " hint=", hud.hint_text)
	Input.action_press("move_forward")
	await _wait(3.0)
	Input.action_release("move_forward")
	print("SELFTEST rowing knots=", snappedf(boat.knots(), 0.1), " stamina=", snappedf(game.stamina, 0.01),
		" moored=", boat.moored)
	await _tap("tow")
	await _wait(0.2)
	print("SELFTEST towed moored=", boat.moored, " aboard=", player.aboard, " at_helm=", player.at_helm)
	# Lean over the live-well.
	for i in 3:
		game.add_catch(Data.FISH[i], 30.0, 100)
	player._place(true, BoatScript.GHOST_ORIGIN + boat.tank_local + Vector3(0.5, 0.05, 0.4))
	await _wait(0.3)
	print("SELFTEST tank_hint=", hud.hint_text)
	await _tap("interact")
	await _wait(0.4)
	print("SELFTEST peeking=", player.peeking(), " fish_in_tank=", boat_tank._fish.size())
	await _tap("interact")
	await _wait(0.2)
	print("SELFTEST peek_closed=", not player.peeking())
	game.hold.clear()
	player._place(false, harbor.pier_exit)
	await _wait(0.2)
	give_boat("trawler")
	await _wait(0.3)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var yaw0: float = player.look_yaw
	for i in 12:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(30.0, 0.0)
		ev.position = get_viewport().get_visible_rect().size * 0.5
		Input.parse_input_event(ev)
		await get_tree().process_frame
	print("SELFTEST mouse_look turned_rad=", snappedf(player.look_yaw - yaw0, 0.001))

	# Fish from the pier: take the rod out, cast at the harbour, strike, fight.
	player._place(false, harbor.pier_exit + Vector3(0.0, 0.0, -9.0))
	player.look_yaw = deg_to_rad(10.0)
	player.look_pitch = 0.05
	await _wait(0.3)
	await _tap("rod")
	print("SELFTEST rod_out=", fishing.rod_out, " hint=", hud.hint_text)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _wait(0.7)
	print("SELFTEST charging=", fishing.state == FishingScript.State.CHARGING,
		" cast_ok=", fishing.cast_ok, " preview_m=", int(fishing.cast_dist))
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _wait(2.0)
	print("SELFTEST float_in_water=", fishing.state == FishingScript.State.WAITING)
	fishing._nibbles = 0
	fishing._timer = 0.0
	await _wait(0.2)
	print("SELFTEST bite=", fishing.state == FishingScript.State.BITE)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await get_tree().process_frame
	await get_tree().process_frame
	print("SELFTEST hooked=", fishing.state == FishingScript.State.FIGHT, " heft=", fishing.heft)
	# Play the fight the way the HUD says to: lean against the run, ease off when red.
	var t := 0.0
	var reeling := true
	var feet_locked := true
	while fishing.state == FishingScript.State.FIGHT and t < 60.0:
		feet_locked = feet_locked and player.locked
		var want_reel: bool = fishing.stamina <= 0.0 or fishing.tension < 0.72
		if want_reel != reeling:
			_mouse(MOUSE_BUTTON_LEFT, want_reel)
			reeling = want_reel
		Input.action_release("move_left")
		Input.action_release("move_right")
		if fishing.stamina > 0.0:
			Input.action_press("move_left" if fishing.pull_dir > 0 else "move_right")
		await get_tree().process_frame
		t += get_process_delta_time()
	_mouse(MOUSE_BUTTON_LEFT, false)
	Input.action_release("move_left")
	Input.action_release("move_right")
	print("SELFTEST fight_result=", "landed" if fishing.state == FishingScript.State.LANDED else fishing.message,
		" secs=", snappedf(t, 0.1), " feet_locked_during_fight=", feet_locked)
	if fishing.state == FishingScript.State.LANDED:
		var cname: String = fishing.catch_info["name"]
		await _tap("interact")
		print("SELFTEST stored=", game.hold.size(), " dex_entries=", game.dex.size(), " species=", cname,
			" state_after=", fishing.state, " msg=", fishing.message)

	# Overlays.
	await _tap("map")
	print("SELFTEST chart_open=", chart.is_open, " mouse_free=", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	if chart.is_open:
		var map: Control = chart._map
		var start: Vector2 = map.center
		Input.action_press("move_forward")
		await _wait(0.2)
		Input.action_release("move_forward")
		print("SELFTEST chart_keyboard_north=", map.center.y < start.y)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = map.get_global_rect().get_center()
		get_viewport().push_input(click, true)
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		drag.relative = Vector2(40.0, 0.0)
		drag.position = click.position + drag.relative
		get_viewport().push_input(drag, true)
		click.position = drag.position
		click.pressed = false
		get_viewport().push_input(click, true)
		print("SELFTEST chart_drag_west=", map.center.x < start.x)
		var unseen := Vector2(0, -2800)
		var mini: Control = chart._overview
		click.position = mini.global_position + (unseen - game.MAP_MIN) / (game.MAP_MAX - game.MAP_MIN) * mini.size
		click.pressed = true
		get_viewport().push_input(click, true)
		click.pressed = false
		get_viewport().push_input(click, true)
		print("SELFTEST chart_overview_jump=", map.center.distance_to(unseen) < game.CELL, " still_unseen=", not game.seen(unseen))
		chart._zoom(0.8, map.size * 0.25)
		chart._fit_chart()
		var view := Rect2(Vector2.ZERO, map.size)
		print("SELFTEST chart_fits=", view.has_point(map.w2s(game.MAP_MIN.x, game.MAP_MIN.y))
			and view.has_point(map.w2s(game.MAP_MAX.x, game.MAP_MAX.y)))
	await _tap("map")
	await _tap("dex")
	print("SELFTEST dex_open=", dex.is_open, " chart_closed=", not chart.is_open)
	await _tap("dex")
	print("SELFTEST overlays_closed=", not _overlay_open(), " player_free=", player.input_enabled)

	# Board, take the wheel, start the engine, go.
	await _tap("rod")
	player._place(false, harbor.pier_exit)
	await _wait(0.2)
	await _tap("interact")
	player._place(true, BoatScript.GHOST_ORIGIN + boat.helm_local + Vector3(0.0, 0.0, -0.6))
	await _wait(0.2)
	await _tap("interact")
	print("SELFTEST at_helm=", player.at_helm, " moored=", boat.moored)
	await _tap("move_forward")
	print("SELFTEST gear_without_engine=", boat.gear, " speed=", snappedf(boat.speed, 0.01))
	boat.gear = 0
	await _tap("engine")
	await _wait(1.4)
	print("SELFTEST engine_running=", boat.running())
	for i in 3:
		await _tap("move_forward")
	for i in 8:
		await _wait(0.5)
		print("SELFTEST  t=", (i + 1) * 0.5, " pos=", boat.global_position.snappedf(0.1), " kn=", snappedf(boat.knots(), 0.1),
			" gear=", boat.gear, " helm=", player.at_helm, " rudder=", snappedf(boat.rudder, 0.01))
	print("SELFTEST fuel_after_run=", snappedf(game.fuel, 0.01), "/", game.fuel_max())
	print("SELFTEST gear=", boat.gear_name(), " knots=", snappedf(boat.knots(), 0.1),
		" moored=", boat.moored, " heading=", int(boat.heading()))
	await _tap("jump")
	await _wait(3.0)
	print("SELFTEST all_stop gear=", boat.gear_name(), " knots=", snappedf(boat.knots(), 0.1))
	await _tap("engine")
	print("SELFTEST engine_off=", not boat.running())
	get_tree().quit()
