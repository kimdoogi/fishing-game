extends Node3D
## Rod fishing, first person.
##
##   Q            take the rod out / put it away
##   hold LMB     charge a cast; a ring on the water shows where the float will land
##   release LMB  cast
##   wait         small twitches of the float are nibbles; a full dive is the bite
##   LMB          strike on the dive (striking at a nibble scares the fish)
##   fight        hold LMB to reel, A/D to lean the rod against the way the fish
##                pulls; keep the tension green until it tires, then reel it in
##   E / RMB      keep the catch / let it go.  RMB while waiting reels the line in.

const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")

enum State { IDLE, CHARGING, FLYING, WAITING, BITE, FIGHT, LANDED, HOOKING }

const ROD_SEGMENTS := 6
const SEG_LEN := 0.38
const MAX_LINE := 50.0
const LAND_DIST := 2.4
const STEP := 1.0 / 120.0
const GRAVITY := 12.0
const GREEN_LO := 0.25
const GREEN_HI := 0.8

var player: Node3D
var ocean: Node3D
var game: Node
var net: Node

var state := State.IDLE
var rod_out := false
var charge := 0.0
var cast_ok := true
var cast_dist := 0.0
var tension := 0.0
var stamina := 1.0
var pull_dir := 1          # +1 the fish runs to your right, -1 to your left
var dashing := false
var tilt := 0.0            # rod lean, -1 left .. +1 right
var combo := 0             # correct taps in a row (rhythm lane on the HUD)
var tap_t := 9.0           # seconds since the last correct tap
var miss_t := 0.0          # flashes the lane red after a wrong tap
var reeling := false       # S (or the left button) held during the fight
var dist := 0.0
var bite_time := 0.0       # seconds left to strike
var heft := ""             # how heavy the unseen fish feels
var status := ""           # prompt for the HUD
var message := ""          # short-lived result text
var catch_info: Dictionary = {}
var debug_hold := false    # screenshots: pretend the button is held
var debug_view := ""       # screenshots: pin the fight HUD to run / tired / snap
var tap_inject := 0        # scripted tests: one A (-1) or D (+1) tap, used by the next _fight()

var _message_t := 0.0
var _rod: Node3D
var _segs: Array[Node3D] = []
var _tip: Node3D
var _bend := 0.0
var _bobber: Node3D
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _line: MeshInstance3D
var _line_mesh := ImmediateMesh.new()
var _ripples: Array = []    # [MeshInstance3D, StandardMaterial3D, age]
var _held: Node3D
var _armed := false
var _l_was := false
var _r_was := false
var _vel := Vector3.ZERO
var _acc := 0.0
var _timer := 0.0
var _nibbles := 0
var _nibble_t := 0.0
var _dip := 0.0
var _fish: Dictionary = {}
var _fish_cm := 0.0
var _variant := "normal"
var regions: Node3D
var _fwd := Vector3.FORWARD
var _lat := 0.0
var _phase_t := 0.0
var _dash_t := 0.0
var _over_t := 0.0
var _slack_t := 0.0
var _target := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_rod()
	_build_bobber()
	_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.75
	ring.rings = 24
	ring.ring_segments = 4
	_marker.mesh = ring
	_marker_mat = _unshaded(Color(0.4, 1.0, 0.5, 0.85))
	_marker.material_override = _marker_mat
	_marker.top_level = true
	_marker.visible = false
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.material_override = _unshaded(Color(1.0, 1.0, 1.0, 0.9))
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_line.global_transform = Transform3D.IDENTITY


## What the rest of the crew needs to draw this rod (Net body packet).
func net_view() -> Dictionary:
	var d := {"ro": rod_out, "fs": int(state), "ft": snappedf(tension, 0.05)}
	if _bobber and _bobber.visible:
		var b := _bobber.global_position
		d["fb"] = [snappedf(b.x, 0.01), snappedf(b.y, 0.01), snappedf(b.z, 0.01)]
	return d


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	return m


func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = false
	return m


func _capsule(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = a.distance_to(b) + radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	if x.length() < 0.01:
		x = Vector3.RIGHT
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)


## First-person rig: the rod sits in the right fist, the left hand works the reel
## crank. Hands ride on the rod; forearms run from fixed elbows below the screen
## edge to the wrists every frame, so the arms follow wherever the rod points.
const SKIN := Color(0.96, 0.72, 0.55)
const SLEEVE := Color(0.98, 0.80, 0.24)
const R_WRIST := Vector3(0.035, -0.035, 0.2)
const R_ELBOW := Vector3(0.44, -0.6, -0.12)
const L_ELBOW := Vector3(-0.2, -0.64, -0.2)
const REEL_C := Vector3(0.0, -0.085, 0.07)

## The generated hands-on-grip model: 0.62 m long, front at +Z, and the rod axis
## runs 0.10 x / 0.39 y (in model lengths) off its pivot; the stub tip is at +0.5.
const HANDS_LEN := 0.62
const HANDS_TIP := Vector3(-0.10, 0.39, 0.5)
var _hands: Node3D
var _crank: Node3D
var _crank_ang := 0.0
var _l_hand: Node3D
var _arm_r: Array = []
var _arm_l: Array = []
# Hand animation: the held pose eases toward the state's pose; kicks, swings,
# steps and the crank ride on top of it.
var _left: Node3D
var _left_base := Vector3.ZERO
var _rod_base := Vector3.ZERO
var _pose := Vector3(0.22, 0.1, 0.0)
var _anim_t := 0.0
var _walk := 0.0
var _kick := 0.0      # strike: rod snaps up
var _swing := 0.0     # cast release: rod whips forward
const CRANK_R := 0.04


func _build_rod() -> void:
	_rod = Node3D.new()
	_rod.position = Vector3(0.2, -0.27, -0.5)
	player.cam.add_child(_rod)
	_hands = Assets.load_fitted("fp_hands_split", HANDS_LEN, 180.0)
	if _hands == null:
		_hands = Assets.load_fitted("fp_hands_rod", HANDS_LEN, 180.0)
	if _hands:
		# Turned to face down the rod: the model's stub tip meets the first rod segment.
		_rod.position = Vector3(0.17, -0.25, -0.82)
		var tip := Vector3(-HANDS_TIP.x, HANDS_TIP.y, -HANDS_TIP.z) * HANDS_LEN
		_hands.position = Vector3(0, 0, -0.08) - tip
		_rod.add_child(_hands)
		for mi in _hands.find_children("*", "GeometryInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_left = _hands.find_child("LeftHand", true, false) as Node3D
		if _left:
			_left_base = _left.position
		_build_blank()
		_rod_base = _rod.position
		_rod.visible = false
		return
	var dark := Color(0.12, 0.12, 0.14)
	var cork := Color(0.78, 0.6, 0.4)
	var gold := Color(0.95, 0.72, 0.2)
	_capsule(_rod, Vector3(0, 0, 0.36), Vector3(0, 0, 0.02), 0.021, cork)               # cork grip
	_capsule(_rod, Vector3(0, 0, 0.02), Vector3(0, 0, -0.08), 0.017, dark)              # reel seat
	_capsule(_rod, Vector3(0, -0.012, 0.07), REEL_C + Vector3(0, 0.03, 0), 0.008, dark) # reel foot
	# The reel: spool, rim and a crank the left hand turns.
	var spool := MeshInstance3D.new()
	spool.mesh = _disc(0.042, 0.05)
	spool.material_override = _mat(gold)
	spool.rotation.z = PI * 0.5
	spool.position = REEL_C
	spool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rod.add_child(spool)
	var rim := MeshInstance3D.new()
	rim.mesh = _disc(0.046, 0.012)
	rim.material_override = _mat(dark)
	rim.rotation.z = PI * 0.5
	rim.position = REEL_C + Vector3(-0.028, 0, 0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rod.add_child(rim)
	_crank = Node3D.new()
	_crank.position = REEL_C + Vector3(-0.04, 0, 0)
	_rod.add_child(_crank)
	_capsule(_crank, Vector3(0, 0, 0), Vector3(0, 0.05, 0), 0.006, dark)
	_capsule(_crank, Vector3(0, 0.05, 0), Vector3(-0.025, 0.05, 0), 0.01, Color(0.9, 0.9, 0.92))
	# Right fist wrapped round the grip.
	_fist(_rod, Vector3(0.0, 0.0, 0.14), false)
	# Left hand pinching the crank knob.
	_l_hand = Node3D.new()
	_crank.add_child(_l_hand)
	_l_hand.position = Vector3(-0.05, 0.05, 0.0)
	_fist(_l_hand, Vector3.ZERO, true)
	var watch := MeshInstance3D.new()
	watch.mesh = _disc(0.03, 0.02)
	watch.material_override = _mat(gold)
	watch.position = Vector3(-0.035, -0.01, 0.06)
	watch.rotation.x = PI * 0.5
	watch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_l_hand.add_child(watch)
	# Forearms (skin) and sleeves, re-spanned every frame.
	_arm_r = [_limb_mesh(0.042, SKIN), _limb_mesh(0.058, SLEEVE)]
	_arm_l = [_limb_mesh(0.04, SKIN), _limb_mesh(0.056, SLEEVE)]
	_build_blank()
	_rod.visible = false


## The blank: segments that bend under load, with line guides, out to the tip.
func _build_blank() -> void:
	var dark := Color(0.12, 0.12, 0.14)
	var parent: Node3D = _rod
	for i in ROD_SEGMENTS:
		var seg := Node3D.new()
		seg.position = Vector3(0, 0, -0.08 if i == 0 else -SEG_LEN)
		parent.add_child(seg)
		var t0 := float(i) / ROD_SEGMENTS
		var t1 := float(i + 1) / ROD_SEGMENTS
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = lerpf(0.013, 0.004, t0)
		cyl.top_radius = lerpf(0.013, 0.004, t1)
		cyl.height = SEG_LEN
		cyl.radial_segments = 6
		cyl.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = _mat(dark if i % 2 == 0 else Color(0.78, 0.16, 0.12))
		mi.rotation.x = -PI * 0.5
		mi.position = Vector3(0, 0, -SEG_LEN * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.add_child(mi)
		# Line guides.
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.006
		tor.outer_radius = 0.01
		tor.rings = 6
		tor.ring_segments = 3
		ring.mesh = tor
		ring.material_override = _mat(Color(0.8, 0.8, 0.85))
		ring.position = Vector3(0, -0.016, -SEG_LEN * 0.8)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.add_child(ring)
		_segs.append(seg)
		parent = seg
	_tip = Node3D.new()
	_tip.position = Vector3(0, 0, -SEG_LEN)
	parent.add_child(_tip)


func _disc(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 1
	return m


## A chunky low-poly fist: palm block, four curled fingers, a thumb on top.
func _fist(parent: Node3D, at: Vector3, left: bool) -> void:
	var skin := _mat(SKIN)
	var palm := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.05
	pm.height = 0.1
	pm.radial_segments = 7
	pm.rings = 4
	palm.mesh = pm
	palm.material_override = skin
	palm.scale = Vector3(0.95, 1.0, 1.25)
	palm.position = at + Vector3(0.035 if not left else -0.01, 0.005, 0.0)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(palm)
	var side := -1.0 if left else 1.0
	for k in 4:
		var z := at.z - 0.04 + k * 0.026
		var a := at + Vector3(0.03 * side, -0.02, z - at.z)
		var b := at + Vector3(-0.022 * side, -0.03, z - at.z)
		_capsule(parent, a, b, 0.016, SKIN)
	_capsule(parent, at + Vector3(0.03 * side, 0.03, 0.03), at + Vector3(-0.005 * side, 0.032, -0.03), 0.015, SKIN)


func _limb_mesh(radius: float, color: Color) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.cam.add_child(mi)
	return mi


## Stretch a capsule between two camera-space points.
func _span(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var r: float = (mi.mesh as CapsuleMesh).radius
	(mi.mesh as CapsuleMesh).height = length + r * 2.0
	var y := d / length
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)


## Everything the player presses shows up in the hands: steps bob them, breathing
## sways them, a strike snaps the rod up, a cast whips it forward, leaning A/D
## pushes them sideways and a running fish makes them shudder.
func _animate_hands(dt: float) -> void:
	_anim_t += dt
	_kick = move_toward(_kick, 0.0, dt * 3.5)
	_swing = move_toward(_swing, 0.0, dt * 2.8)
	var v: Vector3 = player.body.velocity
	var spd := Vector2(v.x, v.z).length() if not player.aboard or not player.at_helm else 0.0
	var moving := clampf(spd / 4.0, 0.0, 1.0)
	if moving > 0.05:
		_walk += dt * (5.0 + spd * 1.4)
	var off := Vector3.ZERO
	off.y += sin(_anim_t * 1.6) * 0.004 * (1.0 - moving)
	off.y -= absf(sin(_walk)) * 0.02 * moving
	off.x += sin(_walk) * 0.012 * moving
	off.x += tilt * 0.06
	off.y += _kick * 0.05
	off.z += _swing * -0.06
	if dashing:
		off += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.007
	var base := _rod_base if _hands else Vector3(0.2, -0.27, -0.5)
	_rod.position = base + off
	_rod.rotation = _pose + Vector3(_kick * 0.5 - _swing * 0.75, 0.0, tilt * -0.08)


func _update_arms(dt: float, reeling: bool) -> void:
	if _hands:
		# The left hand turns the crank: it travels a small circle round the reel axis.
		if reeling:
			_crank_ang += dt * 13.0
		if _left:
			_left.position = _left_base + Vector3(0.0, sin(_crank_ang), cos(_crank_ang) - 1.0) * CRANK_R
		else:
			var w := sin(_crank_ang) * 0.012 if reeling else 0.0
			_hands.rotation = Vector3(w, 0.0, w * 0.6)
		return
	var show := _rod.visible
	for mi in _arm_r + _arm_l:
		mi.visible = show
	if not show:
		return
	if reeling:
		_crank_ang += dt * 14.0
	_crank.rotation.x = -_crank_ang
	var rt := _rod.transform
	var rw := rt * R_WRIST
	var rm := rw.lerp(R_ELBOW, 0.55)
	_span(_arm_r[0], rw, rm)
	_span(_arm_r[1], rm, R_ELBOW)
	var lw := rt * (_crank.transform * (_l_hand.position + Vector3(0.0, -0.02, 0.06)))
	var lm := lw.lerp(L_ELBOW, 0.5)
	_span(_arm_l[0], lw, lm)
	_span(_arm_l[1], lm, L_ELBOW)


## A big two-tone float so it reads from 40 m away.
func _build_bobber() -> void:
	_bobber = Node3D.new()
	_bobber.top_level = true
	_bobber.visible = false
	add_child(_bobber)
	var body := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.24
	ball.radial_segments = 10
	ball.rings = 5
	body.mesh = ball
	body.material_override = _mat(Color(1.0, 1.0, 1.0))
	_bobber.add_child(body)
	var cap := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.12
	cone.height = 0.22
	cone.radial_segments = 8
	cap.mesh = cone
	var red := _mat(Color(1.0, 0.18, 0.12))
	red.emission_enabled = true
	red.emission = Color(1.0, 0.2, 0.1)
	red.emission_energy_multiplier = 0.6
	cap.material_override = red
	cap.position = Vector3(0, 0.16, 0)
	_bobber.add_child(cap)


func _lv(key: String) -> float:
	return float(game.level(key)) if game else 0.0


func _max_line() -> float:
	return MAX_LINE + 15.0 * _lv("reel")


func _say(text: String) -> void:
	message = text
	_message_t = 3.2


func _water(p: Vector3) -> float:
	return ocean.get_height(p.x, p.z)


func busy() -> bool:
	return state != State.IDLE


func _clear() -> void:
	state = State.IDLE
	tension = 0.0
	dashing = false
	_bobber.visible = false
	_fish = {}
	catch_info = {}
	if _held:
		_held.queue_free()
		_held = null


func _unhandled_input(event: InputEvent) -> void:
	if not player.input_enabled:
		return
	if event.is_action_pressed("rod") and not player.at_helm:
		if state == State.IDLE or state == State.CHARGING:
			rod_out = not rod_out
			state = State.IDLE
		elif state == State.WAITING or state == State.FLYING:
			_say("줄을 감아 들였다")
			_clear()
			rod_out = false
		get_viewport().set_input_as_handled()
	elif state == State.LANDED and event.is_action_pressed("interact"):
		if net.act("catch", [_fish["id"], _fish_cm, fish_price(), _variant]):
			_say("어창 %d/%d" % [game.hold.size(), game.hold_capacity()])
			_clear()
		else:
			_say("어창이 꽉 찼다!")
		get_viewport().set_input_as_handled()


func _launch_velocity() -> Vector3:
	var aim: Vector3 = -player.cam.global_transform.basis.z
	return (aim + Vector3.UP * 0.35).normalized() * (8.0 + 16.0 * charge * game.cast_cap()) * (1.0 + 0.12 * _lv("reel"))


## One fixed step of the float in flight. Returns [pos, vel, hit] with hit
## "", "water" or "land". The landing preview runs exactly the same steps.
func _step(p: Vector3, v: Vector3, tip: Vector3) -> Array:
	v.y -= GRAVITY * STEP
	p += v * STEP
	if Vector2(p.x - tip.x, p.z - tip.z).length() > _max_line():
		v.x *= 0.85
		v.z *= 0.85
	var hit := ""
	if p.y <= Data.LAND_TOP and Data.is_land(p):
		hit = "land"
	elif p.y < 1.5 and p.y <= _water(p):
		hit = "water"
	return [p, v, hit]


func _predict(tip: Vector3) -> Dictionary:
	var p := tip
	var v := _launch_velocity()
	for _i in 720:
		var r := _step(p, v, tip)
		p = r[0]
		v = r[1]
		if r[2] != "":
			return {"pos": p, "land": r[2] == "land"}
	return {"pos": p, "land": true}


func _start_wait(extra := 0.0) -> void:
	_timer = _rng.randf_range(3.0, 8.0) * (1.0 - 0.18 * _lv("bait")) + extra
	_nibbles = _rng.randi_range(0, 3)
	_nibble_t = _rng.randf_range(0.8, maxf(1.0, _timer * 0.45))
	state = State.WAITING


func _process(dt: float) -> void:
	if _message_t > 0.0:
		_message_t -= dt
		if _message_t <= 0.0:
			message = ""
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var active: bool = captured and player.input_enabled and not player.at_helm
	var l_down := active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	# Reel in: hold S ("꾸욱"); the left button still works too.
	var s_down := active and state == State.FIGHT and Input.is_action_pressed("move_back")
	var r_down := active and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not captured:
		_armed = false   # a click that closes a menu or grabs the mouse is not a cast
	elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_armed = true
	if not _armed:
		l_down = false
	if debug_hold:
		l_down = true
	var l_press := l_down and not _l_was
	var l_release := _l_was and not l_down
	var r_press := r_down and not _r_was
	_l_was = l_down
	_r_was = r_down

	if player.at_helm and (state == State.IDLE or state == State.CHARGING):
		state = State.IDLE
	_rod.visible = rod_out and not player.at_helm
	player.locked = state == State.FIGHT

	var tip := _tip.global_position
	var pitch := 0.22
	var bend := 0.0
	var lean := 0.0
	status = ""
	_marker.visible = false

	match state:
		State.IDLE:
			if player.at_helm:
				status = ""
			elif not rod_out:
				status = "[Q] 낚싯대"
			else:
				status = "%s    [좌클릭] 던지기    [Q] 넣기" % Data.BAITS[game.selected_bait]["name"]
				if l_press:
					state = State.CHARGING
					charge = 0.0
		State.CHARGING:
			charge = minf(charge + dt / 1.1, 1.0)
			pitch = 0.3 + 0.95 * charge
			var land := _predict(tip)
			var water_ok := Data.bait_water_ok(Data.zone_at(land["pos"]), game.selected_bait)
			cast_ok = not land["land"] and water_ok
			cast_dist = Vector2(land["pos"].x - tip.x, land["pos"].z - tip.z).length()
			_marker.visible = true
			_marker.global_position = land["pos"] + Vector3(0, 0.08, 0)
			var ms := maxf(1.0, cast_dist / 10.0)   # stays readable far away
			_marker.scale = Vector3(ms, 1.0, ms)
			_marker_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.85) if cast_ok else Color(1.0, 0.3, 0.25, 0.85)
			status = ("놓으면 던진다  %dm   [우클릭] 취소" % int(cast_dist)) if cast_ok \
				else "거긴 땅이다! 물 쪽을 겨냥하자   [우클릭] 취소"
			if not land["land"] and not water_ok:
				status = _wrong_water_message()
			if r_press:
				state = State.IDLE
			elif l_release:
				if cast_ok:
					_vel = _launch_velocity()
					_swing = 1.0
					_bobber.global_position = tip
					_bobber.visible = true
					_acc = 0.0
					state = State.FLYING
				else:
					_say("물 쪽으로 던져야지!" if land["land"] else _wrong_water_message())
					state = State.IDLE
		State.FLYING:
			pitch = 0.1
			_acc += dt
			var hit := ""
			var p := _bobber.global_position
			while _acc >= STEP and hit == "":
				_acc -= STEP
				var r := _step(p, _vel, tip)
				p = r[0]
				_vel = r[1]
				hit = r[2]
			_bobber.global_position = p
			_target = p
			if hit == "water":
				_ripple(p, 1.0)
				_start_wait()
			elif hit == "land":
				_say("땅에 떨어졌다…")
				_clear()
		State.WAITING:
			status = "[좌클릭] 챔질    [우클릭] 회수"
			_dip = move_toward(_dip, 0.0, dt * 0.5)
			var p := _bobber.global_position
			p.y = _water(p) + 0.02 - _dip
			_bobber.global_position = p
			_target = p
			_nibble_t -= dt
			if _nibbles > 0 and _nibble_t <= 0.0:
				_nibbles -= 1
				_dip = 0.09
				_ripple(p, 0.4)
				_nibble_t = _rng.randf_range(0.7, 1.6)
			_timer -= dt
			if l_press:
				_say("헛챔질!")
				_start_wait(2.0)
			elif r_press:
				_say("줄을 감아 들였다")
				_clear()
			elif Vector2(p.x - tip.x, p.z - tip.z).length() > _max_line() + 4.0:
				_say("줄이 다 풀렸다")
				_clear()
			elif _timer <= 0.0 and _nibbles == 0:
				state = State.BITE
				bite_time = 1.3 + 0.15 * _lv("bait")
				_ripple(p, 1.4)
				player.shake(0.12)
		State.BITE:
			status = "지금! [좌클릭] 챔질"
			bite_time -= dt
			var p := _bobber.global_position
			p.y = _water(p) - 0.38 + sin(bite_time * 45.0) * 0.04
			_bobber.global_position = p
			_target = p
			bend = 0.35
			if l_press:
				_hook(tip)
			elif bite_time <= 0.0:
				_say("놓쳤다…")
				_start_wait()
		State.FIGHT:
			reeling = l_down or s_down
			_fight(dt, reeling, tip)
			pitch = 0.32 + 0.3 * tension
			bend = 0.25 + 1.1 * tension
			lean = -tilt * 0.4
		State.LANDED:
			pitch = 1.0
			bend = 0.5
			status = "[E] 넣기    [우클릭] 놓아주기"
			if _held:
				var yaw: float = player.cam.global_transform.basis.get_euler().y
				_held.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), tip)
				_target = tip
			if r_press:
				_say("놓아줬다")
				_clear()

	# Rod pose: ease toward the state's pose, then layer the hands' motion on top.
	_bend = lerpf(_bend, bend, 1.0 - exp(-dt * 10.0))
	var k := 1.0 - exp(-dt * 9.0)
	_pose = Vector3(lerp_angle(_pose.x, pitch, k), lerp_angle(_pose.y, 0.1, k), lerp_angle(_pose.z, lean, k))
	_animate_hands(dt)
	for seg in _segs:
		seg.rotation.x = -_bend / ROD_SEGMENTS

	_update_arms(dt, state == State.FIGHT and (l_down or s_down))
	_update_ripples(dt)
	_draw_line(state in [State.FLYING, State.WAITING, State.BITE, State.FIGHT, State.LANDED])


func _wrong_water_message() -> String:
	if game.selected_bait == "high":
		return "여기선 안 먹힌다"
	return "폭풍 해협 전용 미끼"


func _hook(tip: Vector3) -> void:
	var p := _bobber.global_position
	state = State.HOOKING
	var result: String = await net.resolve_hook(p, game.selected_bait, regions.near_ghost(p, 95.0))
	match result:
		"bottle":
			_clear()
			_say("유리병을 낚았다!  [B] 수첩")
			return
		"no_bait", "wrong_water":
			_clear()
			_say("미끼가 떨어졌다" if result == "no_bait" else _wrong_water_message())
			return
	_fish = Data.fish_by_id(result)
	if _fish["id"] == Data.LEGEND_ID:
		_say("번개를 먹은 청새치다!")
	var t := pow(_rng.randf(), 2.2 - 0.35 * _lv("bait"))   # big ones are rare
	_fish_cm = roundf(lerpf(_fish["min"], _fish["max"], t))
	# Now and then a giant, a golden one, or a rainbow one.
	_variant = "normal"
	if not _fish["id"].begins_with("junk"):
		var roll := _rng.randf()
		for v in Data.VARIANTS:
			if roll < v[2]:
				_variant = v[0]
				break
			roll -= v[2]
	_fish_cm = roundf(_fish_cm * Data.variant(_variant)[3])
	var flat := Vector3(p.x - tip.x, 0.0, p.z - tip.z)
	_fwd = flat.normalized() if flat.length() > 0.5 else player.facing()
	dist = maxf(flat.length(), LAND_DIST + 4.0)
	var s: float = _fish["strength"]
	heft = "가볍다" if s < 0.2 else ("쓸만하다" if s < 0.5 else ("묵직하다!" if s < 0.9 else "괴물이다!!"))
	stamina = 1.0
	tension = 0.4
	tilt = 0.0
	combo = 0
	tap_t = 9.0
	miss_t = 0.0
	pull_dir = 1 if _rng.randf() < 0.5 else -1
	dashing = true
	_dash_t = 0.9
	_phase_t = 1.6
	_over_t = 0.0
	_slack_t = 0.0
	_lat = 0.0
	_bobber.visible = false
	_ripple(p, 1.8)
	player.shake(0.25 + 0.3 * s)
	_kick = 1.0
	player.locked = true      # plant the feet the moment the fish is on
	state = State.FIGHT


func _fight(dt: float, reel: bool, tip: Vector3) -> void:
	var s: float = _fish["strength"]
	var line_k := 1.0 - 0.15 * _lv("line")
	var tired := stamina <= 0.0

	# The fish picks a side to run to, and now and then bolts.
	_phase_t -= dt
	if _phase_t <= 0.0 and not tired:
		if _rng.randf() < 0.7:
			pull_dir = -pull_dir
		_phase_t = _rng.randf_range(1.3, 2.8)
		if _rng.randf() < 0.2 + 0.35 * s and stamina > 0.2:
			dashing = true
			_dash_t = 0.9
			player.shake(0.1 + 0.2 * s)
	if dashing:
		_dash_t -= dt
		if _dash_t <= 0.0:
			dashing = false

	# Mash the key against the run (A when it runs right, D when it runs left): every
	# tap leans the rod a bit further, and the lean bleeds away, so keep tapping.
	var tap := tap_inject
	tap_inject = 0
	if player.input_enabled:
		if Input.is_action_just_pressed("move_left"):
			tap -= 1
		if Input.is_action_just_pressed("move_right"):
			tap += 1
	if tap != 0:
		# Switching sides is one tap: the rod straightens first, then leans the new way.
		if signf(tilt) == -signf(tap):
			tilt = 0.0
		tilt = clampf(tilt + 0.34 * tap, -1.0, 1.0)
		if not tired and signf(tap) == -signf(pull_dir):
			combo += 1
			tap_t = 0.0
		else:
			combo = 0
			miss_t = 0.35
	tilt = move_toward(tilt, 0.0, dt * 1.6)
	tap_t += dt
	miss_t = maxf(0.0, miss_t - dt)
	if tap_t > 0.6:
		combo = 0
	var counter := -tilt * pull_dir          # +1 leaning against the run, -1 leaning with it
	var pull := 0.0 if tired else (0.28 + 0.42 * s) * (1.8 if dashing else 1.0)
	var target := pull * (1.0 - 0.55 * maxf(counter, 0.0) + 0.6 * maxf(-counter, 0.0))
	if reel:
		target += 0.3 if tired else 0.38
	target *= line_k
	tension = move_toward(tension, target, dt * (1.4 if target > tension else 1.0))

	var reel_speed: float = 2.6 * (1.0 + 0.25 * _lv("rod")) * (2.0 if tired else 1.0) * game.reel_mul()
	var drift := pull * 2.8 * (1.0 - 0.6 * maxf(counter, 0.0))
	dist += (drift - (reel_speed if reel else 0.0)) * dt

	if not tired:
		var drain := 0.04 + 0.08 * maxf(counter, 0.0) + (0.05 if dashing else 0.0)
		if tension >= GREEN_LO and tension <= GREEN_HI:
			drain += 0.1
		stamina = maxf(0.0, stamina - drain * dt / (0.3 + 1.7 * s))
		if stamina <= 0.0:
			dashing = false
			player.shake(0.1)

	# Where the line meets the water.
	_lat = move_toward(_lat, 0.0 if tired else pull_dir * 0.6, dt * 0.8)
	var right := Vector3(-_fwd.z, 0.0, _fwd.x)
	var fp := Vector3(tip.x, 0.0, tip.z) + (_fwd * cos(_lat) + right * sin(_lat)) * dist
	fp.y = _water(fp) - (0.05 if tired else 0.35)
	_target = fp
	if _rng.randf() < dt * (6.0 if dashing else 1.5):
		_ripple(fp, 0.6 + (0.8 if dashing else 0.0))

	match debug_view:
		"run":
			combo = 3
			tap_t = 0.05
			tension = 0.6
			stamina = 0.7
		"tired":
			stamina = 0.0
			tension = 0.5
			dist = 6.0
		"snap":
			tension = 0.95
			_over_t = 0.0
	_over_t = _over_t + dt if tension >= 1.0 else maxf(0.0, _over_t - dt)
	_slack_t = _slack_t + dt if (tension < 0.08 and not tired) else 0.0
	if _over_t > 0.45 + 0.15 * _lv("line"):
		_say("툭! 줄이 끊어졌다")
		_clear()
	elif _slack_t > 2.5:
		_say("바늘이 빠졌다…")
		_clear()
	elif dist > _max_line():
		_say("줄이 다 풀려 버렸다…")
		_clear()
	elif dist <= LAND_DIST:
		_land()


func fish_price() -> int:
	if _fish.is_empty():
		return 0
	var mid: float = (_fish["min"] + _fish["max"]) * 0.5
	var size_k: float = _fish_cm / Data.variant(_variant)[3] / mid
	return int(round(_fish["price"] * pow(size_k, 2.0) * Data.variant(_variant)[4]))


func _land() -> void:
	state = State.LANDED
	tension = 0.0
	dashing = false
	var rec: Dictionary = net.act("record", [_fish["id"], _fish_cm, _variant])
	if _fish["id"] == Data.LEGEND_ID and rec["new"]:
		_say("첫 전설의 기록 · 번개를 먹은 청새치! [Tab] 도감")
	catch_info = {
		"name": _fish["name"], "cm": _fish_cm, "price": fish_price(), "desc": _fish["desc"],
		"new": rec["new"], "record": rec["record"], "new_variant": rec["new_variant"], "prize": rec["prize"],
		"variant": _variant, "id": _fish["id"],
	}
	player.shake(0.12)
	var length_m := _fish_cm / 100.0
	_held = Node3D.new()
	_held.top_level = true
	add_child(_held)
	var hang := Node3D.new()
	_held.add_child(hang)
	var model := Assets.load_fitted(Data.model_id(_fish), length_m)
	if model:
		Assets.tint_variant(model, _variant)
	if model:
		var size: Vector3 = model.get_meta("size", Vector3(length_m, 0.2, 0.1))
		model.position.y -= size.y * 0.5
		hang.add_child(model)
		if size.x >= size.y and size.x >= size.z:
			hang.rotation.z = PI * 0.5
		elif size.z >= size.y:
			hang.rotation.x = -PI * 0.5   # models have the head at +Z: head up
	hang.position = Vector3(0, -0.25 - length_m * 0.5, 0)


func _ripple(pos: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.28
	ring.outer_radius = 0.36
	ring.rings = 20
	ring.ring_segments = 3
	mi.mesh = ring
	var m := _unshaded(Color(1.0, 1.0, 1.0, 0.8))
	mi.material_override = m
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(pos.x, _water(pos) + 0.04, pos.z)
	_ripples.append([mi, m, 0.0, size])


func _update_ripples(dt: float) -> void:
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Array = _ripples[i]
		r[2] += dt
		var t: float = r[2] / 0.9
		if t >= 1.0:
			r[0].queue_free()
			_ripples.remove_at(i)
			continue
		var sc: float = (1.0 + 3.0 * t) * r[3]
		r[0].scale = Vector3(sc, 1.0, sc)
		r[1].albedo_color.a = 0.8 * (1.0 - t)


func _draw_line(active: bool) -> void:
	_line_mesh.clear_surfaces()
	if not active:
		return
	var a := _tip.global_position
	var b := _target
	if state == State.LANDED:
		b = a + Vector3(0, -0.25, 0)
	var sag := 0.0
	if state == State.WAITING or state == State.BITE:
		sag = a.distance_to(b) * 0.06
	elif state == State.FIGHT:
		sag = a.distance_to(b) * 0.05 * (1.0 - tension)
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 13:
		var t := i / 12.0
		var p := a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		_line_mesh.surface_add_vertex(p)
	_line_mesh.surface_end()


## Debug: put the rod into a given moment, for screenshots and tests.
func debug_scene(what: String) -> void:
	rod_out = true
	match what:
		"charge":
			state = State.CHARGING
			charge = 0.0
			_l_was = true
			debug_hold = true
		"bite":
			_bobber.visible = true
			_bobber.global_position = player.global_position + player.facing() * 14.0
			state = State.BITE
			bite_time = 99.0
		"fight":
			_bobber.global_position = player.global_position + player.facing() * 18.0
			_hook(_tip.global_position)
			_fish = Data.FISH[3]
			heft = "묵직하다!"
			tension = 0.62
			stamina = 0.55
			pull_dir = 1
			tilt = -0.8
			_phase_t = 99.0
			debug_hold = true      # keep reeling so the crank turns


func debug_land(index: int, cm: float, variant := "normal") -> void:
	_variant = variant
	rod_out = true
	_fish = Data.FISH[index]
	_fish_cm = cm
	_land()
