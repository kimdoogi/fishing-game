extends RefCounted
## Exercise the same mooring, walking and search interactions as a player.
var main: Node
var ship: Node3D
var live := false
var folder := ""
var passed := true


func run(world: Node, show := false, captures := "") -> bool:
	main = world
	ship = main.regions.ghost_ship
	live = show
	folder = captures
	main.player.at_helm = false
	main.player.peek_tank = null
	main.player.input_enabled = true
	main.fishing._clear()
	main.boat.moored = false
	main.boat.yaw = ship.rotation.y
	main.boat.global_position = ship.to_global(Vector3(-17,0,14))
	main.player._place(true, main.boat.GHOST_ORIGIN + Vector3(0,2.4,-8.4))
	await main._wait(0.4)
	look_at_point(ship.to_global(Vector3(0,6,0)))
	await show_step("안개 군도 · 은갈치호에 접근", 1.8)
	if not await press_at("tie"): return false
	await main._wait(0.35)
	if not verify(ship.tied and not main.boat.moored and main._hint().contains("[G]"), "계류 후 승선·해제 선택"): return false
	await show_step("계류 완료 · 은갈치호로 건너가기", 1.3)
	if not await press_at("board_ghost"): return false
	await main._wait(0.3)
	if not verify(main.player.on_ghost and main.player.body.is_on_floor(), "갑판 바닥 충돌"): return false
	await shot("ghost-deck")
	await show_step("은갈치호 · 선미 선실로 이동", 1.0)
	if not await walk(Vector3(-1.2,3,2.2)): return false
	if not await walk(Vector3(0,3,4.0)): return false
	if not await walk(Vector3(0,3,6.5)): return false
	if not await walk(Vector3(-1.9,3,7.1)): return false
	look_at_point(ship.to_global(ship.CHEST + Vector3.UP*0.7))
	await show_step("선실의 보급 상자", 0.7)
	var stock: int = main.game.bait_stock.high
	var opened: bool = main.game.discoveries.has("ghost_chest")
	if not await press_at("chest"): return false
	if not live and not await press_at("chest"): return false
	if not verify(main.game.bait_stock.high == stock + (0 if opened else 2), "상자 보상 한 번만 획득"): return false
	await shot("ghost-supply-chest")
	await main._wait(0.7 if live else 0.05)
	if not await walk(Vector3(1.6,3,7.3)): return false
	look_at_point(ship.to_global(ship.CAPTAIN + Vector3.UP*0.2))
	await show_step("선장의 유해 곁에 놓인 일지", 1.0)
	await shot("ghost-captain")
	if not await press_at("captain"): return false
	if not verify(main.menu.is_open and main.game.discoveries.has("ghost"), "일지 획득"): return false
	await shot("ghost-captain-log")
	await main._wait(3.0 if live else 0.12)
	main.menu.close()
	if not await walk(Vector3(0,3,6.0)): return false
	if not await walk(Vector3(0,3,3.3)): return false
	if not await walk(Vector3(-3.55,3,0.1)): return false
	look_at_point(main.boat.to_global(main.boat.gangway_local + Vector3.UP))
	await show_step("묶어 둔 배로 귀선", 1.4)
	await shot("ghost-return-prompt")
	if not await press_at("return_ship"): return false
	await main._wait(0.35)
	look_at_point(ship.to_global(Vector3(0,8,-8)))
	if not verify(main.player.aboard and ship.tied and main._discovery_site() == "board_ghost", "귀선 후 승선·해제 선택"): return false
	await shot("ghost-returned")
	if not live:
		await main._tap("untie")
		if not verify(not ship.tied, "계류 해제"): return false
	return passed


func look_at_point(world: Vector3) -> void:
	var delta: Vector3 = world - main.player.cam.global_position
	main.player.look_yaw = atan2(-delta.x,-delta.z) - (main.boat.yaw if main.player.aboard else 0.0)
	main.player.look_pitch = atan2(delta.y,Vector2(delta.x,delta.z).length())


func walk(local: Vector3) -> bool:
	var goal := ship.to_global(local)
	var elapsed := 0.0
	while elapsed < 6.0:
		var delta: Vector3 = goal - main.player.body.global_position
		if Vector2(delta.x,delta.z).length() < 0.22:
			break
		main.player.look_yaw = atan2(-delta.x,-delta.z)
		main.player.look_pitch = -0.12
		Input.action_press("move_forward")
		await main.get_tree().physics_frame
		elapsed += main.get_physics_process_delta_time()
	Input.action_release("move_forward")
	await main._wait(0.12)
	return verify(elapsed < 6.0, "선실 보행 %s" % local)


func press_at(site: String) -> bool:
	if not verify(main._discovery_site() == site, "상호작용 " + site): return false
	await main._tap("inspect_wreck")
	return true


func show_step(message: String, sec: float) -> void:
	if live:
		main.player.say(message)
		await main._wait(sec)


func shot(label: String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var err := main.get_viewport().get_texture().get_image().save_png(folder.path_join(label + ".png"))
	if err != OK: push_error(error_string(err))


func verify(ok: bool, message: String) -> bool:
	if not ok:
		push_error("유령선 시연 중단 · " + message)
		passed = false
	print("BOARDING ", message, "=", ok)
	return ok
