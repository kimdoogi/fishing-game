## The deep-sea boat's walk-in deckhouse, built from boxes in code (the Tripo hull
## has an empty deck on purpose). Every wall piece is both a mesh on the boat and a
## collider in the ghost deck, so the crew can walk through the doors and look out
## of the windows.
##
## Boat-local frame: bow toward -Z, floor at `floor_y`. From the bow back:
##   wheelhouse  z 0.4–2.9   wide front windows, helm console
##   galley      z 2.9–5.3   stove, mess table, doors to both side decks
##   bunk room   z 5.3–7.0   two-tier bunk, locker
extends RefCounted

const Stations := preload("res://src/world/stations.gd")
const GroundShader := preload("res://src/world/ground.gdshader")

const X0 := -2.45
const X1 := 2.45
const Z0 := 0.4
const Z1 := 7.0
const WALL := 0.14
const HEIGHT := 2.45
const SILL := 0.95       # window sill above the floor
const HEAD := 2.0        # window / door head above the floor
const Z_WHEEL := 2.9     # wheelhouse | galley
const Z_BUNK := 5.3      # galley | bunk room
const DOOR_HEAD := 2.25
const SIDE_DOOR_Z := 3.68
const DOOR_WIDTH := 1.4
const FRONT_DOOR_X := 1.6
const FLOOR := 0.2       # cabin floor above the hull (level with the painted open deck)

var visual: Node3D
var ghost: StaticBody3D
var y0 := 0.0
var _white: StandardMaterial3D
var _trim: StandardMaterial3D
var _inner: StandardMaterial3D
var _glass: StandardMaterial3D
var lights: Array[OmniLight3D] = []


## Builds everything. Returns {"helm": Vector3, "stations": [[kind, pos, turn]], "smoke": Vector3}.
func build(p_visual: Node3D, p_ghost: StaticBody3D, floor_y: float) -> Dictionary:
	visual = p_visual
	ghost = p_ghost
	y0 = floor_y
	_white = Stations.mat(Color(0.95, 0.95, 0.93), 0.6)
	_trim = Stations.mat(Color(0.16, 0.42, 0.78), 0.5)
	_inner = Stations.mat(Color(0.93, 0.87, 0.74), 0.8)
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.7, 0.88, 1.0, 0.18)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.05
	_glass.metallic_specular = 1.0

	_floor_and_roof()
	_outer_walls()
	_partitions()
	var helm := _wheelhouse()
	var stations := _galley_and_bunks()
	_roof_gear()
	_room_lights()
	return {"helm": helm, "stations": stations, "smoke": Vector3(1.4, y0 + HEIGHT + 2.3, 6.1)}


# --- pieces --------------------------------------------------------------------

## A solid box: mesh + collider. Coordinates are min/max corners above the floor.
func _block(x0: float, x1: float, h0: float, h1: float, z0: float, z1: float, m: Material, solid := true) -> void:
	var size := Vector3(x1 - x0, h1 - h0, z1 - z0)
	var centre := Vector3((x0 + x1) * 0.5, y0 + (h0 + h1) * 0.5, (z0 + z1) * 0.5)
	Stations.box(visual, size, centre, m)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = centre
		ghost.add_child(cs)


## A collider only (for furniture whose mesh is built elsewhere).
func _solid(x0: float, x1: float, h0: float, h1: float, z0: float, z1: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(x1 - x0, h1 - h0, z1 - z0)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3((x0 + x1) * 0.5, y0 + (h0 + h1) * 0.5, (z0 + z1) * 0.5)
	ghost.add_child(cs)


## A wall along X at depth z, with openings [[x0, x1, h0, h1]] cut out.
func _wall_x(z: float, a: float, b: float, holes: Array, m: Material) -> void:
	var z0 := z - WALL * 0.5
	var z1 := z + WALL * 0.5
	var x := a
	holes.sort_custom(func(p, q): return p[0] < q[0])
	for h in holes:
		if h[0] > x:
			_block(x, h[0], 0.0, HEIGHT, z0, z1, m)
		if h[2] > 0.0:
			_block(h[0], h[1], 0.0, h[2], z0, z1, m)
		_block(h[0], h[1], h[3], HEIGHT, z0, z1, m)
		if h.size() > 4 and h[4]:
			_block(h[0], h[1], h[2], h[3], z - 0.01, z + 0.01, _glass)
		x = h[1]
	if x < b:
		_block(x, b, 0.0, HEIGHT, z0, z1, m)


## A wall along Z at side x, with openings [[z0, z1, h0, h1, glass?]].
func _wall_z(x: float, a: float, b: float, holes: Array, m: Material) -> void:
	var x0 := x - WALL * 0.5
	var x1 := x + WALL * 0.5
	var z := a
	holes.sort_custom(func(p, q): return p[0] < q[0])
	for h in holes:
		if h[0] > z:
			_block(x0, x1, 0.0, HEIGHT, z, h[0], m)
		if h[2] > 0.0:
			_block(x0, x1, 0.0, h[2], h[0], h[1], m)
		_block(x0, x1, h[3], HEIGHT, h[0], h[1], m)
		if h.size() > 4 and h[4]:
			_block(x - 0.01, x + 0.01, h[2], h[3], h[0], h[1], _glass)
		z = h[1]
	if z < b:
		_block(x0, x1, 0.0, HEIGHT, z, b, m)


## The open deck fore and aft, laid over the hull's riveted plates: painted
## steel plates in fishing-boat green, 20 cm above the hull so the rivet heads
## stay under it. Outline and height follow the deck colliders (raised to match).
const DECK_PAD := 0.2
const DECK_SIDE := [[-10.36, 1.38], [-7.95, 2.33], [-5.3, 3.38], [11.55, 3.42]]
const DECK_RISE := [[-10.36, 1.84], [-8.35, 1.76], [-6.35, 1.68], [-4.5, 1.575], [-2.35, 1.5],
	[6.7, 1.5], [9.4, 1.665], [11.55, 1.8]]


static func _lerp_table(table: Array, z: float) -> float:
	if z <= table[0][0]:
		return table[0][1]
	for i in range(1, table.size()):
		if z <= table[i][0]:
			var a: Array = table[i - 1]
			var b: Array = table[i]
			return lerpf(a[1], b[1], (z - a[0]) / (b[0] - a[0]))
	return table[-1][1]


func _open_deck() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = GroundShader
	paint.set_shader_parameter("pattern", 3)
	paint.set_shader_parameter("base_color", Color(0.42, 0.55, 0.47))
	paint.set_shader_parameter("line_color", Color(0.27, 0.36, 0.31))
	paint.set_shader_parameter("tile", 1.1)
	paint.set_shader_parameter("water_y", -100.0)
	paint.set_shader_parameter("object_space", true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zs: Array[float] = []
	var z := -10.36
	while z < 11.55:
		zs.append(z)
		z += 0.5
	zs.append(11.55)
	var lift := DECK_PAD - (y0 - 1.5)
	for i in zs.size() - 1:
		var za := zs[i]
		var zb := zs[i + 1]
		var wa := _lerp_table(DECK_SIDE, za)
		var wb := _lerp_table(DECK_SIDE, zb)
		var ya := _lerp_table(DECK_RISE, za) + lift
		var yb := _lerp_table(DECK_RISE, zb) + lift
		var quad := [Vector3(-wa, ya, za), Vector3(wa, ya, za), Vector3(wb, yb, zb), Vector3(-wb, yb, zb)]
		# Both windings: whichever faces up gets drawn.
		for idx in [0, 2, 1, 0, 3, 2, 0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(quad[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = paint
	visual.add_child(mi)


func _floor_and_roof() -> void:
	var planks := Stations.wood(Color(0.66, 0.48, 0.32), 0.22)
	_open_deck()
	# Raised a little so the hull's deck rivets stay under it; the crew walks on it.
	_block(X0 + WALL * 0.5, X1 - WALL * 0.5, -0.12, FLOOR, Z0, Z1, planks)
	_threshold(Vector3(FRONT_DOOR_X, 0, Z0), Vector3.BACK)
	for side in [-1.0, 1.0]:
		_threshold(Vector3(side * (X1 - WALL * 0.5), 0, SIDE_DOOR_Z), Vector3.LEFT * side)
	# Roof slab with an overhang, and a blue band under the eaves.
	_block(X0 - 0.15, X1 + 0.15, HEIGHT, HEIGHT + 0.16, Z0 - 0.3, Z1 + 0.15, Stations.mat(Color(0.82, 0.84, 0.86), 0.7))
	Stations.box(visual, Vector3(X1 - X0 + 0.32, 0.06, Z1 - Z0 + 0.47),
		Vector3(0.0, y0 + HEIGHT + 0.19, (Z0 + Z1) * 0.5 - 0.075), Stations.mat(Color(0.8, 0.2, 0.15), 0.6))


## The top of the sloping sill meets the raised cabin floor exactly at its edge.
func _threshold(edge: Vector3, inward: Vector3) -> void:
	var run := 0.55
	var rise := Vector3.UP * FLOOR + inward * run
	var up := (Vector3.UP - inward * (FLOOR / run)).normalized()
	var along := rise.normalized()
	var axes := Basis(up.cross(along), up, along)
	var size := Vector3(DOOR_WIDTH, 0.08, rise.length())
	var pos := edge + Vector3.UP * (y0 + FLOOR) - rise * 0.5 - up * (size.y * 0.5)
	var sill := Stations.box(visual, size, pos, Stations.mat(Color(0.36, 0.40, 0.41)))
	sill.basis = axes
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.transform = sill.transform
	ghost.add_child(collider)


func _outer_walls() -> void:
	# Bridge entry on the foredeck beside the two forward windows.
	_wall_x(Z0, X0, X1, [[-2.3, -0.9, SILL, HEAD, true], [-0.7, 0.7, SILL, HEAD, true], [FRONT_DOOR_X - DOOR_WIDTH * 0.5, FRONT_DOOR_X + DOOR_WIDTH * 0.5, 0.0, DOOR_HEAD]], _white)
	# Sides: wheelhouse windows, a door into the galley on each side, portholes aft.
	for x in [X0, X1]:
		_wall_z(x, Z0, Z1, [[0.8, 2.6, SILL, HEAD, true], [SIDE_DOOR_Z - DOOR_WIDTH * 0.5, SIDE_DOOR_Z + DOOR_WIDTH * 0.5, 0.0, DOOR_HEAD]], _white)
	_wall_x(Z1, X0, X1, [], _white)
	# Blue band round the outside at window-head height.
	for s in [-1.0, 1.0]:
		Stations.box(visual, Vector3(0.03, 0.16, Z1 - Z0), Vector3(s * (X1 + WALL * 0.5 + 0.015), y0 + DOOR_HEAD + 0.09, (Z0 + Z1) * 0.5), _trim)
	Stations.box(visual, Vector3(X1 - X0, 0.16, 0.03), Vector3(0.0, y0 + DOOR_HEAD + 0.09, Z0 - WALL * 0.5 - 0.015), _trim)
	Stations.box(visual, Vector3(X1 - X0, 0.16, 0.03), Vector3(0.0, y0 + DOOR_HEAD + 0.09, Z1 + WALL * 0.5 + 0.015), _trim)
	# Portholes on the bunk room, both sides and the back.
	for p in [[X0 - 0.08, 6.15, 90.0], [X1 + 0.08, 6.15, 90.0], [-1.2, Z1 + 0.08, 0.0], [1.2, Z1 + 0.08, 0.0]]:
		var disc := Stations.cyl(visual, 0.22, 0.04, Vector3(p[0], y0 + 1.45, p[1]), Stations.mat(Color(0.25, 0.45, 0.65), 0.1), 16)
		disc.rotation_degrees = Vector3(90.0, p[2], 0.0)
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.21
		torus.outer_radius = 0.27
		torus.rings = 16
		torus.ring_segments = 6
		rim.mesh = torus
		rim.material_override = Stations.mat(Color(0.75, 0.6, 0.3), 0.3)
		rim.position = Vector3(p[0], y0 + 1.45, p[1])
		rim.rotation_degrees = Vector3(90.0, p[2], 0.0)
		visual.add_child(rim)


func _partitions() -> void:
	# Wheelhouse | galley: open doorway in the middle.
	_wall_x(Z_WHEEL, X0 + WALL, X1 - WALL, [[-0.75, 0.75, 0.0, DOOR_HEAD]], _inner)
	# Galley | bunk room: doorway on the starboard side.
	_wall_x(Z_BUNK, X0 + WALL, X1 - WALL, [[1.15, 2.15, 0.0, HEAD]], _inner)


## Console, wheel, glowing screens. Returns where the skipper stands.
func _wheelhouse() -> Vector3:
	_block(-0.9, 0.9, 0.0, 1.0, Z0 + 0.1, Z0 + 0.55, Stations.mat(Color(0.25, 0.3, 0.36), 0.5))
	_block(-0.9, 0.9, 1.0, 1.06, Z0 + 0.05, Z0 + 0.6, Stations.mat(Color(0.15, 0.17, 0.2), 0.4), false)
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.1, 0.35, 0.3)
	screen.emission_enabled = true
	screen.emission = Color(0.2, 0.9, 0.7)
	screen.emission_energy_multiplier = 0.8
	for x in [-0.55, 0.55]:
		var s := Stations.box(visual, Vector3(0.42, 0.24, 0.03), Vector3(x, y0 + 1.17, Z0 + 0.32), screen)
		s.rotation_degrees.x = -35.0
	var wheel := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.19
	torus.outer_radius = 0.23
	torus.rings = 20
	torus.ring_segments = 6
	wheel.mesh = torus
	wheel.material_override = Stations.mat(Color(0.55, 0.35, 0.18), 0.5)
	wheel.position = Vector3(0.0, y0 + 1.05, Z0 + 0.62)
	wheel.rotation_degrees.x = 55.0
	visual.add_child(wheel)
	for a in range(0, 360, 60):
		var spoke := Stations.box(visual, Vector3(0.4, 0.022, 0.022), wheel.position, wheel.material_override)
		spoke.rotation_degrees = Vector3(55.0, 0.0, float(a))
	# A brass compass on the console and a chart pinned to the side wall.
	Stations.cyl(visual, 0.07, 0.06, Vector3(0.0, y0 + 1.09, Z0 + 0.22), Stations.mat(Color(0.85, 0.65, 0.25), 0.3))
	Stations.box(visual, Vector3(0.02, 0.5, 0.7), Vector3(X0 + WALL * 0.5 + 0.02, y0 + 1.5, 2.55 - 0.05), Stations.mat(Color(0.93, 0.85, 0.62)))
	return Vector3(0.0, y0 + FLOOR, Z0 + 1.45)


func _galley_and_bunks() -> Array:
	var out: Array = []
	# Stove against the starboard wall, cook faces the room (-X).
	var stove_pos := Vector3(X1 - WALL * 0.5 - 0.32, y0, 4.5)
	out.append(["galley", stove_pos, 90.0])
	# Shelf with bowls above the stove.
	_block(X1 - 0.4, X1 - WALL * 0.5, 1.55, 1.6, 3.9, 5.1, Stations.mat(Color(0.6, 0.42, 0.26)), false)
	for i in 4:
		Stations.cyl(visual, 0.07, 0.07, Vector3(X1 - 0.24, y0 + 1.645, 4.0 + i * 0.3), Stations.mat(Color(0.95, 0.95, 0.95), 0.3))
	# Mess table along the port side, benches either side.
	var table := Stations.table()
	table.position = Vector3(-1.45, y0, 4.55)
	table.rotation_degrees.y = 90.0
	table.scale = Vector3(0.82, 1.0, 1.0)
	visual.add_child(table)
	_solid(-2.25, -0.65, 0.0, 0.78, 3.98, 5.12)
	# Bunk against the back wall, locker in the corner.
	out.append(["bunk", Vector3(-1.0, y0, Z1 - WALL * 0.5 - 0.47), 0.0])
	_block(1.5, X1 - WALL * 0.5, 0.0, 1.8, 6.3, Z1 - WALL * 0.5, Stations.mat(Color(0.35, 0.5, 0.62), 0.5))
	# Rug.
	Stations.box(visual, Vector3(1.6, 0.01, 0.9), Vector3(0.2, y0 + 0.045, 6.05), Stations.mat(Color(0.75, 0.3, 0.22)))
	return out


func _roof_gear() -> void:
	var top := y0 + HEIGHT + 0.16
	var steel := Stations.mat(Color(0.28, 0.32, 0.38), 0.4)
	# Mast with a crossbar, a radar and two work lamps.
	Stations.cyl(visual, 0.08, 3.4, Vector3(0.0, top + 1.7, 1.4), steel, 8)
	Stations.box(visual, Vector3(2.2, 0.08, 0.08), Vector3(0.0, top + 2.6, 1.4), steel)
	var radar := Stations.box(visual, Vector3(1.4, 0.12, 0.18), Vector3(0.0, top + 3.5, 1.4), Stations.mat(Color(0.95, 0.95, 0.95), 0.5))
	radar.name = "Radar"
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.96, 0.85)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.9, 0.65)
	lamp.emission_energy_multiplier = 1.5
	for x in [-1.0, 1.0]:
		Stations.cyl(visual, 0.14, 0.2, Vector3(x, top + 2.45, 1.4), lamp, 10)
	# Funnel with a red band.
	Stations.cyl(visual, 0.38, 1.6, Vector3(1.4, top + 0.8, 6.1), Stations.mat(Color(0.95, 0.95, 0.93), 0.5), 12)
	Stations.cyl(visual, 0.39, 0.3, Vector3(1.4, top + 1.35, 6.1), Stations.mat(Color(0.8, 0.2, 0.15), 0.5), 12)
	Stations.cyl(visual, 0.4, 0.12, Vector3(1.4, top + 1.62, 6.1), Stations.mat(Color(0.12, 0.12, 0.13), 0.5), 12)
	# Roof rail.
	for s in [-1.0, 1.0]:
		Stations.box(visual, Vector3(0.05, 0.05, Z1 - Z0), Vector3(s * X1, top + 0.55, (Z0 + Z1) * 0.5), steel)
		for z in [Z0 + 0.2, (Z0 + Z1) * 0.5, Z1 - 0.2]:
			Stations.box(visual, Vector3(0.04, 0.55, 0.04), Vector3(s * X1, top + 0.27, z), steel)


func _room_lights() -> void:
	for z in [1.8, 4.1, 6.15]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.88, 0.7)
		l.light_energy = 0.9
		l.omni_range = 4.2
		l.position = Vector3(0.0, y0 + HEIGHT - 0.3, z)
		visual.add_child(l)
		lights.append(l)
		Stations.cyl(visual, 0.16, 0.06, Vector3(0.0, y0 + HEIGHT - 0.04, z), Stations.mat(Color(1.0, 0.97, 0.88)), 12)
