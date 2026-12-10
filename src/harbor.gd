extends Node3D
## Galmaegi-hang, the home port: quay, pier, breakwaters and the town front.
## Ground and sea walls are blocked out in code; building models drop in from
## assets/models when they exist. The open sea is toward -Z.

const Assets := preload("res://src/assets.gd")
const Style := preload("res://src/ui/style.gd")
const GroundShader := preload("res://src/world/ground.gdshader")

const GROUND_Y := 1.5

## Where the crew starts, and which way they look (0 = out to sea).
var spawn_point := Vector3(12.0, GROUND_Y + 0.05, 24.0)
var spawn_yaw := deg_to_rad(18.0)
## Where someone stepping off the moored boat lands on the pier.
var pier_exit := Vector3(5.3, GROUND_Y + 0.05, 0.5)
## Where to stand to trade.
var market_point := Vector3(-21.0, GROUND_Y, 28.6)
var shop_point := Vector3(-4.0, GROUND_Y, 30.0)

var ocean: Node3D

var _body: StaticBody3D
var _floaters: Array[Node3D] = []

## [asset, longest side in metres, turn in degrees so the front faces the sea, position, solid]
const BUILDINGS: Array = [
	# Waterfront row. Every generated building fronts +X, so 90 turns it to the sea.
	["harbor_house_a", 8.5, 90.0, Vector3(-40.0, GROUND_Y, 37.0), true],
	["harbor_fish_market", 13.0, 90.0, Vector3(-21.0, GROUND_Y, 36.0), true],
	["harbor_tackle_shop", 6.5, 90.0, Vector3(-4.0, GROUND_Y, 34.5), true],
	["harbor_house_b", 8.5, 90.0, Vector3(7.5, GROUND_Y, 36.0), true],
	["harbor_warehouse", 9.5, 90.0, Vector3(22.0, GROUND_Y, 36.5), true],
	["harbor_house_a", 8.5, 90.0, Vector3(37.0, GROUND_Y, 37.0), true],
	["harbor_house_b", 8.5, 90.0, Vector3(50.0, GROUND_Y, 36.0), true],
	# Second row, up the street.
	["harbor_house_b", 9.0, 90.0, Vector3(-50.0, GROUND_Y, 58.0), true],
	["harbor_house_a", 9.0, 90.0, Vector3(-30.0, GROUND_Y, 60.0), true],
	["harbor_house_b", 9.5, 90.0, Vector3(-11.0, GROUND_Y, 59.0), true],
	["harbor_house_a", 9.0, 90.0, Vector3(14.0, GROUND_Y, 60.0), true],
	["harbor_house_b", 9.0, 90.0, Vector3(31.0, GROUND_Y, 58.0), true],
	["harbor_house_a", 9.5, 90.0, Vector3(58.0, GROUND_Y, 60.0), true],
	["harbor_lighthouse", 13.0, 90.0, Vector3(-66.0, 2.2, -54.0), false],
	["harbor_crates", 1.8, 0.0, Vector3(10.5, GROUND_Y, 13.0), true],
	["harbor_crates", 1.6, 90.0, Vector3(-9.0, GROUND_Y, 14.0), true],
	["harbor_crates", 1.7, 200.0, Vector3(-17.0, GROUND_Y, 28.5), true],
	["cooler_box", 0.75, 30.0, Vector3(8.6, GROUND_Y, 12.4), false],
	["bucket", 0.4, 0.0, Vector3(-8.0, GROUND_Y, 12.6), false],
	["seagull", 0.42, 140.0, Vector3(-30.0, GROUND_Y, 11.6), false],
	["seagull", 0.42, 20.0, Vector3(24.0, GROUND_Y, 12.0), false],
]


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "HarborGround"
	add_child(_body)

	var concrete := Color(0.64, 0.62, 0.58)
	var asphalt := Color(0.55, 0.58, 0.56)
	var wood := Color(0.62, 0.44, 0.28)
	var rock := Color(0.52, 0.54, 0.58)
	var sand := Color(0.93, 0.85, 0.62)

	# Quay, the town ground behind it, and the wooden pier the boat lies against.
	_slab(Vector3(0.0, GROUND_Y - 4.0, 30.0), Vector3(150.0, 8.0, 40.0), concrete,
		true, _surface(0, concrete.darkened(0.06), concrete.darkened(0.45), 0.85))
	_slab(Vector3(0.0, GROUND_Y - 4.0, 180.0), Vector3(400.0, 8.0, 260.0), asphalt,
		true, _surface(2, asphalt, asphalt, 1.0))
	_slab(Vector3(5.4, GROUND_Y - 0.25, -1.0), Vector3(4.0, 0.5, 22.0), wood,
		true, _surface(1, wood, wood, 0.32))
	# Granite kerb along the quay edge, the yellow safety line, and the pavement
	# strip in front of the shops.
	_slab(Vector3(0.0, GROUND_Y + 0.06, 10.25), Vector3(150.0, 0.12, 0.5), rock.lightened(0.25),
		false, _surface(3, rock.lightened(0.3), rock.darkened(0.2), 0.9))
	_slab(Vector3(0.0, GROUND_Y + 0.01, 10.9), Vector3(150.0, 0.02, 0.22), Color(0.95, 0.80, 0.20), false)
	_slab(Vector3(0.0, GROUND_Y + 0.01, 31.5), Vector3(150.0, 0.02, 4.0), concrete,
		false, _surface(0, Color(0.78, 0.66, 0.58), Color(0.6, 0.5, 0.44), 0.5))
	# Rubber fenders hung off the quay wall.
	for i in 15:
		var x := -70.0 + i * 10.0 + 5.0
		if absf(x - 5.4) < 3.0:
			continue
		_fender(Vector3(x, 0.55, 9.88))
	# Pilings: weathered wood, dark and weedy where the water laps them.
	var piling := _surface(2, wood.darkened(0.3), wood, 1.0)
	for z in [-10.0, -4.0, 2.0, 8.0]:
		for x in [3.7, 7.1]:
			_post(Vector3(x, -1.5, z), 0.22, 6.2, wood.darkened(0.25), piling)

	# Breakwaters with the harbour mouth between them.
	var stone := _surface(3, rock, rock.darkened(0.35), 1.2)
	_slab(Vector3(-66.0, -1.9, -22.0), Vector3(9.0, 8.2, 70.0), rock, true, stone)
	_slab(Vector3(66.0, -1.9, -8.0), Vector3(9.0, 8.2, 40.0), rock, true, stone)
	# Shallow sandy bottom so the basin reads turquoise.
	_slab(Vector3(0.0, -6.0, -40.0), Vector3(240.0, 3.0, 110.0), sand, false)

	for i in 15:
		_post(Vector3(-70.0 + i * 10.0, GROUND_Y, 11.2), 0.24, 0.55, Color(0.2, 0.2, 0.22))
	for i in 7:
		_lamp(Vector3(-60.0 + i * 20.0, GROUND_Y, 16.0))

	for b in BUILDINGS:
		_place(b[0], b[1], b[2], b[3], b[4])

	# Green hills behind the town.
	var hill_mesh := SphereMesh.new()
	hill_mesh.radius = 1.0
	hill_mesh.height = 2.0
	hill_mesh.radial_segments = 9
	hill_mesh.rings = 5
	var hills := [
		[Vector3(-90.0, GROUND_Y, 170.0), Vector3(130.0, 38.0, 80.0), Color(0.36, 0.66, 0.38)],
		[Vector3(40.0, GROUND_Y, 200.0), Vector3(170.0, 58.0, 95.0), Color(0.30, 0.60, 0.36)],
		[Vector3(150.0, GROUND_Y, 150.0), Vector3(110.0, 30.0, 70.0), Color(0.40, 0.70, 0.40)],
	]
	for h in hills:
		var mi := MeshInstance3D.new()
		mi.mesh = hill_mesh
		mi.material_override = _mat(h[2])
		mi.position = h[0]
		mi.scale = h[1]
		add_child(mi)

	var pink := Assets.load_fitted("ajeossi_pink", 1.6, 90.0)
	if pink:
		pink.position = Vector3(9.4, GROUND_Y, 15.5)
		pink.rotation_degrees.y = 200.0
		add_child(pink)
		var ap := pink.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("idle"):
			ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("idle")

	# Painted on the market's own blank signboard (front face at z ~31.6).
	_sign("수산시장", Vector3(market_point.x, 7.22, 31.5), Color("#1b5f92"), 92)
	# The tackle shop gets a little rooftop board of its own.
	_sign_board(Vector3(shop_point.x, 6.35, 32.4), Vector2(3.6, 1.1))
	_sign("낚시점", Vector3(shop_point.x, 6.35, 32.3), Color("#a83a28"), 80)

	var rowboat := Assets.load_fitted("harbor_rowboat", 4.2, 20.0)
	if rowboat:
		rowboat.position = Vector3(-16.0, 0.0, 6.0)
		add_child(rowboat)
		_floaters.append(rowboat)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


## A procedural surface material (see ground.gdshader): 0 paving, 1 planks, 2 asphalt, 3 stone.
func _surface(pattern: int, color: Color, lines: Color, tile: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GroundShader
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("line_color", lines)
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("water_y", 0.0)
	return m


func _slab(center: Vector3, size: Vector3, color: Color, solid := true, material: Material = null) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material if material else _mat(color)
	mi.position = center
	add_child(mi)
	if solid:
		_collider(center, size)


func _collider(center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	_body.add_child(cs)


func _post(base: Vector3, radius: float, height: float, color: Color, material: Material = null) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 8
	cyl.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = material if material else _mat(color)
	mi.position = base + Vector3(0.0, height * 0.5, 0.0)
	add_child(mi)


## Shop lettering painted flat on a signboard, facing the quay (-Z).
func _sign(text: String, pos: Vector3, color: Color, size := 96) -> void:
	var l := Label3D.new()
	l.font = Style.display()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.outline_modulate = Color(1.0, 0.98, 0.92)
	l.pixel_size = 0.012
	l.modulate = color
	l.double_sided = false
	l.shaded = true
	l.position = pos
	l.rotation_degrees.y = 180.0
	add_child(l)


func _box(center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = center
	add_child(mi)


## A cream board with a navy rim on two posts, for a rooftop sign.
func _sign_board(center: Vector3, size: Vector2) -> void:
	var rim := _mat(Color("#13213a"))
	var face := _mat(Color("#fff6df"))
	_box(center + Vector3(0, 0, 0.02), Vector3(size.x + 0.16, size.y + 0.16, 0.1), rim)
	_box(center, Vector3(size.x, size.y, 0.12), face)
	for side in [-1.0, 1.0]:
		_box(center + Vector3(side * size.x * 0.35, -size.y * 0.5 - 0.6, 0.05), Vector3(0.12, 1.2, 0.12), rim)


## A black tyre fender lying flat against the quay wall (wall faces -Z).
func _fender(pos: Vector3) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.42
	torus.rings = 12
	torus.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	var m := _mat(Color(0.09, 0.09, 0.10))
	m.roughness = 0.7
	mi.material_override = m
	mi.rotation_degrees.x = 90.0
	mi.position = pos
	add_child(mi)


func _lamp(base: Vector3) -> void:
	_post(base, 0.07, 4.6, Color(0.25, 0.27, 0.30))
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	sphere.radial_segments = 8
	sphere.rings = 4
	bulb.mesh = sphere
	var m := _mat(Color(1.0, 0.95, 0.75))
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.6)
	m.emission_energy_multiplier = 0.6
	bulb.material_override = m
	bulb.position = base + Vector3(0.0, 4.75, 0.0)
	add_child(bulb)


func _place(asset: String, longest: float, turn: float, pos: Vector3, solid: bool) -> void:
	var node := Assets.load_fitted(asset, longest, turn)
	if node == null:
		return
	node.position = pos
	add_child(node)
	if solid:
		var size: Vector3 = node.get_meta("size", Vector3.ONE * longest)
		# Slightly inset so awnings and eaves do not block the pavement.
		var box := Vector3(size.x * 0.85, size.y, size.z * 0.85)
		_collider(pos + Vector3(0.0, size.y * 0.5, 0.0), box)


func _process(_dt: float) -> void:
	if ocean == null:
		return
	for f in _floaters:
		f.position.y = ocean.get_height(f.position.x, f.position.z) - 0.18
