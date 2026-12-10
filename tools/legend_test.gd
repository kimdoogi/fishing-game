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
	var site_before: String = main._discovery_site()
	await main._tap("inspect_wreck")
	if not (main.menu.is_open and g.discoveries == ["wreck"]):
		print("SELFTEST legend_wreck_debug site=", site_before, " menu=", main.menu.is_open, " overlay=", main._overlay_open(),
			" busy=", rod.busy(), " d=", Vector2(main.player.global_position.x, main.player.global_position.z).distance_to(main.regions.wreck_pos),
			" disc=", g.discoveries)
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
	g.money = 520
	check("untrained", not g.bait_known("high") and not net.act("buy_bait", ["high"]) and not g.equip_bait("high") and g.hook_result("storm", "high", false) == "no_bait")
	g.bait_stock.high = 0
	main.boat.global_position = Vector3(Data.BAIT_MASTER.x, 0, Data.BAIT_MASTER.y + 12)
	main.player._place(true, main.boat.GHOST_ORIGIN + main.boat.spawn_local)
	await main._wait(0.5)
	check("mentor_prompt", main._discovery_site() == "bait_master" and not g.bait_known("high"))
	await main._tap("inspect_wreck")
	await main._tap("interact")
	await main._tap("ui_cancel")
	check("mentor_cancel", not main.menu.is_open and not g.bait_known("high"))
	await main._tap("inspect_wreck")
	var speech = main.menu._dialogue
	for line in speech.LESSON:
		check("mentor_line", speech.is_visible_in_tree() and speech._speech.text == line and not g.bait_known("high"))
		await main._tap("interact")
	check("mentor_unlock", main.menu._kind == "mentor_reward" and g.bait_known("high") and not g.seen_high_bait)
	await main._tap("interact")
	await main._tap("inspect_wreck")
	for line in speech.REVISIT:
		check("mentor_revisit", speech._speech.text == line)
		await main._tap("interact")
	check("no_repeat_reward", not main.menu.is_open)
	main.menu.open("notes")
	main.menu.close()
	check("highlight_pending", not g.seen_high_bait)
	await main._tap("tackle")
	check("kit_first_open", main.menu._kind == "kit" and main.menu._highlight_high and g.seen_high_bait)
	await main._tap("tackle")
	await main._tap("tackle")
	check("kit_second_open", main.menu._kind == "kit" and not main.menu._highlight_high)
	main.menu.close()

	# Common bait always works; the crew cannot spend the same fish or last bait twice.
	g.money = 520
	check("buy", net.act("buy_bait", ["medium"]) and net.act("buy_bait", ["high"]) and g.money == 0)
	var basic := Data.FISH[0] as Dictionary
	g.add_catch(basic, 25.0, 40)
	check("cheap_fish", g.bait_ingredients("high").is_empty() and net.act("craft_bait", ["medium", [g.hold[0].duplicate()]]))
	g.add_catch(Data.fish_by_id("fish_tuna"), 105.0, 900)
	var expensive: Dictionary = g.hold[0].duplicate()
	g.add_catch(basic, 25.0, 349)
	check("premium_short", g.bait_ingredients("high").is_empty() and not net.act("craft_bait", ["high", [expensive]]) and g.hold.size() == 2 and g.bait_stock.high == 1)
	g.add_catch(Data.fish_by_id("fish_yellowtail"), 68.0, 350)
	var previous: Array = g.bait_ingredients("high").duplicate(true)
	g.add_catch(Data.fish_by_id("fish_yellowtail"), 68.0, 350)
	check("premium_stale", not net.act("craft_bait", ["high", previous]) and g.hold.size() == 4 and g.bait_stock.high == 1)
	var pair: Array = g.bait_ingredients("high")
	check("premium_craft", pair.size() == 2 and net.act("craft_bait", ["high", pair]) and g.bait_stock.high == 4 and g.hold.size() == 2 and g.hold[0] == expensive and g.hold[1].price == 349)
	check("premium_repeat", not net.act("craft_bait", ["high", pair]) and g.hold.size() == 2)
	g.hold.clear()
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
	check("bait_odds", cheap_rare == 0 and rich_rare > 540 and rich_rare < 660 and not anchovy.is_empty())
	g.add_catch(anchovy, 12.0, 450)
	var ingredient: Array = g.bait_ingredients("storm")
	check("special_craft", net.act("craft_bait", ["storm", ingredient]) and not net.act("craft_bait", ["storm", ingredient]))
	g.equip_bait("storm")
	var saved := Game.new()
	saved.load_crew(JSON.parse_string(JSON.stringify(g.crew_dict())))
	saved.load_personal(g.personal_dict())
	check("save_roundtrip", saved.ship_name() == "돼지호" and saved.seen_high_bait and saved.discoveries == g.discoveries and saved.selected_bait == "storm" and saved.bait_stock.storm == 1)
	saved.load_crew({"harbor_hooks": 3, "bait_stock": {"high": 2}})
	saved.load_personal({"bait": "high"})
	check("old_save", saved.selected_bait == "basic" and saved.discoveries.is_empty() and saved.harbor_hooks == 0 and saved.bait_stock.high == 2)
	saved.free()

	var harbor := Vector3(0, 0, -15)
	check("special_wrong_zone", await net.resolve_hook(harbor, "storm", false) == "wrong_water" and g.bait_stock.storm == 1)
	for i in 4:
		await net.resolve_hook(harbor, "basic", false)
	check("bottle_basic_excluded", not g.discoveries.has("bottle") and g.harbor_hooks == 0)
	check("high_wrong_zone", await net.resolve_hook(harbor, "high", false) == "wrong_water" and g.bait_stock.high == 4)
	g.bait_stock.medium = 6
	await net.resolve_hook(harbor, "medium", false)
	check("first_medium", g.harbor_hooks == 1 and not g.discoveries.has("bottle"))
	for i in 3:
		await net.resolve_hook(harbor, "basic", false)
		await net.resolve_hook(harbor, "medium", false)
	check("bottle", g.discoveries.has("bottle") and g.harbor_hooks >= 2 and g.harbor_hooks <= 4)
	check("bottle_once", await net.resolve_hook(harbor, "medium", false) != "bottle")
	main.boat.global_position = Vector3(0, 0, -1700)
	await main._wait(0.2)
	var tip: Vector3 = rod._tip.global_position
	rod._bobber.global_position = tip + Vector3.FORWARD * 12
	await rod._hook(tip)
	check("legend_hook", rod.state == rod.State.FIGHT and rod._fish["id"] == Data.LEGEND_ID and g.bait_stock.storm == 0)
	check("no_double_spend", await net.resolve_hook(tip, "storm", false) == "no_bait")
	# Mash against the run (about 7 taps a second) and reel while the line is slack.
	for i in 3600:
		if rod.state != rod.State.FIGHT:
			break
		if i % 6 == 0:
			rod.tap_inject = -1 if rod.pull_dir > 0 else 1
		rod._fight(1.0 / 60.0, rod.stamina <= 0.0 or rod.tension < 0.72, tip)
	if rod.state != rod.State.LANDED:
		print("SELFTEST legend_fight_message=", rod.message, " tension=", rod.tension, " stamina=", rod.stamina)
	check("landed", rod.state == rod.State.LANDED and g.caught(Data.LEGEND_ID) and g.discoveries.has("legend"))
	return passed
