extends Node3D
## Galmaegi-hang, the home port: quay, pier, breakwaters and the town front.
## Ground and sea walls are blocked out in code; building models drop in from
## assets/models when they exist. The open sea is toward -Z.

const Assets := preload("res://src/assets.gd")
const Style := preload("res://src/ui/style.gd")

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

	var concrete := Color(0.80, 0.79, 0.74)
	var asphalt := Color(0.55, 0.58, 0.56)
	var wood := Color(0.62, 0.44, 0.28)
	var rock := Color(0.52, 0.54, 0.58)
	var sand := Color(0.93, 0.85, 0.62)

	# Quay, the town ground behind it, and the wooden pier the boat lies against.
	_slab(Vector3(0.0, GROUND_Y - 4.0, 30.0), Vector3(150.0, 8.0, 40.0), concrete)
	_slab(Vector3(0.0, GROUND_Y - 4.0, 180.0), Vector3(400.0, 8.0, 260.0), asphalt)
	_slab(Vector3(5.4, GROUND_Y - 0.25, -1.0), Vector3(4.0, 0.5, 22.0), wood)
	_slab(Vector3(0.0, GROUND_Y + 0.01, 10.6), Vector3(150.0, 0.02, 0.5), Color(0.95, 0.80, 0.20), false)
	for z in [-10.0, -4.0, 2.0, 8.0]:
		for x in [3.7, 7.1]:
			_post(Vector3(x, -1.5, z), 0.22, 6.2, wood.darkened(0.25))

	# Breakwaters with the harbour mouth between them.
	_slab(Vector3(-66.0, -1.9, -22.0), Vector3(9.0, 8.2, 70.0), rock)
	_slab(Vector3(66.0, -1.9, -8.0), Vector3(9.0, 8.2, 40.0), rock)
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

	_sign("수산시장", market_point + Vector3(0.0, 6.2, 3.0), Color(0.35, 0.85, 1.0))
	_sign("낚시점", shop_point + Vector3(0.0, 5.0, 2.0), Color(1.0, 0.85, 0.35))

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


func _slab(center: Vector3, size: Vector3, color: Color, solid := true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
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


func _post(base: Vector3, radius: float, height: float, color: Color) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 8
	cyl.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = _mat(color)
	mi.position = base + Vector3(0.0, height * 0.5, 0.0)
	add_child(mi)


## Floating shop sign, readable from across the quay.
func _sign(text: String, pos: Vector3, color: Color) -> void:
	var l := Label3D.new()
	l.font = Style.font(900)
	l.outline_modulate = Color("#1b2a3d")
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.012
	l.modulate = color
	l.position = pos
	add_child(l)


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
