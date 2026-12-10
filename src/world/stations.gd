## Galley gear built in code: the cutting-board table (통통배~), the camping
## burner (연안 어선~), and pieces the deep-sea boat's cabin uses (stove, bunk,
## table). Each builder returns a Node3D whose origin sits on the floor, front
## toward -Z (where the cook stands).
extends RefCounted

const GroundShader := preload("res://src/world/ground.gdshader")


static func build(kind: String) -> Node3D:
	match kind:
		"board":
			return board_table()
		"burner":
			return burner()
		"galley":
			return stove()
		"bunk":
			return bunk()
	return Node3D.new()


static func mat(color: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


static func wood(color: Color, tile := 0.12) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GroundShader
	m.set_shader_parameter("pattern", 1)
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("line_color", color.darkened(0.4))
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("water_y", -100.0)
	m.set_shader_parameter("object_space", true)   # props ride on boats: grain must not slide
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, material: Material, seg := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = seg
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


## A small folding table with a thick wooden cutting board and a knife.
static func board_table() -> Node3D:
	var root := Node3D.new()
	root.name = "CuttingBoard"
	var leg := mat(Color(0.55, 0.57, 0.6), 0.5)
	for x in [-0.32, 0.32]:
		for z in [-0.2, 0.2]:
			cyl(root, 0.018, 0.78, Vector3(x, 0.39, z), leg, 6)
	box(root, Vector3(0.8, 0.04, 0.5), Vector3(0, 0.8, 0), mat(Color(0.86, 0.88, 0.9), 0.4))
	box(root, Vector3(0.52, 0.05, 0.34), Vector3(0.02, 0.845, 0.0), wood(Color(0.86, 0.68, 0.45), 0.09))
	# Knife: steel blade and a dark handle.
	var knife := Node3D.new()
	knife.position = Vector3(0.2, 0.876, -0.04)
	knife.rotation_degrees.y = -20.0
	root.add_child(knife)
	box(knife, Vector3(0.2, 0.006, 0.04), Vector3(0.0, 0, 0), mat(Color(0.88, 0.9, 0.93), 0.2))
	box(knife, Vector3(0.11, 0.022, 0.028), Vector3(0.155, 0.004, 0), mat(Color(0.15, 0.1, 0.08)))
	# A dish of soy sauce and a sprig of green, so it reads as a sashimi spot.
	cyl(root, 0.05, 0.02, Vector3(-0.3, 0.83, -0.12), mat(Color(0.95, 0.95, 0.95), 0.3))
	cyl(root, 0.04, 0.012, Vector3(-0.3, 0.842, -0.12), mat(Color(0.18, 0.08, 0.04), 0.2))
	box(root, Vector3(0.08, 0.01, 0.05), Vector3(-0.15, 0.876, 0.08), mat(Color(0.3, 0.7, 0.3)))
	return root


## A camping gas burner on a crate, with a small pan and a blue flame that flickers.
static func burner() -> Node3D:
	var root := Node3D.new()
	root.name = "Burner"
	box(root, Vector3(0.6, 0.6, 0.45), Vector3(0, 0.3, 0), wood(Color(0.62, 0.45, 0.3), 0.15))
	box(root, Vector3(0.36, 0.09, 0.3), Vector3(0, 0.645, 0), mat(Color(0.75, 0.12, 0.1), 0.4))
	box(root, Vector3(0.1, 0.05, 0.02), Vector3(0.1, 0.65, -0.16), mat(Color(0.1, 0.1, 0.1)))
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.07
	torus.outer_radius = 0.09
	torus.rings = 12
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = mat(Color(0.2, 0.2, 0.22), 0.4)
	ring.position = Vector3(0, 0.7, 0)
	root.add_child(ring)
	var flame := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.06
	cone.height = 0.07
	cone.radial_segments = 8
	flame.mesh = cone
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.35, 0.6, 1.0, 0.8)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.emission_enabled = true
	fm.emission = Color(0.3, 0.55, 1.0)
	fm.emission_energy_multiplier = 3.0
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = fm
	flame.position = Vector3(0, 0.725, 0)
	flame.name = "Flame"
	root.add_child(flame)
	# Grill pan on top.
	cyl(root, 0.16, 0.025, Vector3(0, 0.78, 0), mat(Color(0.12, 0.12, 0.13), 0.35), 16)
	cyl(root, 0.012, 0.18, Vector3(0.24, 0.785, 0), mat(Color(0.1, 0.1, 0.1)), 6).rotation_degrees.z = 90.0
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.5, 0.65, 1.0)
	glow.light_energy = 0.4
	glow.omni_range = 1.2
	glow.position = Vector3(0, 0.75, 0)
	root.add_child(glow)
	root.set_script(preload("res://src/world/flicker.gd"))
	return root


## Galley stove: a steel cabinet with two rings and a red stew pot.
static func stove() -> Node3D:
	var root := Node3D.new()
	root.name = "Stove"
	box(root, Vector3(1.0, 0.86, 0.6), Vector3(0, 0.43, 0), mat(Color(0.78, 0.8, 0.82), 0.35))
	box(root, Vector3(1.02, 0.03, 0.62), Vector3(0, 0.875, 0), mat(Color(0.2, 0.21, 0.23), 0.3))
	box(root, Vector3(0.9, 0.5, 0.02), Vector3(0, 0.4, -0.305), mat(Color(0.6, 0.62, 0.65), 0.3))
	for x in [-0.25, 0.25]:
		cyl(root, 0.12, 0.012, Vector3(x, 0.895, 0), mat(Color(0.08, 0.08, 0.08), 0.5), 12)
	var pot := cyl(root, 0.17, 0.2, Vector3(-0.25, 0.995, 0), mat(Color(0.12, 0.12, 0.13), 0.3), 16)
	pot.name = "Pot"
	cyl(root, 0.155, 0.012, Vector3(-0.25, 1.103, 0), mat(Color(0.8, 0.22, 0.12), 0.2), 16)
	cyl(root, 0.18, 0.015, Vector3(0.25, 0.91, 0), mat(Color(0.15, 0.15, 0.16), 0.3), 16)
	return root


## Two-tier bunk with mattresses, pillows and a striped blanket.
static func bunk() -> Node3D:
	var root := Node3D.new()
	root.name = "Bunk"
	var frame := wood(Color(0.55, 0.38, 0.24), 0.2)
	for x in [-0.98, 0.98]:
		for z in [-0.42, 0.42]:
			box(root, Vector3(0.07, 1.75, 0.07), Vector3(x, 0.875, z), frame)
	for y in [0.35, 1.2]:
		box(root, Vector3(2.0, 0.08, 0.9), Vector3(0, y, 0), frame)
		box(root, Vector3(1.9, 0.14, 0.82), Vector3(0, y + 0.11, 0), mat(Color(0.93, 0.93, 0.9)))
		box(root, Vector3(0.4, 0.1, 0.55), Vector3(-0.72, y + 0.23, 0), mat(Color(1.0, 1.0, 1.0)))
		box(root, Vector3(1.2, 0.06, 0.84), Vector3(0.3, y + 0.2, 0), mat(Color(0.25, 0.45, 0.75)))
		box(root, Vector3(1.2, 0.065, 0.12), Vector3(0.3, y + 0.2, -0.2), mat(Color(0.95, 0.8, 0.25)))
	return root


## Mess table with two benches.
static func table() -> Node3D:
	var root := Node3D.new()
	root.name = "MessTable"
	var top := wood(Color(0.7, 0.52, 0.34), 0.14)
	box(root, Vector3(1.4, 0.05, 0.75), Vector3(0, 0.74, 0), top)
	box(root, Vector3(0.1, 0.72, 0.5), Vector3(0, 0.36, 0), mat(Color(0.35, 0.36, 0.38), 0.5))
	for z in [-0.65, 0.65]:
		box(root, Vector3(1.3, 0.05, 0.32), Vector3(0, 0.45, z), top)
		box(root, Vector3(0.08, 0.43, 0.2), Vector3(0, 0.215, z), mat(Color(0.35, 0.36, 0.38), 0.5))
	# A rice bowl and chopsticks.
	cyl(root, 0.07, 0.06, Vector3(-0.3, 0.795, -0.12), mat(Color(0.95, 0.95, 0.95), 0.3))
	cyl(root, 0.06, 0.02, Vector3(-0.3, 0.83, -0.12), mat(Color(1.0, 1.0, 0.98), 0.6))
	box(root, Vector3(0.22, 0.01, 0.01), Vector3(-0.1, 0.77, -0.14), mat(Color(0.75, 0.6, 0.35)))
	return root
