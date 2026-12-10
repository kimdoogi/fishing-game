extends Node3D
## The sea. Renders a camera-following water surface and answers "how high is the
## water at this point" on the CPU with the same Gerstner sum the shader uses.

const SHADER: Shader = preload("res://src/ocean/ocean.gdshader")

const CELL := 1.5            # facet size near the camera, metres
const SNAP := 4.5            # both meshes snap to this so vertices never swim
const INNER_HALF := 120.0
const OUTER_HOLE := 117.0
const FAR := 6000.0

## direction in degrees, steepness, wavelength in metres
const WAVES: Array = [
	[18.0, 0.105, 43.0],
	[-32.0, 0.095, 27.0],
	[64.0, 0.085, 15.5],
	[-75.0, 0.070, 9.3],
	[128.0, 0.055, 5.4],
	[5.0, 0.045, 3.1],
]

var time := 0.0
var wave_scale := 1.0

var _dirs := PackedVector2Array()
var _params := PackedVector2Array()
var _materials: Array[ShaderMaterial] = []
var _inner: MeshInstance3D
var _outer: MeshInstance3D


func _ready() -> void:
	for w in WAVES:
		var ang := deg_to_rad(w[0])
		_dirs.append(Vector2(cos(ang), sin(ang)))
		_params.append(Vector2(w[1], w[2]))

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.035
	noise.fractal_octaves = 2
	var noise_tex := NoiseTexture2D.new()
	noise_tex.width = 512
	noise_tex.height = 512
	noise_tex.seamless = true
	noise_tex.generate_mipmaps = true
	noise_tex.noise = noise

	# Fine uniform grid around the camera.
	var inner_coords := PackedFloat32Array()
	var v := -INNER_HALF
	while v <= INNER_HALF + 0.001:
		inner_coords.append(v)
		v += CELL
	_inner = _make_surface(_build_grid(inner_coords, inner_coords, 0.0), noise_tex, 0.0)

	# Coarse skirt out to the horizon, with a hole where the fine grid sits.
	var outer_coords := PackedFloat32Array()
	var pos := PackedFloat32Array()
	var step := 3.0
	v = OUTER_HOLE + step
	while v < FAR:
		pos.append(v)
		step *= 1.2
		v += step
	for i in range(pos.size() - 1, -1, -1):
		outer_coords.append(-pos[i])
	v = -OUTER_HOLE
	while v <= OUTER_HOLE + 0.001:
		outer_coords.append(v)
		v += SNAP
	for p in pos:
		outer_coords.append(p)
	_outer = _make_surface(_build_grid(outer_coords, outer_coords, OUTER_HOLE), noise_tex, -0.25)


func _make_surface(mesh: ArrayMesh, noise_tex: Texture2D, y_offset: float) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("wave_dirs", _dirs)
	mat.set_shader_parameter("wave_params", _params)
	mat.set_shader_parameter("wave_scale", wave_scale)
	mat.set_shader_parameter("foam_noise", noise_tex)
	mat.set_shader_parameter("y_offset", y_offset)
	_materials.append(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-FAR, -40.0, -FAR), Vector3(FAR * 2.0, 80.0, FAR * 2.0))
	add_child(mi)
	return mi


static func _build_grid(xs: PackedFloat32Array, zs: PackedFloat32Array, hole: float) -> ArrayMesh:
	var nx := xs.size()
	var nz := zs.size()
	var verts := PackedVector3Array()
	verts.resize(nx * nz)
	for j in nz:
		for i in nx:
			verts[j * nx + i] = Vector3(xs[i], 0.0, zs[j])
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			if hole > 0.0:
				var cx := (xs[i] + xs[i + 1]) * 0.5
				var cz := (zs[j] + zs[j + 1]) * 0.5
				if absf(cx) < hole and absf(cz) < hole:
					continue
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			# Alternate the diagonal so facets form diamonds instead of a combed look.
			if (i + j) % 2 == 0:
				idx.append_array([a, b, d, a, d, c])
			else:
				idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(delta: float) -> void:
	time += delta
	for mat in _materials:
		mat.set_shader_parameter("wave_time", time)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var p := cam.global_position
		var snapped_pos := Vector3(snappedf(p.x, SNAP), 0.0, snappedf(p.z, SNAP))
		_inner.global_position = snapped_pos
		_outer.global_position = snapped_pos


func set_wave_scale(s: float) -> void:
	wave_scale = s
	for mat in _materials:
		mat.set_shader_parameter("wave_scale", s)


## Water colours and clarity from a Data.LOOKS-style dictionary.
func set_look(d: Dictionary) -> void:
	for mat in _materials:
		mat.set_shader_parameter("color_shallow", d["shallow"])
		mat.set_shader_parameter("color_deep", d["deep"])
		mat.set_shader_parameter("color_abyss", d["abyss"])
		mat.set_shader_parameter("color_crest", d["crest"])
		mat.set_shader_parameter("color_horizon", d["horizon"])
		mat.set_shader_parameter("clarity", d["clarity"])


func set_boat(pos: Vector3, fwd: Vector2, speed: float, half_len: float, half_beam: float) -> void:
	for mat in _materials:
		mat.set_shader_parameter("boat_pos", pos)
		mat.set_shader_parameter("boat_fwd", fwd)
		mat.set_shader_parameter("boat_speed", speed)
		mat.set_shader_parameter("boat_half_len", half_len)
		mat.set_shader_parameter("boat_half_beam", half_beam)


func _displacement(x: float, z: float) -> Vector3:
	var d := Vector3.ZERO
	for i in _dirs.size():
		var dir := _dirs[i]
		var steep := _params[i].x * wave_scale
		var k := TAU / _params[i].y
		var c := sqrt(9.8 / k)
		var a := steep / k
		var f := k * (dir.x * x + dir.y * z - c * time)
		var co := cos(f)
		d.x += dir.x * a * co
		d.z += dir.y * a * co
		d.y += a * sin(f)
	return d


## Water height at a world XZ. Gerstner waves also push points sideways, so the
## source point is found by a few fixed-point steps.
func get_height(x: float, z: float) -> float:
	var px := x
	var pz := z
	for _i in 3:
		var d := _displacement(px, pz)
		px = x - d.x
		pz = z - d.z
	return _displacement(px, pz).y + global_position.y
