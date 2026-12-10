extends Node3D
## Builds the sea zones out of Data.features(): coral shallows, fog islands, storm
## stacks, ice floes, the trench and the land beyond the map. A generated model is
## used where one exists (assets/models/prop_*.glb); otherwise a low-poly stand-in.
## Also animates what moves: the lighthouse beam, the ghost ship, orcas, tentacles,
## the aurora, floating islands and the creatures in the sky.

const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")

var ocean: Node3D
var bait_master := Node3D.new()
var wreck_pos := Vector2.ZERO
var ghost_ship: Node3D


func near_ghost(p: Vector3, radius: float) -> bool:
	if not ghost_ship:
		return false
	var g := ghost_ship.global_position
	return Vector2(p.x - g.x, p.z - g.z).length() <= radius

var _mats: Dictionary = {}
var _anim: Array = []          # {node, kind, ...}
var _aurora: Array[ShaderMaterial] = []
var _upfall_mat: ShaderMaterial
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _root: Node3D                 # where the zone being built goes
var _zone_roots: Dictionary = {}  # zone -> Node3D, hidden when far away


func _ready() -> void:
	_rng.seed = 4242
	for z in ["coral", "fog", "storm", "ice", "trench", "beyond"]:
		_root = Node3D.new()
		_root.name = z
		add_child(_root)
		_zone_roots[z] = _root
		call("_build_" + z)
	_build_bait_master()


# --------------------------------------------------------------------- helpers

func _mat(color: Color, emit := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emit, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = 0.85
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if far > 0.0:
		mi.visibility_range_end = far
	(parent if parent else _root).add_child(mi)
	return mi


func _cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


func _ball(r: float, seg := 7, rings := 4) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return m


func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Drops a fitted prop so `frac` of its height is below the waterline.
func _sink(node: Node3D, frac: float) -> void:
	node.position.y = -node.get_meta("size", Vector3.ONE).y * frac


## A generated prop if it exists, sized so its longest side is `longest` metres.
func _prop(asset: String, longest: float, pos: Vector3, yaw: float, parent: Node3D = null) -> Node3D:
	var node := Assets.load_fitted(asset, longest)
	if node == null:
		return null
	node.position = pos
	node.rotation.y = yaw
	(parent if parent else _root).add_child(node)
	return node


func _build_bait_master() -> void:
	add_child(bait_master)
	bait_master.position = _v3(Data.BAIT_MASTER)
	_prop("harbor_rowboat", 5.1, Vector3(0,-0.4,0), PI/2, bait_master)
	var angler := _prop("ajeossi_pink", 1.8, Vector3(0,0.27,0.15), PI/4, bait_master)
	var idle := angler.find_child("AnimationPlayer", true, false) as AnimationPlayer if angler else null
	if idle and idle.has_animation("idle"):
		idle.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		idle.play("idle")
	var grip := Vector3(0.33,1.24,0.30)
	var tip := Vector3(2.85,2.05,-0.84)
	var cork := Vector3(3.7,0.06,-1.2)
	_tackle_segment(grip, tip, 0.035, _mat(Color("#665846")))
	_tackle_segment(tip, cork, 0.009, _mat(Color("#d1dade")))
	_mi(_ball(0.09), _mat(Color("#ee643a")), cork, bait_master)


func _tackle_segment(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var piece := _mi(_cyl(radius * 0.65, radius, a.distance_to(b)), material, (a+b)*0.5, bait_master)
	piece.quaternion = Quaternion(Vector3.UP, (b-a).normalized())


func _pine(parent: Node3D, base: Vector3, h: float) -> void:
	_mi(_cyl(0.25, 0.4, h * 0.3), _mat(Color(0.42, 0.30, 0.22)), base + Vector3(0, h * 0.15, 0), parent)
	for i in 3:
		var s := 1.0 - i * 0.25
		_mi(_cyl(0.0, h * 0.28 * s, h * 0.42), _mat(Color(0.20, 0.42, 0.30)),
			base + Vector3(0, h * (0.38 + i * 0.2), 0), parent)


func _palm(parent: Node3D, base: Vector3, h: float, lean: float) -> void:
	var top := base
	var dir := Vector3(cos(lean), 0.0, sin(lean))
	for i in 4:
		var seg := Vector3(0, h / 4.0, 0) + dir * (0.25 * i)
		var mid := top + seg * 0.5
		var mi := _mi(_cyl(0.22, 0.3, seg.length(), 6), _mat(Color(0.62, 0.45, 0.28)), mid, parent)
		mi.look_at_from_position(mid, mid + seg, Vector3.FORWARD if absf(seg.normalized().y) > 0.99 else Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		top += seg
	for k in 6:
		var a := TAU * k / 6.0
		var leaf := _mi(BoxMesh.new(), _mat(Color(0.25, 0.68, 0.30)), top, parent)
		leaf.mesh.size = Vector3(0.7, 0.12, h * 0.45)
		leaf.rotation = Vector3(-0.45, a, 0.0)
		leaf.translate_object_local(Vector3(0, 0, -h * 0.2))


# ----------------------------------------------------------------------- coral

func _build_coral() -> void:
	var c: Vector2 = Data.ZONES["coral"]["center"]
	var r: float = Data.ZONES["coral"]["radius"]
	# Shallow sandy bottom: the water above it turns bright turquoise.
	_mi(_cyl(r + 20.0, r + 120.0, 6.0, 24), _mat(Color(0.95, 0.86, 0.62)), _v3(c, -6.0))
	for i in 14:
		var a := _rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * r * sqrt(_rng.randf()) * 0.9
		_mi(_cyl(_rng.randf_range(14.0, 30.0), _rng.randf_range(18.0, 36.0), 0.3, 9),
			_mat(Color(0.38, 0.62, 0.42)), _v3(p, -2.9), null, 500.0)
	var coral_cols := [Color(1.0, 0.45, 0.6), Color(1.0, 0.6, 0.25), Color(0.65, 0.4, 0.95), Color(1.0, 0.85, 0.3)]
	for f in Data.features("coral"):
		var p: Vector2 = f["pos"]
		match f["kind"]:
			"wreck":
				wreck_pos = p
				var wreck := _prop("prop_shipwreck", 30.0, _v3(p, 0.0), f["rot"])
				if wreck:
					_sink(wreck, 0.28)
					wreck.rotation.z = 0.12
				else:
					var hull := _mi(BoxMesh.new(), _mat(Color(0.45, 0.32, 0.22)), _v3(p, -1.0))
					hull.mesh.size = Vector3(7.0, 4.0, 24.0)
					hull.rotation = Vector3(0.25, f["rot"], 0.35)
					var mast := _mi(_cyl(0.3, 0.4, 12.0, 6), _mat(Color(0.40, 0.28, 0.18)), _v3(p, 4.0))
					mast.rotation = Vector3(0.5, f["rot"], 0.2)
				# A stranded sailor and their notebook mark the point to investigate from the boat.
				var remains := _prop("ajeossi_pink", 1.6, _v3(p + Vector2(0, 6), 2.0), f["rot"])
				if remains:
					remains.rotation.z = PI * 0.47
				var journal := BoxMesh.new()
				journal.size = Vector3(0.48, 0.10, 0.36)
				_mi(journal, _mat(Color("#aa7542")), _v3(p + Vector2(0.6, 6), 2.05))
			"palm_islet":
				var rr: float = f["r"]
				if not _prop("prop_palm_islet", rr * 2.4, _v3(p, -1.6), f["rot"]):
					_mi(_cyl(rr, rr * 1.4, 3.2, 10), _mat(Color(0.97, 0.89, 0.66)), _v3(p, -1.2))
					for k in 2:
						var a: float = f["rot"] + k * 2.4
						_palm(self, _v3(p + Vector2(cos(a), sin(a)) * rr * 0.35, 0.4), _rng.randf_range(6.0, 9.0), a)
			"coral":
				var rr: float = f["r"]
				var cn := _prop("prop_coral_cluster", rr * 1.6, _v3(p, -3.0), f["rot"])
				if cn:
					# Just under the surface, so it shows through the clear water.
					cn.position.y = -cn.get_meta("size", Vector3.ONE).y * 0.85 - 0.3
				else:
					for k in 4:
						var col: Color = coral_cols[(k + int(rr * 10.0)) % coral_cols.size()]
						var q := p + Vector2(_rng.randf_range(-rr, rr), _rng.randf_range(-rr, rr)) * 0.5
						_mi(_ball(rr * _rng.randf_range(0.25, 0.45), 6, 3), _mat(col), _v3(q, -2.6), null, 350.0)


# ------------------------------------------------------------------------- fog

func _build_fog() -> void:
	for f in Data.features("fog"):
		var p: Vector2 = f["pos"]
		match f["kind"]:
			"rock_islet", "lighthouse_islet":
				_rock_islet(p, f["r"], f["h"], f["rot"])
				if f["kind"] == "lighthouse_islet":
					_lighthouse(_v3(p, f["h"] - 1.0))
			"ghost_ship":
				var holder := preload("res://src/world/ghost_ship.gd").new()
				holder.center = p
				holder.ocean = ocean
				ghost_ship = holder
				_root.add_child(holder)
				for i in 8:
					var angle := i * TAU / 8.0
					var pos := Vector3(cos(angle) * 3.2, -0.3, 20.0 + sin(angle) * 2.0)
					var anchovy := _prop("fish_ghost_anchovy", 0.5, pos, -angle, holder)
					if anchovy:
						_anim.append({"node": anchovy, "kind": "bob", "base": -0.3, "amp": 0.24, "ph": angle, "speed": 1.7})


func _rock_islet(p: Vector2, r: float, h: float, rot: float) -> void:
	var node := Node3D.new()
	node.position = _v3(p, -4.0)
	node.rotation.y = rot
	_root.add_child(node)
	var slate := _mat(Color(0.40, 0.44, 0.52))
	_mi(_cyl(r * 0.55, r, h + 4.0, 7), slate, Vector3(0, (h + 4.0) * 0.5, 0), node)
	_mi(_cyl(r * 0.25, r * 0.6, h * 0.5, 6), _mat(Color(0.47, 0.50, 0.58)), Vector3(r * 0.5, h * 0.25, r * 0.3), node)
	_mi(_cyl(r * 0.5, r * 0.62, 1.2, 7), _mat(Color(0.33, 0.52, 0.38)), Vector3(0, h + 4.4, 0), node)
	for k in int(clampf(r / 6.0, 2.0, 6.0)):
		var a := TAU * k / 5.0 + rot
		_pine(node, Vector3(cos(a), 0, sin(a)) * r * 0.32 + Vector3(0, h + 4.8, 0), _rng.randf_range(6.0, 10.0))


func _lighthouse(base: Vector3) -> void:
	var lh := Assets.load_fitted("harbor_lighthouse", 20.0, 90.0)
	var top := 20.0
	if lh:
		lh.position = base
		_root.add_child(lh)
	else:
		_mi(_cyl(2.0, 3.0, 18.0, 10), _mat(Color(0.95, 0.95, 0.95)), base + Vector3(0, 9.0, 0))
	var pivot := Node3D.new()
	pivot.position = base + Vector3(0, top * 0.86, 0)
	_root.add_child(pivot)
	var beam := MeshInstance3D.new()
	var cone := _cyl(9.0, 0.4, 140.0, 12)
	beam.mesh = cone
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.92, 0.6, 0.12)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.rotation.x = -PI * 0.5
	beam.position = Vector3(0, 0, -70.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(beam)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.92, 0.6)
	spot.light_energy = 8.0
	spot.spot_range = 220.0
	spot.spot_angle = 8.0
	pivot.add_child(spot)
	var lamp := _mi(_ball(1.2), _mat(Color(1.0, 0.9, 0.5), 4.0), Vector3.ZERO, pivot)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anim.append({"node": pivot, "kind": "spin", "speed": 0.7})


# ----------------------------------------------------------------------- storm

func _build_storm() -> void:
	for f in Data.features("storm"):
		var p: Vector2 = f["pos"]
		var h: float = f["h"]
		var r: float = f["r"]
		var stack := _prop("prop_sea_stack", h + 8.0, _v3(p, 0.0), f["rot"])
		if stack:
			_sink(stack, 0.15)
		else:
			var dark := _mat(Color(0.22, 0.24, 0.30))
			var node := Node3D.new()
			node.position = _v3(p, -6.0)
			node.rotation.y = f["rot"]
			_root.add_child(node)
			_mi(_cyl(r * 0.45, r, h + 6.0, 6), dark, Vector3(0, (h + 6.0) * 0.5, 0), node)
			_mi(_cyl(r * 0.1, r * 0.5, h * 0.35, 5), dark, Vector3(r * 0.2, h + 6.0 + h * 0.15, 0), node)


# ------------------------------------------------------------------------- ice

func _build_ice() -> void:
	var c: Vector2 = Data.ZONES["ice"]["center"]
	var snow := _mat(Color(0.95, 0.98, 1.0))
	var blue := _mat(Color(0.62, 0.84, 0.97))
	for f in Data.features("ice"):
		var p: Vector2 = f["pos"]
		var r: float = f["r"]
		match f["kind"]:
			"iceberg":
				var h: float = f["h"]
				var berg_m := _prop("prop_iceberg", h * 1.6, _v3(p, 0.0), f["rot"])
				if berg_m:
					_sink(berg_m, 0.58)
				else:
					var berg := _mi(_ball(1.0, 6, 3), snow, _v3(p, h * 0.25))
					berg.scale = Vector3(r, h, r * 0.8)
					berg.rotation.y = f["rot"]
					_mi(_cyl(r * 1.05, r * 1.2, 2.0, 6), blue, _v3(p, -0.6))
			"floe":
				var floe := _mi(_cyl(r * 0.92, r, 1.2, 7), snow, _v3(p, -0.3), null, 1200.0)
				floe.rotation.y = f["rot"]
				_mi(_cyl(r * 1.0, r * 1.04, 0.5, 7), blue, _v3(p, -0.75), null, 900.0)
	# Orca pods: black fins cutting circles between the floes.
	for i in 3:
		var a := TAU * i / 3.0
		var pod := Node3D.new()
		_root.add_child(pod)
		for k in 3:
			var fin := _mi(PrismMesh.new(), _mat(Color(0.05, 0.06, 0.08)), Vector3(k * 4.0, 0.6, k * 3.0), pod)
			fin.mesh.size = Vector3(1.4, 1.6 - k * 0.3, 0.3)
			fin.rotation.y = PI * 0.5
		_anim.append({"node": pod, "kind": "orbit_sea", "c": c + Vector2(cos(a), sin(a)) * 220.0,
			"rad": 60.0, "speed": 0.12 + i * 0.03, "ph": a, "y": 0.2})
	# Aurora curtains high above the floes.
	var shader := Shader.new()
	shader.code = AURORA_SHADER
	for i in 5:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("intensity", 0.0)
		m.set_shader_parameter("seed", float(i) * 1.7)
		_aurora.append(m)
		var curtain := MeshInstance3D.new()
		curtain.mesh = _ribbon(900.0 + i * 120.0, 160.0, 64)
		curtain.material_override = m
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		curtain.position = _v3(c + Vector2(-200.0 + i * 90.0, -300.0 + i * 140.0), 260.0 + i * 25.0)
		curtain.rotation.y = 0.3 * i - 0.5
		curtain.custom_aabb = AABB(Vector3(-800, -200, -200), Vector3(1600, 600, 400))
		_root.add_child(curtain)


func _ribbon(length: float, height: float, seg: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var t := float(i) / seg
		var x := (t - 0.5) * length
		var z := sin(t * 9.0) * 60.0
		verts.append(Vector3(x, 0.0, z))
		verts.append(Vector3(x, height, z))
		uvs.append(Vector2(t, 0.0))
		uvs.append(Vector2(t, 1.0))
		if i < seg:
			var a := i * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


const AURORA_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float intensity = 0.0;
uniform float seed = 0.0;
void vertex() {
	VERTEX.z += sin(VERTEX.x * 0.008 + TIME * 0.35 + seed) * 40.0;
	VERTEX.y += sin(VERTEX.x * 0.02 + TIME * 0.6 + seed) * 12.0 * UV.y;
}
void fragment() {
	float wave = 0.5 + 0.5 * sin(UV.x * 60.0 + TIME * 1.3 + seed * 3.0);
	float fade = smoothstep(0.0, 0.25, UV.y) * (1.0 - UV.y) * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	vec3 col = mix(vec3(0.15, 1.0, 0.55), vec3(0.55, 0.3, 1.0), UV.y * UV.y);
	ALBEDO = col * (0.6 + 0.4 * wave) * fade * intensity * 1.6;
}
"""


# ---------------------------------------------------------------------- trench

func _build_trench() -> void:
	var dark := _mat(Color(0.10, 0.07, 0.16))
	var cyan := _mat(Color(0.35, 1.0, 0.9), 5.0)
	var pink := _mat(Color(1.0, 0.4, 0.85), 5.0)
	for f in Data.features("trench"):
		var p: Vector2 = f["pos"]
		var r: float = f["r"]
		match f["kind"]:
			"spire":
				var h: float = f["h"]
				var node := Node3D.new()
				node.position = _v3(p, -5.0)
				node.rotation.y = f["rot"]
				_root.add_child(node)
				_mi(_cyl(r * 0.2, r, h + 5.0, 5), dark, Vector3(0, (h + 5.0) * 0.5, 0), node)
				_mi(_cyl(r * 0.05, r * 0.35, h * 0.4, 5), dark, Vector3(r * 0.4, h * 0.3, r * 0.2), node)
				for k in 4:
					var crystal := _mi(_cyl(0.0, 1.2, 4.0, 4), cyan if k % 2 == 0 else pink,
						Vector3(_rng.randf_range(-r, r) * 0.5, _rng.randf_range(4.0, h), _rng.randf_range(-r, r) * 0.5), node)
					crystal.rotation = Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
			"tentacle":
				_tentacle(p, f["h"], f["rot"])
			"lure":
				# An anglerfish's lure hanging over the water, bobbing on its stalk.
				var orb := _mi(_ball(r, 10, 6), _mat(Color(0.6, 1.0, 0.95), 8.0), _v3(p, f["h"]))
				orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var stalk := _mi(_cyl(0.12, 0.25, f["h"] + 4.0, 5), dark, Vector3(0, -(f["h"] + 4.0) * 0.5, 0), orb)
				stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var light := OmniLight3D.new()
				light.light_color = Color(0.5, 1.0, 0.9)
				light.light_energy = 4.0
				light.omni_range = 45.0
				orb.add_child(light)
				_anim.append({"node": orb, "kind": "bob", "base": orb.position.y, "amp": 1.2, "ph": _rng.randf() * TAU, "speed": 0.7})
			"jelly":
				var j := _mi(_ball(r, 8, 4), pink if int(p.x) % 2 == 0 else cyan, _v3(p, -_rng.randf_range(0.6, 3.0)), null, 320.0)
				j.scale = Vector3(1.0, 0.7, 1.0)
				j.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_anim.append({"node": j, "kind": "bob", "base": j.position.y, "amp": 0.6, "ph": _rng.randf() * TAU, "speed": 0.8})


func _tentacle(p: Vector2, h: float, rot: float) -> void:
	var root := Node3D.new()
	root.position = _v3(p, -3.0)
	root.rotation.y = rot
	_root.add_child(root)
	var body := _mat(Color(0.32, 0.12, 0.42))
	var glow := _mat(Color(0.35, 1.0, 0.9), 4.0)
	var segs: Array[Node3D] = []
	var parent := root
	var n := 10
	for i in n:
		var joint := Node3D.new()
		joint.position = Vector3(0, 0 if i == 0 else h / n, 0)
		parent.add_child(joint)
		var rad := lerpf(2.2, 0.4, float(i) / n) * h / 20.0
		_mi(_cyl(rad * 0.85, rad, h / n + 0.3, 8), body, Vector3(0, h / n * 0.5, 0), joint)
		var sucker := _mi(_ball(rad * 0.35, 6, 3), glow, Vector3(0, h / n * 0.5, rad * 0.9), joint)
		sucker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		segs.append(joint)
		parent = joint
	_anim.append({"node": root, "kind": "tentacle", "segs": segs, "ph": _rng.randf() * TAU})


# ---------------------------------------------------------------------- beyond

func _build_beyond() -> void:
	var c: Vector2 = Data.ZONES["beyond"]["center"]
	var grass := _mat(Color(0.55, 0.88, 0.55))
	var rock := _mat(Color(0.62, 0.55, 0.78))
	var crystal := _mat(Color(0.75, 0.6, 1.0), 2.0)
	_upfall_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = UPFALL_SHADER
	_upfall_mat.shader = sh
	for f in Data.features("beyond"):
		var p: Vector2 = f["pos"]
		var r: float = f["r"]
		match f["kind"]:
			"floating_island":
				var node := Node3D.new()
				node.position = _v3(p, f["h"])
				node.rotation.y = f["rot"]
				_root.add_child(node)
				if not _prop("prop_floating_island", r * 2.4, Vector3(0, -r * 0.8, 0), 0.0, node):
					_mi(_cyl(r, 0.5, r * 1.6, 7), rock, Vector3(0, -r * 0.8, 0), node)
					_mi(_cyl(r * 1.02, r, 2.0, 7), grass, Vector3(0, 1.0, 0), node)
					var tree := _mi(_ball(r * 0.3, 7, 4), _mat(Color(1.0, 0.6, 0.8)), Vector3(r * 0.2, r * 0.45, 0), node)
					tree.scale = Vector3(1.0, 0.85, 1.0)
					_mi(_cyl(0.4, 0.6, r * 0.3, 6), _mat(Color(0.55, 0.4, 0.3)), Vector3(r * 0.2, r * 0.15, 0), node)
					for k in 3:
						_mi(_cyl(0.0, 1.0, 3.5, 4), crystal, Vector3(_rng.randf_range(-r, r) * 0.3, -r * 1.2 - k, _rng.randf_range(-r, r) * 0.3), node)
				_anim.append({"node": node, "kind": "bob", "base": node.position.y, "amp": 3.0, "ph": _rng.randf() * TAU, "speed": 0.25})
			"upfall":
				# Water pouring upward from the sea into the sky.
				var col := _mi(_cyl(r * 1.4, r * 2.4, 260.0, 16), _upfall_mat, _v3(p, 129.0))
				col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_mi(_cyl(r * 2.2, r * 2.6, 0.4, 16), _mat(Color(1.0, 1.0, 1.0), 0.5, 0.7), _v3(p, 0.1))
	# The star whale and the cloud rays glide in circles overhead.
	var whale := Node3D.new()
	_root.add_child(whale)
	# The whale model lies along X with its head ~20 degrees toward +Z; turn it to +Z.
	if not _prop("prop_sky_whale", 70.0, Vector3.ZERO, deg_to_rad(-70.0), whale):
		var body := _mi(_ball(1.0, 10, 6), _mat(Color(0.35, 0.32, 0.75)), Vector3.ZERO, whale)
		body.scale = Vector3(9.0, 8.0, 32.0)
		var tail := _mi(BoxMesh.new(), _mat(Color(0.35, 0.32, 0.75)), Vector3(0, 0, -32.0), whale)
		tail.mesh.size = Vector3(26.0, 1.5, 8.0)
		for k in 30:
			_mi(_ball(0.9, 5, 3), _mat(Color(1.0, 0.95, 0.6), 3.0),
				Vector3(_rng.randf_range(-7, 7), _rng.randf_range(3, 7.5), _rng.randf_range(-28, 26)), whale)
	_anim.append({"node": whale, "kind": "orbit_sky", "c": c, "rad": 260.0, "speed": 0.045, "ph": 0.0, "y": 140.0})
	for i in 3:
		var ray := Node3D.new()
		_root.add_child(ray)
		if not _prop("fish_sky_ray", 14.0, Vector3.ZERO, 0.0, ray):
			var b := _mi(_ball(1.0, 8, 4), _mat(Color(1.0, 1.0, 1.0)), Vector3.ZERO, ray)
			b.scale = Vector3(7.0, 0.8, 4.0)
		_anim.append({"node": ray, "kind": "orbit_sky", "c": c + Vector2(cos(i * 2.1), sin(i * 2.1)) * 150.0,
			"rad": 80.0, "speed": 0.11 + i * 0.02, "ph": i * 2.0, "y": 45.0 + i * 15.0})
	# Schools of ordinary fish swimming through the air.
	var kinds := ["fish_mackerel", "fish_horse_mackerel", "fish_red_seabream"]
	for s in 4:
		var school := Node3D.new()
		_root.add_child(school)
		for k in 9:
			var fish := Assets.load_fitted(kinds[(s + k) % kinds.size()], 1.4, 0.0)
			if fish:
				fish.position = Vector3(_rng.randf_range(-5, 5), _rng.randf_range(-3, 3), _rng.randf_range(-6, 6))
				school.add_child(fish)
		_anim.append({"node": school, "kind": "orbit_sky", "c": c + Vector2(cos(s * 1.6), sin(s * 1.6)) * 220.0,
			"rad": 50.0 + s * 10.0, "speed": 0.2 + s * 0.04, "ph": s * 1.3, "y": 18.0 + s * 8.0})


const UPFALL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float stripes = 0.5 + 0.5 * sin(UV.x * 40.0) * sin(UV.y * 30.0 - TIME * 6.0);
	float fade = smoothstep(1.0, 0.75, UV.y);
	ALBEDO = mix(vec3(0.70, 0.88, 1.0), vec3(1.0), stripes * 0.6);
	ALPHA = (0.18 + 0.3 * stripes) * fade;
}
"""


# ------------------------------------------------------------------- animation

func _process(dt: float) -> void:
	_t += dt
	bait_master.position.y = ocean.get_height(Data.BAIT_MASTER.x, Data.BAIT_MASTER.y)
	bait_master.rotation.z = sin(_t * 1.35) * 0.035
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cp := Vector2(cam.global_position.x, cam.global_position.z)
		for z in _zone_roots:
			var reach: float = Data.ZONES[z]["radius"] + (1700.0 if z == "storm" else 700.0)
			_zone_roots[z].visible = cp.distance_to(Data.ZONES[z]["center"]) < reach
		var w: float = Data.zone_weight("ice", cam.global_position)
		for m in _aurora:
			m.set_shader_parameter("intensity", w)
	for a in _anim:
		var node: Node3D = a["node"]
		match a["kind"]:
			"spin":
				node.rotation.y += a["speed"] * dt
			"bob":
				node.position.y = a["base"] + sin(_t * a["speed"] + a["ph"]) * a["amp"]
			"drift", "orbit_sea":
				var ang: float = a["ph"] + _t * a["speed"]
				var p: Vector2 = a["c"] + Vector2(cos(ang), sin(ang)) * a["rad"]
				var y: float = a.get("y", 0.0)
				if ocean:
					y += ocean.get_height(p.x, p.y)
				node.position = Vector3(p.x, y, p.y)
				node.rotation.y = -ang
				if a["kind"] == "drift":
					node.rotation.z = sin(_t * 0.6) * 0.05
			"orbit_sky":
				var ang: float = a["ph"] + _t * a["speed"]
				var p: Vector2 = a["c"] + Vector2(cos(ang), sin(ang)) * a["rad"]
				node.position = Vector3(p.x, a["y"] + sin(_t * 0.4 + a["ph"]) * 6.0, p.y)
				node.rotation = Vector3(0.0, -ang, sin(_t * 0.3 + a["ph"]) * 0.15)
			"tentacle":
				var i := 0
				for seg in a["segs"]:
					seg.rotation.x = sin(_t * 0.9 + a["ph"] + i * 0.45) * 0.22
					seg.rotation.z = cos(_t * 0.7 + a["ph"] + i * 0.3) * 0.12
					i += 1
