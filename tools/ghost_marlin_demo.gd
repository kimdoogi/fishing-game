extends SceneTree
## Replay the last leg of the bottle quest in a fresh solo session.
const Data = preload("res://src/data.gd")
const MainScene = preload("res://scenes/main.tscn")
const ANCHOVY := "fish_ghost_anchovy"
const SPECIAL := "storm"

var main
var fishing
var capture_dir := ""
var check := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		if arg == "--demo-check":
			check = true
	call_deferred("_run")


func _run() -> void:
	main = MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	fishing = main.fishing
	await process_frame
	main.give_boat("deepsea")
	for clue in ["bottle", "wreck"]:
		main.game.discover(clue)
	main.game._hook_rng.seed = 33 # Repeatable first roll at the ghost anchovy school.
	main.boat.moored = false
	if not await preload("res://tools/ghost_boarding_demo.gd").new().run(main):
		fail("유령선 일지 조사 또는 귀선 실패")
		return
	var ghost: Vector3 = main.regions.ghost_ship.global_position
	anchor_at(Vector2(ghost.x, ghost.z + 38))
	stage("은갈치호 주변에서 유령멸치 낚시")
	await main._tap("rod")
	if not await land_fish(ANCHOVY):
		return
	await capture("ghost-anchovy")
	await main._wait(2.0)
	await main._tap("interact")
	await main._tap("tackle")
	var ingredients: Array = main.game.bait_ingredients(SPECIAL)
	if not main.menu.is_open or ingredients.is_empty():
		fail("어창의 유령멸치를 찾지 못했다")
		return
	await main._wait(1.4)
	main.menu._bait_action("craft", SPECIAL, ingredients)
	main.menu._bait_action("equip", SPECIAL)
	if main.game.selected_bait != SPECIAL or main.game.bait_stock[SPECIAL] != 1:
		fail("뇌광 미끼 제작 또는 장착 실패")
		return
	print("VOYAGE 유령멸치 1마리 소비 · 뇌광 미끼 1개 장착")
	await capture("storm-bait")
	await main._wait(2.0)
	main.menu.close()
	anchor_at(Data.ZONES["storm"]["center"])
	stage("폭풍 해협 도착 · 뇌광 미끼로 청새치 낚시")
	await main._wait(1.0)
	if not await land_fish(Data.LEGEND_ID):
		return
	await capture("storm-marlin")
	await main._wait(3.0)
	await main._tap("interact")
	if main.game.bait_stock[SPECIAL] != 0 or not main.game.caught(Data.LEGEND_ID) or not main.game.discoveries.has("legend") or main.game.hold.back().id != Data.LEGEND_ID:
		fail("전설 어획 기록 확인 실패")
		return
	print("VOYAGE COMPLETE ", main.game.hold.back(), " discoveries ", main.game.discoveries)
	await main._tap("dex")
	var grid: GridContainer = main.dex._grid
	await process_frame
	await process_frame
	var scroll := grid.get_parent() as ScrollContainer
	scroll.ensure_control_visible(grid.get_child(Data.FISH.find(Data.fish_by_id(Data.LEGEND_ID))))
	await capture("storm-marlin-record")
	if check:
		quit()


func anchor_at(pos: Vector2) -> void:
	main.boat.yaw = 0
	main.boat.global_position = Vector3(pos.x, 0, pos.y)
	main.player._place(true, main.boat.GHOST_ORIGIN + Vector3(0, 2.45, -8.4))
	main.player.look_yaw = 0
	main.player.look_pitch = 0.03


func land_fish(expected_id: String) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await main._wait(0.3)
	main._mouse(MOUSE_BUTTON_LEFT, true)
	await main._wait(0.65)
	main._mouse(MOUSE_BUTTON_LEFT, false)
	var elapsed := 0.0
	while fishing.state != fishing.State.BITE and elapsed < 18.0:
		await process_frame
		elapsed += main.get_process_delta_time()
	if fishing.state != fishing.State.BITE:
		fail("입질 대기 종료 · " + fishing.message)
		return false
	main._mouse(MOUSE_BUTTON_LEFT, true)
	await process_frame
	await process_frame
	var reeling := true
	elapsed = 0.0
	while fishing.state in [fishing.State.HOOKING, fishing.State.FIGHT] and elapsed < 65.0:
		var reel: bool = fishing.stamina <= 0.0 or fishing.tension < 0.72
		if reel != reeling:
			main._mouse(MOUSE_BUTTON_LEFT, reel)
			reeling = reel
		Input.action_release("move_left")
		Input.action_release("move_right")
		if fishing.stamina > 0:
			Input.action_press("move_left" if fishing.pull_dir > 0 else "move_right")
		await process_frame
		elapsed += main.get_process_delta_time()
	main._mouse(MOUSE_BUTTON_LEFT, false)
	Input.action_release("move_left")
	Input.action_release("move_right")
	if fishing.state != fishing.State.LANDED or fishing._fish.id != expected_id:
		fail("포획 확인 실패 · " + fishing.message)
		return false
	print("VOYAGE LANDED ", fishing._fish.id, " ", fishing.catch_info.cm, " cm")
	await main._wait(0.4)
	return true


func stage(message: String) -> void:
	print("VOYAGE ", message)
	main.player.say(message)


func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(capture_dir.path_join(id + ".png"))
	if err != OK:
		push_error("스크린샷 저장 실패: " + error_string(err))


func fail(message: String) -> void:
	push_error(message)
	main.player.say(message)
	if check:
		quit(1)
