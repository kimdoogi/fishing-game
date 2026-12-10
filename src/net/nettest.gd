extends Node
## Two-window network test (local ENet). Run a host and a guest:
##   godot --path . -- --host --slot=2 --name=방장 --nettest=host
##   godot --path . -- --join --name=손님 --nettest=guest
## Each prints NETTEST lines; see docs/wiki/testing.md.

const BoatScript := preload("res://src/boat/boat.gd")
const Data := preload("res://src/data.gd")

var main: Node
var role := ""


func _ready() -> void:
	if role == "host":
		_host()
	else:
		_guest()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func _host() -> void:
	var net: Node = main.net
	main.give_boat("trawler")
	main.game.money = 5000
	main.game.changed.emit()
	print("NETTEST host ready online=", net.online(), " is_host=", net.is_host())
	var joined: bool = await _until(func(): return net.peers.size() >= 2, 30.0)
	print("NETTEST host joined=", joined, " peers=", net.peers.values().map(func(p): return p["name"]))
	await _wait(2.0)
	var av: Array = net.avatars()
	print("NETTEST host avatars=", av.size(), " guest_at=", av[0].global_position.snappedf(0.1) if av.size() > 0 else "-")
	# The guest takes the wheel and drives.
	var driving: bool = await _until(func(): return net.helm_peer != 0 and net.helm_peer != 1, 20.0)
	print("NETTEST host helm_peer_is_guest=", driving)
	await _until(func(): return main.boat.speed > 3.0, 15.0)
	print("NETTEST host boat engine=", main.boat.engine, " gear=", main.boat.gear, " kn=", snappedf(main.boat.knots(), 0.1))
	# The guest's catch and meal end up in the host's hold and encyclopedia.
	await _until(func(): return main.game.dex.size() >= 1, 20.0)
	await _wait(1.5)
	print("NETTEST host dex=", main.game.dex.keys(), " hold=", main.game.hold.size(), " money=", main.game.money)
	main.boat.moored = false
	main.boat.speed = 0
	main.boat.gear = 0
	main.boat.global_position = main.regions.ghost_ship.to_global(Vector3(16,0,6))
	await _until(func(): return not net.ghost_visitors.is_empty(), 12.0)
	var visited: bool = not net.ghost_visitors.is_empty()
	net.boat_cmd("untie")
	print("NETTEST guest_on_ghost=", visited, " release_blocked=", main.regions.ghost_ship.tied)
	await _until(func(): return net.peers.size() < 2, 40.0)
	print("NETTEST host guest_left peers=", net.peers.size(), " avatars=", net.avatars().size())
	print("NETTEST host saved=", main.save_now(), " personal_keys=", net.personal.keys())
	get_tree().quit()


func _guest() -> void:
	var net: Node = main.net
	var ok: bool = await _until(func(): return net.in_session, 20.0)
	print("NETTEST guest welcomed=", ok, " slot=", net.my_slot, " boat=", main.game.boat, " money=", main.game.money,
		" puppet=", main.boat.puppet)
	await _wait(1.0)
	print("NETTEST guest avatars=", net.avatars().size(), " host_name=", net.name_of(1))
	# Walk aboard and take the wheel.
	main.player._place(true, BoatScript.GHOST_ORIGIN + main.boat.helm_local + Vector3(0.0, 0.0, -0.4))
	await _wait(0.5)
	main.player._interact()
	await _wait(1.5)
	print("NETTEST guest at_helm=", main.player.at_helm, " helm_peer_is_me=", net.helm_peer == net.me())
	net.boat_cmd("engine")
	await _wait(2.0)
	for i in 3:
		net.boat_cmd("shift", 1)
		await _wait(0.2)
	await _wait(4.0)
	print("NETTEST guest boat kn=", snappedf(main.boat.knots(), 0.1), " moved=",
		main.boat.global_position.distance_to(main.boat.mooring_pos) > 5.0, " fuel=", snappedf(main.game.fuel, 0.01))
	net.boat_cmd("stop")
	main.player._interact()   # let go of the wheel
	# Land a fish: record + store, the way fishing.gd does it.
	var fish: Dictionary = Data.FISH[8]
	var rec: Dictionary = net.act("record", [fish["id"], 45.0, "gold"])
	var stored: bool = net.act("catch", [fish["id"], 45.0, fish["price"] * 10, "gold"])
	print("NETTEST guest caught first=", rec.get("new", false), " stored_locally=", stored)
	await _wait(1.5)
	print("NETTEST guest after_sync hold=", main.game.hold.size(), " dex=", main.game.dex.keys())
	# Eat a cheap fish raw: the host takes it out of the hold, the hunger is mine.
	var f2: Dictionary = Data.FISH[0]
	net.act("catch", [f2["id"], 20.0, f2["price"], "normal"])
	await _wait(1.0)
	main.game.fullness = 30.0
	var meal: Dictionary = net.act("eat", ["sashimi", [main.game.edible()[0]]])
	await _wait(1.5)
	print("NETTEST guest ate=", meal.get("name", ""), " fullness=", snappedf(main.game.fullness, 0.1),
		" hold_after=", main.game.hold.size())
	await _until(func(): return main.regions.near_ghost(main.boat.global_position,42), 12.0)
	net.act("rename_boat", [main.game.boat, "돼지호"])
	net.boat_cmd("tie")
	await _until(func(): return main.regions.ghost_ship.tied, 5)
	net.boat_cmd("board_ghost")
	await _until(func(): return main.player.on_ghost, 5)
	await _wait(0.8)
	main.player._place(false, main.regions.ghost_ship.to_global(main.regions.ghost_ship.CAPTAIN + Vector3(0,0,-1)))
	main.player.on_ghost = true
	await main._tap("inspect_wreck")
	main.menu.close()
	main.player._place(false, main.regions.ghost_ship.to_global(main.regions.ghost_ship.entry_point()))
	main.player.on_ghost = true
	await main._tap("inspect_wreck")
	await _until(func(): return main.player.aboard, 5)
	net.boat_cmd("untie")
	await _until(func(): return not main.regions.ghost_ship.tied, 5)
	print("NETTEST ghost_return=", main.player.aboard and not main.regions.ghost_ship.tied,
		" log=", main.game.discoveries.has("ghost"), " name=", main.game.ship_name())
	net.act("catch", ["fish_ghost_anchovy", 12.0, 450, "normal"])
	var material: Dictionary = main.game.hold[main.game.bait_ingredient("storm")].duplicate()
	net.act("craft_bait", ["storm", material])
	var water := Vector3(0.0, 0.0, -1700.0)
	var legend: String = await net.resolve_hook(water, "storm", false)
	var second: String = await net.resolve_hook(water, "storm", false)
	await _wait(0.4)
	print("NETTEST shared_legend=", legend == Data.LEGEND_ID and second == "no_bait" and main.game.bait_stock.storm == 0)
	await _wait(5.5)   # let the 5 s personal report reach the host
	print("NETTEST guest leaving")
	net.leave()
	await _wait(0.5)
	get_tree().quit()
