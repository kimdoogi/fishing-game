extends Node3D
## First-person crew member.
##
## On land the physics body is an ordinary character in the world. On the boat it
## walks in the boat's motionless ghost space instead, and this node (the view)
## is placed on the real, rocking boat every frame.
##
## At the helm:  R engine on/off · W/S shift gear (it stays put) · A/D wheel ·
##               Space all stop · E let go.

const BoatScript := preload("res://src/boat/boat.gd")

const EYE_HEIGHT := 1.5
const WALK_SPEED := 3.6
const RUN_SPEED := 5.6
const JUMP_SPEED := 4.2
const GRAVITY := 13.0
const MOUSE_SENS := 0.0022
const SWAY := 0.75        # how much of the boat's tilt the view inherits (1 = all)
const BOARD_REACH := 4.6
const WORLD_LAYER := 1

var boat: Node3D
var body: CharacterBody3D
var cam: Camera3D
var look_yaw := 0.0       # on board this is relative to the boat's heading
var look_pitch := 0.0
var on_ghost := false
var aboard := false
var at_helm := false
var input_enabled := true
var locked := false       # feet planted (fighting a fish)
var respawn_point := Vector3.ZERO
var pier_exit := Vector3.ZERO
var notice := ""          # short message for the HUD
var _notice_t := 0.0
var _shake := 0.0
## Looking into a live-well: the camera leans over the tank until E/Esc.
var peek_tank: Node3D
var find_tank: Callable          # -> the live-well within reach, or null
var find_station: Callable       # -> {"kind", "dist"} of the galley gear within reach, or {}
var game: Node
var net: Node                   # Net: boat commands and the wheel go through the host

signal station_used(kind: String)
signal boarded
var _peek_w := 0.0

var _prev_pos := Vector3.ZERO
var _curr_pos := Vector3.ZERO


func _ready() -> void:
	body = CharacterBody3D.new()
	body.name = "Body"
	body.top_level = true
	body.collision_layer = 0
	body.floor_snap_length = 0.3
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = capsule
	cs.position = Vector3(0.0, 0.8, 0.0)
	body.add_child(cs)
	add_child(body)
	if aboard:
		_place(true, BoatScript.GHOST_ORIGIN + boat.spawn_local)
	else:
		_place(false, respawn_point)

	cam = Camera3D.new()
	cam.fov = 80.0
	cam.near = 0.08
	cam.far = 8000.0
	add_child(cam)
	cam.make_current()


func _place(on_boat: bool, pos: Vector3) -> void:
	on_ghost = false
	aboard = on_boat
	body.collision_mask = BoatScript.GHOST_LAYER if on_boat else WORLD_LAYER
	body.global_position = pos
	body.velocity = Vector3.ZERO
	_prev_pos = pos
	_curr_pos = pos


func say(text: String) -> void:
	notice = text
	_notice_t = 3.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## World-space direction the player is looking, flattened.
func facing() -> Vector3:
	var y: float = look_yaw + (boat.yaw if aboard else 0.0)
	return Vector3(-sin(y), 0.0, -cos(y))


## Mouse look is read in _input so no HUD control can swallow it.
func _input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not peeking():
		look_yaw -= event.relative.x * MOUSE_SENS
		look_pitch = clampf(look_pitch - event.relative.y * MOUSE_SENS, -1.45, 1.45)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed("interact"):
		_interact()
	elif at_helm and boat.ghost_ship.tied:
		return
	elif at_helm and event.is_action_pressed("engine"):
		if boat.rowing:
			say("나룻배는 엔진이 없다. W/S를 누르고 있으면 노를 젓는다")
		elif boat.engine == BoatScript.EngineState.OFF and game and game.fuel <= 0.0:
			say("연료가 없다! [T]로 구조 요청")
		else:
			say("시동을 건다…" if boat.engine == BoatScript.EngineState.OFF else "시동을 껐다")
			net.boat_cmd("engine")
	elif at_helm and event.is_action_pressed("move_forward"):
		net.boat_cmd("shift", 1)
	elif at_helm and event.is_action_pressed("move_back"):
		net.boat_cmd("shift", -1)
	elif at_helm and event.is_action_pressed("jump"):
		net.boat_cmd("stop")


func local_position() -> Vector3:
	return body.global_position - BoatScript.GHOST_ORIGIN


func near_helm() -> bool:
	return aboard and not at_helm and local_position().distance_to(boat.helm_local) < boat.helm_reach


func can_disembark() -> bool:
	return aboard and not at_helm and boat.can_dock() \
		and local_position().distance_to(boat.gangway_local) < 2.2


func peeking() -> bool:
	return peek_tank != null


func can_board() -> bool:
	if on_ghost or aboard or not boat.has_boat():
		return false
	var gang: Vector3 = boat.global_transform * boat.gangway_local
	var d := body.global_position - gang
	d.y = 0.0
	return d.length() < BOARD_REACH


func _interact() -> void:
	if on_ghost or locked or peeking():
		return
	if at_helm:
		at_helm = false
		boat.rudder = 0.0
		boat.row = 0.0
		net.claim_helm(false)
		return
	# Galley gear (cutting board, burner, stove, bunk) unless the wheel is nearer.
	var st: Dictionary = find_station.call() if find_station.is_valid() else {}
	if not st.is_empty():
		var hd := local_position().distance_to(boat.helm_local) if near_helm() else INF
		if st["dist"] < hd:
			station_used.emit(st["kind"])
			return
	# On a small boat the oars and the live-well are both in reach: take the nearer.
	var tank: Node3D = find_tank.call() if find_tank.is_valid() else null
	if tank and near_helm():
		var td := local_position().distance_to(boat.tank_local)
		var hd := local_position().distance_to(boat.helm_local)
		if td < hd:
			peek_tank = tank
			return
	if near_helm():
		# Step up to the wheel (or sit at the oars) and face the bow — if nobody has it.
		if not net.claim_helm(true):
			say("%s 님이 키를 잡고 있다" % net.name_of(net.helm_peer))
			return
		at_helm = true
		_place(true, BoatScript.GHOST_ORIGIN + boat.helm_local)
		look_yaw = 0.0
		look_pitch = -0.12
		return
	if find_tank.is_valid():
		var t: Node3D = find_tank.call()
		if t:
			peek_tank = t
			return
	if can_disembark():
		look_yaw += boat.yaw
		net.boat_cmd("moor")
		_place(false, pier_exit)
		say("부두에 내렸다. 배는 묶어 뒀다")
	elif can_board():
		look_yaw -= boat.yaw
		_place(true, BoatScript.GHOST_ORIGIN + boat.gangway_local)
		say("승선! 노 자리에서 [E]" if boat.rowing else "승선! 조타실 앞에서 [E]로 키를 잡는다")
		boarded.emit()


func _physics_process(dt: float) -> void:
	if _notice_t > 0.0:
		_notice_t -= dt
		if _notice_t <= 0.0:
			notice = ""
	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var vel := body.velocity
	if at_helm:
		boat.rudder = move_toward(boat.rudder, input.x, dt * 2.0)
		if boat.rowing:
			boat.row = move_toward(boat.row, -input.y, dt * 3.0)
		vel.x = 0.0
		vel.z = 0.0
	elif peeking():
		vel.x = 0.0
		vel.z = 0.0
	elif locked:
		vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
		vel.z = move_toward(vel.z, 0.0, 20.0 * dt)
	else:
		var running: bool = Input.is_action_pressed("sprint") and (game == null or game.can_run())
		var top: float = (RUN_SPEED if running else WALK_SPEED) * (game.walk_mul() if game else 1.0)
		var dir := Basis(Vector3.UP, look_yaw) * Vector3(input.x, 0.0, input.y)
		vel.x = move_toward(vel.x, dir.x * top, 30.0 * dt)
		vel.z = move_toward(vel.z, dir.z * top, 30.0 * dt)
		if body.is_on_floor() and input_enabled and Input.is_action_just_pressed("jump"):
			vel.y = JUMP_SPEED
	if not body.is_on_floor():
		vel.y -= GRAVITY * dt
	body.velocity = vel
	body.move_and_slide()
	_prev_pos = _curr_pos
	_curr_pos = body.global_position
	# Fell off the quay: fish them out.
	if on_ghost and body.global_position.y < 0.0:
		_place(false, boat.ghost_ship.to_global(boat.ghost_ship.entry_point()))
		on_ghost = true
	elif not aboard and body.global_position.y < -0.8:
		_place(false, respawn_point)
		say("풍덩! 부두로 건져 올려졌다")


func _process(dt: float) -> void:
	# Interpolate the 60 Hz body so the view is smooth at any frame rate.
	var f := Engine.get_physics_interpolation_fraction()
	var p := _prev_pos.lerp(_curr_pos, f)
	if aboard:
		var bt: Transform3D = boat.global_transform
		var level := Basis(Vector3.UP, boat.yaw)
		var tilt := level.slerp(bt.basis.orthonormalized(), SWAY)
		global_transform = Transform3D(tilt, bt * (p - BoatScript.GHOST_ORIGIN))
	else:
		global_transform = Transform3D(Basis.IDENTITY, p)
	var jolt := Vector3.ZERO
	if _shake > 0.0:
		jolt = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake * 0.05
		_shake = maxf(0.0, _shake - dt * 1.5)
	var eye := EYE_HEIGHT
	if at_helm and boat.has_boat():
		eye -= boat.hull.get("eye_drop", 0.0)
	cam.transform = Transform3D(
		Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, look_pitch),
		Vector3(0.0, eye, 0.0) + jolt)
	# Lean over the live-well: blend the view toward a spot above the water.
	_peek_w = move_toward(_peek_w, 1.0 if peeking() else 0.0, dt * 3.0)
	if _peek_w > 0.0 and peek_tank:
		var size: Vector3 = peek_tank.size
		var tt: Transform3D = peek_tank.global_transform
		var centre := tt * Vector3(0.0, size.y * 0.35, 0.0)
		var from := tt * Vector3(0.0, size.y + maxf(size.x, size.z) * 0.6 + 0.25, size.z * 0.45 + 0.1)
		var target := Transform3D(Basis(), from).looking_at(centre, Vector3.UP)
		var w := smoothstep(0.0, 1.0, _peek_w)
		cam.global_transform = cam.global_transform.interpolate_with(target, w)
