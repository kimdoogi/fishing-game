extends RefCounted
## Loads the generated models in assets/models and fits them to game dimensions.
## The generator normalises every model to about one unit, with no agreed facing,
## so each use site says how big the thing should be and which way it points.

const DIR := "res://assets/models/"


static func exists(asset: String) -> bool:
	return ResourceLoader.exists(DIR + asset + ".glb")


## Bounding box of every mesh under `root`, in `root`'s local space.
static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		if node is MeshInstance3D and node.mesh != null:
			var box: AABB = xf * node.mesh.get_aabb()
			out = box if first else out.merge(box)
			first = false
		for child in node.get_children():
			if child is Node3D:
				stack.append([child, xf * child.transform])
			else:
				stack.append([child, xf])
	return out


## Returns a holder node whose origin is the model's bottom-centre.
## `longest` is the size in metres of the model's longest side after scaling.
## `turn_deg` rotates the model about Y first, to point it down -Z.
static func load_fitted(asset: String, longest: float, turn_deg := 0.0) -> Node3D:
	var source := "fish_marlin" if asset == "legend_storm_marlin" else asset
	if not exists(source):
		return null
	var scene := load(DIR + source + ".glb") as PackedScene
	if scene == null:
		return null
	var model: Node3D = scene.instantiate()
	if asset == "legend_storm_marlin":
		if not _overlays.has(asset):
			var shader := Shader.new()
			shader.code = STORM_MARKS
			var marks := ShaderMaterial.new()
			marks.shader = shader
			_overlays[asset] = marks
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = _overlays[asset]
	model.rotation_degrees.y = turn_deg
	var holder := Node3D.new()
	holder.name = asset
	holder.add_child(model)
	var box := bounds(holder)
	var biggest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if biggest <= 0.0:
		return holder
	var s := longest / biggest
	model.scale *= s
	var centre := box.get_center() * s
	model.position -= Vector3(centre.x, box.position.y * s, centre.z)
	holder.set_meta("size", box.size * s)
	return holder


const STORM_MARKS := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void fragment() {
	float zig = abs(fract(UV.y * 6.0) - 0.5);
	float line = abs(fract(UV.x * 4.0 + zig * 0.9) - 0.5);
	float glow = (1.0 - smoothstep(0.012, 0.055, line)) * (0.65 + 0.25 * sin(TIME * 3.0));
	ALBEDO = vec3(1.0, 0.77, 0.19) * 2.0;
	ALPHA = glow;
}
"""

const RAINBOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_back;
void fragment() {
	float h = fract(TIME * 0.25 + (NODE_POSITION_WORLD.x + VERTEX.x + VERTEX.y) * 1.5);
	vec3 c = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	ALBEDO = mix(vec3(1.0), c * 1.4 + 0.25, 0.75);
}
"""
static var _overlays: Dictionary = {}


## Recolour a fish for its variant: gold or a flowing rainbow, over its own texture.
static func tint_variant(root: Node, variant: String) -> void:
	if variant != "gold" and variant != "rainbow":
		return
	if not _overlays.has(variant):
		if variant == "gold":
			# Polished gold over the whole fish, so a golden one is obviously golden.
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.76, 0.22, 0.82)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.85
			m.roughness = 0.28
			m.emission_enabled = true
			m.emission = Color(0.35, 0.22, 0.02)
			_overlays[variant] = m
		else:
			var sm := ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = RAINBOW_SHADER
			sm.shader = sh
			_overlays[variant] = sm
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_overlay = _overlays[variant]
