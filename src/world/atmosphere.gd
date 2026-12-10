extends Node3D
## Blends sky, fog, sunlight, water colour and wave height toward whichever zone
## the camera is in (Data.LOOKS), and runs the weather: rain and lightning in the
## storm, stars at night, tinted clouds that travel with the camera.

const Data := preload("res://src/data.gd")

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var ocean: Node3D
var wave_override := -1.0

var _look: Dictionary = {}
var _clouds: Node3D
var _cloud_mat: StandardMaterial3D
var _stars: MultiMeshInstance3D
## 0 under a bright sky, 1 under a black one (lamps glow brighter).
var darkness := 0.0
var _star_mat: StandardMaterial3D
var _rain: GPUParticles3D
var _bolt: MeshInstance3D
var _bolt_mesh := ImmediateMesh.new()
var _flash := 0.0
var _next_bolt := 4.0
var _rng := RandomNumberGenerator.new()
var _first := true


func _ready() -> void:
	_rng.randomize()
	_build_clouds()
	_build_stars()
	_build_rain()
	_bolt = MeshInstance3D.new()
	_bolt.mesh = _bolt_mesh
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 1.0, 0.85)
	bm.disable_fog = true
	_bolt.material_override = bm
	_bolt.top_level = true
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bolt)


func _build_clouds() -> void:
	_clouds = Node3D.new()
	add_child(_clouds)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_cloud_mat = StandardMaterial3D.new()
	_cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloud_mat.albedo_color = Color(1.3, 1.3, 1.3)
	_cloud_mat.disable_fog = true
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 7
	puff.rings = 4
	for i in 22:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(600.0, 1700.0)
		var cluster := Node3D.new()
		cluster.position = Vector3(cos(ang) * dist, rng.randf_range(200.0, 360.0), sin(ang) * dist)
		_clouds.add_child(cluster)
		var base := rng.randf_range(45.0, 90.0)
		for j in rng.randi_range(4, 7):
			var mi := MeshInstance3D.new()
			mi.mesh = puff
			mi.material_override = _cloud_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var s := base * rng.randf_range(0.55, 1.0)
			mi.scale = Vector3(s * 1.5, s * 0.75, s)
			mi.position = Vector3((j - 2.5) * base * 0.9, rng.randf_range(-8.0, 12.0), rng.randf_range(-20.0, 20.0))
			cluster.add_child(mi)


func _build_stars() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(7.0, 7.0)
	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.disable_fog = true
	_star_mat.albedo_color = Color(1.0, 1.0, 0.95, 0.0)
	quad.material = _star_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 1400
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in mm.instance_count:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.08, 1.0), rng.randf_range(-1, 1)).normalized()
		var s := rng.randf_range(0.4, 1.3)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), dir * 2600.0))
	_stars = MultiMeshInstance3D.new()
	_stars.multimesh = mm
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.custom_aabb = AABB(Vector3(-3000, -100, -3000), Vector3(6000, 3200, 6000))
	_stars.visible = false
	add_child(_stars)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 5000
	_rain.lifetime = 1.1
	_rain.preprocess = 1.0
	_rain.visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(55.0, 2.0, 55.0)
	pm.direction = Vector3(0.15, -1.0, 0.0)
	pm.spread = 3.0
	pm.initial_velocity_min = 38.0
	pm.initial_velocity_max = 46.0
	pm.gravity = Vector3(0, -9.8, 0)
	_rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.025, 1.1, 0.025)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.8, 0.85, 0.95, 0.45)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = dm
	_rain.draw_pass_1 = drop
	_rain.emitting = false
	_rain.top_level = true
	add_child(_rain)


func _blend(cam: Vector3) -> Dictionary:
	var base: Dictionary = Data.LOOKS["coast"]
	var out := base.duplicate()
	for z in Data.RING_ZONES:
		if not Data.LOOKS.has(z):
			continue
		var w: float = Data.zone_weight(z, cam)
		if w <= 0.0:
			continue
		var look: Dictionary = Data.LOOKS[z]
		for k in base.keys():
			var target = look.get(k, base[k])
			out[k] = lerp(out[k], target, w)
	return out


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var target := _blend(p)
	# Ease rather than snap, so a teleport or a zone edge never pops.
	if _first:
		_look = target
		_first = false
	else:
		var k := 1.0 - exp(-dt * 1.5)
		for key in target.keys():
			_look[key] = lerp(_look[key], target[key], k)

	sky_mat.sky_top_color = _look["sky_top"]
	var sky: Color = _look["sky_top"]
	darkness = clampf(1.0 - sky.get_luminance() * 1.6, 0.0, 1.0)
	sky_mat.sky_horizon_color = _look["sky_horizon"]
	sky_mat.ground_horizon_color = _look["sky_horizon"]
	sky_mat.ground_bottom_color = _look["deep"]
	env.fog_light_color = _look["fog_color"]
	env.fog_density = _look["fog_density"]
	env.ambient_light_energy = _look["ambient"] + _flash * 2.0
	sun.light_color = _look["sun_color"]
	sun.light_energy = _look["sun_energy"] + _flash * 3.0
	sky_mat.sky_energy_multiplier = 1.0 + _flash * 2.5
	_cloud_mat.albedo_color = _look["cloud"]
	ocean.set_look(_look)
	ocean.set_wave_scale(wave_override if wave_override >= 0.0 else _look["waves"])

	_clouds.position = Vector3(p.x, 0.0, p.z)
	_stars.position = Vector3(p.x, 0.0, p.z)
	_stars.visible = _look["stars"] > 0.02
	_star_mat.albedo_color.a = _look["stars"]

	var rain: float = _look["rain"]
	_rain.emitting = rain > 0.15
	_rain.amount_ratio = clampf(rain, 0.0, 1.0)
	_rain.global_position = p + Vector3(0.0, 28.0, 0.0)

	# Lightning: a flash, a jagged bolt somewhere ahead, and a second flicker.
	_flash = maxf(0.0, _flash - dt * 5.0)
	_bolt_mesh.clear_surfaces()
	if rain > 0.5:
		_next_bolt -= dt
		if _next_bolt <= 0.0:
			_next_bolt = _rng.randf_range(3.0, 8.0)
			_flash = 1.0
			_strike(p)
		elif _next_bolt > 0.0 and _flash > 0.6:
			_draw_bolt()


var _bolt_pts := PackedVector3Array()


func _strike(p: Vector3) -> void:
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(250.0, 600.0)
	var x := p.x + cos(a) * d
	var z := p.z + sin(a) * d
	_bolt_pts.clear()
	var y := 320.0
	while y > 0.0:
		_bolt_pts.append(Vector3(x, y, z))
		x += _rng.randf_range(-18.0, 18.0)
		z += _rng.randf_range(-18.0, 18.0)
		y -= _rng.randf_range(20.0, 40.0)
	_bolt_pts.append(Vector3(x, 0.0, z))
	_draw_bolt()


func _draw_bolt() -> void:
	if _bolt_pts.size() < 2:
		return
	for o in [Vector3.ZERO, Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		_bolt_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for q in _bolt_pts:
			_bolt_mesh.surface_add_vertex(q + o)
		_bolt_mesh.surface_end()
