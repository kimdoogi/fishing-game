extends Node3D
## Another crew member as seen from here: an ajeossi model (colour by seat), name
## tag, idle/walk/run, a rod with line and float, and the fish they just landed.
## Fed by Net._body() 15 times a second; positions are smoothed between packets.

const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")
const BoatScript := preload("res://src/boat/boat.gd")

## Seat colours: model + shirt tint.
const SEATS: Array = [
	["ajeossi_yellow", Color(1, 1, 1)],
	["ajeossi_pink", Color(1, 1, 1)],
	["ajeossi_yellow", Color(0.6, 0.85, 1.25)],
	["ajeossi_pink", Color(0.75, 1.2, 0.75)],
]
const SEAT_COLORS: Array = [Color("#f5b82e"), Color("#ff7aa8"), Color("#5bb8ff"), Color("#5fd08a")]

var boat: Node3D
var ocean: Node3D

var _model: Node3D
var _anim: AnimationPlayer
var _tag: Label3D
var _rod: Node3D
var _tip: Node3D
var _float: MeshInstance3D
var _line: MeshInstance3D
var _line_mesh := ImmediateMesh.new()
var _held: Node3D
var _held_t := 0.0

var _aboard := false
var _target := Vector3.ZERO     # boat-local (aboard) or world
var _pos := Vector3.ZERO
var _yaw := 0.0
var _speed := 0.0
var _helm := false
var _fish_state := 0
var _bob := Vector3.ZERO
var _tension := 0.0
var _rod_out := false
var _first := true


func setup(pname: String, seat: int) -> void:
	var look: Array = SEATS[seat % SEATS.size()]
	_model = Assets.load_fitted(look[0], 1.6, 90.0)
	if _model == null:
		_model = Node3D.new()
		var cap := MeshInstance3D.new()
		cap.mesh = CapsuleMesh.new()
		cap.position.y = 0.9
		_model.add_child(cap)
	add_child(_model)
	if look[1] != Color(1, 1, 1):
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.albedo_color = look[1]
			m.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			(mi as MeshInstance3D).material_overlay = m
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for a in ["idle", "walk", "run"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if _anim.has_animation("idle"):
			_anim.play("idle")

	_tag = Label3D.new()
	_tag.text = pname
	_tag.font = load("res://src/ui/style.gd").font(900)
	_tag.font_size = 48
	_tag.outline_size = 14
	_tag.pixel_size = 0.006
	_tag.modulate = SEAT_COLORS[seat % SEAT_COLORS.size()]
	_tag.outline_modulate = Color("#1b2a3d")
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.position = Vector3(0, 2.05, 0)
	add_child(_tag)

	# A plain rod held out in front at chest height.
	_rod = Node3D.new()
	_rod.position = Vector3(0.25, 1.15, -0.25)
	_rod.rotation_degrees.x = 35.0
	add_child(_rod)
	var blank := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.02
	cyl.height = 1.9
	cyl.radial_segments = 6
	blank.mesh = cyl
	blank.position = Vector3(0, 0, -0.95)
	blank.rotation_degrees.x = 90.0
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.15, 0.15, 0.18)
	blank.material_override = rm
	_rod.add_child(blank)
	_tip = Node3D.new()
	_tip.position = Vector3(0, 0, -1.9)
	_rod.add_child(_tip)
	_rod.visible = false

	_float = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.06
	sph.height = 0.12
	_float.mesh = sph
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.3, 0.2)
	_float.material_override = fm
	_float.top_level = true
	_float.visible = false
	add_child(_float)

	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.top_level = true
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.95, 0.95, 0.95, 0.8)
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.material_override = lm
	add_child(_line)


## One body packet from Net._body_state().
func apply(st: Dictionary) -> void:
	_aboard = st.get("a", false)
	var p: Array = st.get("p", [0, 0, 0])
	_target = Vector3(p[0], p[1], p[2])
	_yaw = st.get("y", 0.0)
	_speed = st.get("v", 0.0)
	_helm = st.get("h", false)
	_rod_out = st.get("ro", false)
	_fish_state = st.get("fs", 0)
	var b: Array = st.get("fb", [])
	if b.size() == 3:
		_bob = Vector3(b[0], b[1], b[2])
	_tension = st.get("ft", 0.0)
	if _first:
		_pos = _target
		_first = false


func show_catch(fish_id: String, cm: float, variant: String) -> void:
	if _held:
		_held.queue_free()
	var fish := Data.fish_by_id(fish_id)
	_held = Assets.load_fitted(Data.model_id(fish), clampf(cm / 100.0, 0.25, 1.6), 90.0)
	if _held == null:
		return
	Assets.tint_variant(_held, variant)
	_held.position = Vector3(0.0, 1.5, -0.45)
	_held.rotation_degrees.z = 70.0
	add_child(_held)
	_held_t = 5.0


func _process(dt: float) -> void:
	var k := 1.0 - exp(-dt * 12.0)
	_pos = _pos.lerp(_target, k)
	var world_yaw := _yaw
	if _aboard and boat:
		var bt: Transform3D = boat.global_transform
		global_position = bt * (_pos + Vector3(0.0, -0.05, 0.0))
		world_yaw += boat.yaw
	else:
		global_position = _pos
	rotation = Vector3(0.0, world_yaw, 0.0)

	if _anim:
		var want := "idle"
		if _speed > 4.2:
			want = "run"
		elif _speed > 0.6:
			want = "walk"
		if _anim.current_animation != want and _anim.has_animation(want):
			_anim.play(want, 0.2)

	_rod.visible = _rod_out
	var casting := _rod_out and _fish_state >= 2 and _fish_state <= 5
	_float.visible = casting
	_line_mesh.clear_surfaces()
	if casting:
		_float.global_position = _bob
		_rod.rotation_degrees.x = 35.0 + 20.0 * _tension
		_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		_line_mesh.surface_add_vertex(_tip.global_position)
		_line_mesh.surface_add_vertex(_bob)
		_line_mesh.surface_end()
	else:
		_rod.rotation_degrees.x = 35.0

	if _held:
		_held_t -= dt
		_held.rotation_degrees.y += dt * 20.0
		if _held_t <= 0.0:
			_held.queue_free()
			_held = null
