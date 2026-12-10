extends RefCounted
## 전설 낚시의 발견 순서, 미끼 소비, 저장 호환성과 실제 챔질 경로를 검사한다.

const Data := preload("res://src/data.gd")
const Game := preload("res://src/game.gd")
var passed := true


func check(label: String, ok: bool) -> void:
	print("SELFTEST legend_", label, "=", ok)
	passed = passed and ok


func run(main: Node) -> bool:
	var g: Node = main.game
	var net: Node = main.net
	var rod: Node = main.fishing
	g.hold.clear()
	g.discoveries.clear()
	main.player.at_helm = false
	main.player.peek_tank = null
	main.player.input_enabled = true
	main.boat.moored = false
	rod._clear()
	main.boat.global_position = Vector3(main.regions.wreck_pos.x + 25.0, 0, main.regions.wreck_pos.y)
	main.player._place(true, main.boat.GHOST_ORIGIN + main.boat.spawn_local)
	await main._wait(0.5)
	await main._tap("inspect_wreck")
	check("wreck_without_map", main.menu.is_open and g.discoveries == ["wreck"])
	main.menu.close()
	main.boat.global_position = main.regions.ghost_ship.global_position
	await main._wait(0.7)
	check("moving_ghost", g.discoveries.has("sighting") and not g.discoveries.has("ghost"))
	var ship: Node3D = main.regions.ghost_ship
	var inside: Vector3 = ship.to_global(Vector3(3,0,0))
	var pushed: Vector3 = main.boat._collide(inside, -ship.global_basis.z)
	check("ship_collision", ship.to_local(pushed).x >= 5.0)
	check("rename", net.act("rename_boat", [g.boat,"돼지호"]) and g.ship_name() == "돼지호")
	var tour: bool = await preload("res://tools/ghost_boarding_demo.gd").new().run(main)
	check("board_and_return", tour)
	if not tour: return false
	g.bait_stock.high = 0
	await main._tap("tackle")
	check("kit_opens", main.menu.is_open and main.menu._kind == "kit")
	main.menu.close()

	# Common bait always works; the crew cannot spend the same fish or last bait twice.
	g.money = 520
	check("buy", net.act("buy_bait", ["medium"]) and net.act("buy_bait", ["high"]) and g.money == 0)
	var basic := Data.FISH[0] as Dictionary
	g.add_catch(basic, 25.0, 40)
	check("cheap_fish", g.bait_ingredient("high") == -1 and net.act("craft_bait", ["medium", g.hold[0].duplicate()]))
	g.add_catch(Data.fish_by_id("fish_tuna"), 105.0, 900)
	check("premium_craft", net.act("craft_bait", ["high", g.hold[0].duplicate()]) and g.bait_stock.high == 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 741
	var anchovy := {}
	var cheap_rare := 0
	var rich_rare := 0
	for i in 1000:
		cheap_rare += int(Data.stars(Data.pick("beyond", rng, "basic")) >= 4)
		rich_rare += int(Data.stars(Data.pick("beyond", rng, "high")) >= 4)
		var f := Data.pick("fog", rng, "basic", true)
		if f["id"] == "fish_ghost_anchovy":
			anchovy = f
	check("bait_odds", cheap_rare < 25 and rich_rare > 900 and not anchovy.is_empty())
	g.add_catch(anchovy, 12.0, 450)
	var ingredient: Dictionary = g.hold[0].duplicate()
	check("special_craft", net.act("craft_bait", ["storm", ingredient]) and not net.act("craft_bait", ["storm", ingredient]))
	g.equip_bait("storm")
	var saved := Game.new()
	saved.load_crew(JSON.parse_string(JSON.stringify(g.crew_dict())))
	saved.load_personal(g.personal_dict())
	check("save_roundtrip", saved.ship_name() == "돼지호" and saved.discoveries == g.discoveries and saved.selected_bait == "storm" and saved.bait_stock.storm == 1)
	saved.load_crew({})
	saved.load_personal({})
	check("old_save", saved.selected_bait == "basic" and saved.discoveries.is_empty() and saved.bait_stock.storm == 0)
	saved.free()

	var harbor := Vector3(0, 0, -15)
	check("special_wrong_zone", await net.resolve_hook(harbor, "storm", false) == "wrong_water" and g.bait_stock.storm == 1)
	for i in 4:
		await net.resolve_hook(harbor, "basic", false)
	check("bottle", g.discoveries.has("bottle"))
	main.boat.global_position = Vector3(0, 0, -1700)
	await main._wait(0.2)
	var tip: Vector3 = rod._tip.global_position
	rod._bobber.global_position = tip + Vector3.FORWARD * 12
	await rod._hook(tip)
	check("legend_hook", rod.state == rod.State.FIGHT and rod._fish["id"] == Data.LEGEND_ID and g.bait_stock.storm == 0)
	check("no_double_spend", await net.resolve_hook(tip, "storm", false) == "no_bait")
	for i in 3600:
		if rod.state != rod.State.FIGHT:
			break
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_press("move_left" if rod.pull_dir > 0 else "move_right")
		rod._fight(1.0 / 60.0, rod.stamina <= 0.0 or rod.tension < 0.72, tip)
	Input.action_release("move_left")
	Input.action_release("move_right")
	check("landed", rod.state == rod.State.LANDED and g.caught(Data.LEGEND_ID) and g.discoveries.has("legend"))
	return passed
