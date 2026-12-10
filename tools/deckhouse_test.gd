extends RefCounted
## Check cabin access from the actual boarding point, including the raised sills.
func run(main: Node) -> bool:
	var ship: Node3D = main.regions.ghost_ship
	main.boat.global_position = ship.to_global(Vector3(-18, 0, 0))
	main.net.boat_cmd("tie")
	main.player._place(true, main.boat.GHOST_ORIGIN + main.boat.gangway_local)
	await main._wait(0.3)
	var helm: Vector3 = main.boat.helm_local
	var front := Vector2(1.6, -0.4)
	var bridge := Vector2(1.6, helm.z)
	var wheel := Vector2(helm.x, helm.z)
	# Enter from the bow, take the helm while tied, then walk out on starboard.
	for point in [front, bridge, wheel]:
		if not await walk(main, point): return false
	await main._tap("interact")
	var took_helm: bool = ship.tied and main.player.at_helm
	if main.player.at_helm: await main._tap("interact")
	for point in [Vector2(0, 3.6), Vector2(3.05, 3.6), Vector2(0, 3.6), Vector2(-3.05, 3.6), Vector2(0, 3.6), wheel]:
		if not await walk(main, point): return false
	await main._tap("interact")
	await main._tap("untie")
	var can_depart: bool = not ship.tied and main.player.at_helm
	if main.player.at_helm: await main._tap("interact")
	print("SELFTEST wheelhouse_entries_and_helm=", took_helm and can_depart)
	return took_helm and can_depart


func walk(main: Node, goal: Vector2) -> bool:
	for tick in 210:
		var p: Vector3 = main.player.local_position()
		var delta := goal - Vector2(p.x, p.z)
		if delta.length() < 0.16:
			Input.action_release("move_forward")
			await main._wait(0.15)
			return true
		main.player.look_yaw = atan2(-delta.x, -delta.y)
		Input.action_press("move_forward")
		await main.get_tree().physics_frame
	Input.action_release("move_forward")
	push_error("조타실 보행 실패: %s → %s" % [main.player.local_position(), goal])
	return false
