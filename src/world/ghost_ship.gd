extends StaticBody3D
## The crew ties up on the port side. While tied, the deck is a stationary world floor.
const Data := preload("res://src/data.gd")
const ENTRY := Vector3(-3.9, 3.04, 0)
const CABIN := Vector3(0, 3, 5)
const CHEST := Vector3(-2, 3, 8.7)
const CAPTAIN := Vector3(2, 3, 9.0)
const DECK := 3.0
var phase := 0.0
var tied := false
var dock_side := -1.0
var center := Vector2.ZERO
var orbit := 140.0
var ocean: Node
var rope: MeshInstance3D
var lid: Node3D
var open_chest := false
var timber: ShaderMaterial

const TIMBER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 plank;
void vertex() { plank = VERTEX; }
void fragment() {
	float grain = sin(plank.x * 26.0 + sin(plank.z * 1.8) * 0.8 + sin(plank.z * 0.61));
	float seam = smoothstep(0.94, 1.0, cos(plank.y * 25.0));
	ALBEDO = mix(vec3(0.17,0.096,0.061), vec3(0.30,0.19,0.11), grain*0.20+0.5) * (1.0-0.24*seam);
	ROUGHNESS = 0.94;
}
"""

const WOOD := Color("#755741")
const EDGE := Color("#423b36")
const BRASS := Color("#b99855")
const BONE := Color("#d6c9a0")
const TEAL := Color("#426660")


func _ready() -> void:
	process_priority = -16
	collision_layer = 1
	collision_mask = 0
	# Keep the whole berth clear of islands throughout the drift.
	for radius in [140.0, 100.0, 65.0, 35.0, 12.0]:
		orbit = radius
		var clear := true
		for rock in Data.solids():
			if absf(center.distance_to(rock.pos) - orbit) < rock.r + 31.0:
				clear = false
				break
		if clear: break
	update_pose()
	var shader := Shader.new()
	shader.code = TIMBER_SHADER
	timber = ShaderMaterial.new()
	timber.shader = shader
	_build_hull()
	_build_cabin()
	rope = _beam(Vector3(-4.7,3.45,0), Vector3(-9,2.4,0), 0.11, BRASS)
	rope.visible = false


func _process(dt: float) -> void:
	if not tied:
		phase = fmod(phase + dt * 0.03, TAU)
		update_pose()
	rope.visible = tied
	lid.rotation.x = lerp_angle(lid.rotation.x, 1.05 if open_chest else 0.0, minf(dt*6.0, 1.0))


func update_pose() -> void:
	var p := center + Vector2(cos(phase),sin(phase))*orbit
	position = Vector3(p.x, 0 if tied else ocean.get_height(p.x,p.y)*0.35, p.y)
	rotation.y = -phase


func berth_position(beam: float) -> Vector3:
	return to_global(Vector3(dock_side*(6.0+beam),0,0))


func entry_point() -> Vector3:
	return Vector3(absf(ENTRY.x)*dock_side, ENTRY.y, ENTRY.z)


func tie_line(boat: Node3D) -> void:
	var end := to_local(boat.to_global(boat.gangway_local + Vector3.UP*0.6))
	_span(rope, Vector3(dock_side*4.7,3.45,0), end)


## Displace a circle on the visiting boat outside the rounded hull footprint.
func hull_push(p: Vector2, radius: float) -> Vector2:
	if p.distance_squared_to(Vector2(position.x,position.z)) > 36.0*36.0: return Vector2.ZERO
	var local := to_local(Vector3(p.x,global_position.y,p.y))
	var d := Vector2(local.x, local.z-clampf(local.z,-11,11))
	var depth := 5.15 + radius - d.length()
	if depth <= 0: return Vector2.ZERO
	var n := Vector2.RIGHT if d.length_squared() < 0.0001 else d.normalized()
	var push := global_basis * Vector3(n.x,0,n.y)*depth
	return Vector2(push.x,push.z)


func site(p: Vector3) -> String:
	var local := to_local(p)
	for point in [[entry_point(),"return"],[CHEST,"chest"],[CAPTAIN,"captain"]]:
		if local.distance_to(point[0]) < 2.6:
			return point[1]
	return ""


func _mesh(mesh: Mesh, color: Color, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = timber if color == WOOD else m
	parent.add_child(node)
	node.position = pos
	return node


func _box(pos: Vector3, size: Vector3, color: Color, solid := false, parent: Node3D = self) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)
		col.position = pos
	return _mesh(box,color,pos,parent)


func _span(node: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	node.position = (a+b)*0.5
	node.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	node.scale.y = a.distance_to(b)


func _beam(a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var rod := CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = 1
	rod.radial_segments = 8
	var node := _mesh(rod,color,Vector3.ZERO,self)
	_span(node,a,b)
	return node


func _build_hull() -> void:
	# Tapered ribs form the bow and keel below the planked weather deck.
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for section in [[-16,0.15],[-11,4.65],[-6,5.0],[8,5.0],[13,4.1],[15,1.2]]:
		var z := float(section[0])
		var w := float(section[1])
		rings.append([Vector3(-w,3,z),Vector3(-w*0.78,0,z),Vector3(0,-1.7,z),Vector3(w*0.78,0,z),Vector3(w,3,z)])
	for i in range(1,rings.size()):
		for j in 4:
			for v in [rings[i-1][j],rings[i][j],rings[i][j+1],rings[i-1][j],rings[i][j+1],rings[i-1][j+1]]:
				hull.add_vertex(v)
		for v in [rings[i-1][0],rings[i-1][4],rings[i][0],rings[i][0],rings[i-1][4],rings[i][4]]:
			deck.set_normal(Vector3.UP)
			deck.add_vertex(v)
	hull.generate_normals()
	_mesh(hull.commit(),EDGE,Vector3.ZERO,self)
	# Render the outline once. The level walking surface is collision only.
	var surface := MeshInstance3D.new()
	surface.mesh = deck.commit()
	surface.material_override = preload("res://src/world/stations.gd").wood(WOOD, 0.50)
	add_child(surface)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(9.4, 0.24, 23)
	var floor_collision := CollisionShape3D.new()
	floor_collision.shape = floor_shape
	floor_collision.position = Vector3(0, DECK - floor_shape.size.y * 0.5, 0)
	add_child(floor_collision)
	for side in [-1,1]:
		for z in [-6.7,6.7]:
			_box(Vector3(side*4.65,3.5,z),Vector3(0.16,1.0,9.6),TEAL,true)
		_box(Vector3(side*4.65,3.2,0),Vector3(0.18,0.4,4),BRASS,true)
		_beam(Vector3(side*4.55,3,0), Vector3(side*4.55,3.68,0),0.16,EDGE)
	for z in [-11.4,11.4]:
		_box(Vector3(0,3.5,z),Vector3(9.3,1,0.2),TEAL,true)
	for z in [-7.5,2.8]:
		_beam(Vector3(0,3,z),Vector3(0,15.8,z),0.20,WOOD)
		_box(Vector3(0,12.8,z),Vector3(9.3,0.18,0.24),EDGE)
		for panel in 7:
			var height := 4.0 + 0.35*sin(panel*2.6)
			var sail := _box(Vector3((panel-3)*1.22,12.65-height*0.5,z+0.15*sin(panel*0.8)),Vector3(1.25,height,0.09),Color("#98b8a6"))
			sail.rotation.x = -0.07
		for side in [-1,1]:
			_beam(Vector3(0,15.3,z),Vector3(side*4.45,3.8,z+2.3),0.04,EDGE)


func _build_cabin() -> void:
	# Open doorway faces the gangway. The sailor and chest are on opposite sides.
	_box(Vector3(0,5.75,8),Vector3(8.7,0.24,6.7),TEAL,true)
	for side in [-1,1]:
		_box(Vector3(side*4.15,4.35,8),Vector3(0.22,2.7,6.5),WOOD,true)
		_box(Vector3(side*2.95,4.35,4.8),Vector3(2.55,2.7,0.22),TEAL,true)
	_box(Vector3(0,4.35,11.2),Vector3(8.4,2.7,0.22),WOOD,true)
	_box(CHEST+Vector3.UP*0.37,Vector3(1.65,0.74,0.95),WOOD,true)
	lid = Node3D.new()
	add_child(lid)
	lid.position = CHEST+Vector3(0,0.75,0.47)
	_box(Vector3(0,0.08,-0.47),Vector3(1.75,0.20,1.04),EDGE,false,lid)
	for x in [-0.58,0.58]:
		_box(Vector3(x,0.19,-0.47),Vector3(0.11,0.04,1.03),BRASS,false,lid)
	_box(CHEST+Vector3(0,0.58,-0.5),Vector3(0.21,0.27,0.10),BRASS)
	# The captain's remains, with a bound journal by the outstretched hand.
	var skull := SphereMesh.new()
	skull.radius = 0.21
	skull.height = 0.44
	_mesh(skull,BONE,CAPTAIN+Vector3(0,0.22,0.73),self)
	for x in [-0.08,0.08]:
		_box(CAPTAIN+Vector3(x,0.36,0.65),Vector3(0.085,0.05,0.10),EDGE)
	_beam(CAPTAIN+Vector3(0,0.12,-0.24),CAPTAIN+Vector3(0,0.13,0.52),0.065,BONE)
	for i in 6:
		var z := -0.06+i*0.086
		var width := 0.17 + 0.055*sin(i*PI/6)
		for side in [-1,1]:
			var outer := CAPTAIN+Vector3(side*width,0.13,z)
			_beam(CAPTAIN+Vector3(side*0.035,0.22,z+0.02),outer,0.026,BONE)
			_beam(outer,CAPTAIN+Vector3(side*width*0.72,0.075,z-0.04),0.025,BONE)
	_box(CAPTAIN+Vector3(0,0.16,0.53),Vector3(0.22,0.14,0.11),BONE)
	_box(CAPTAIN+Vector3(0,0.11,-0.23),Vector3(0.29,0.12,0.16),BONE)
	for side in [-1,1]:
		_beam(CAPTAIN+Vector3(side*0.19,0.14,0.42),CAPTAIN+Vector3(side*0.52,0.09,0.08),0.053,BONE)
		_beam(CAPTAIN+Vector3(side*0.52,0.09,0.08),CAPTAIN+Vector3(side*0.64,0.09,-0.27),0.045,BONE)
		_beam(CAPTAIN+Vector3(side*0.09,0.14,-0.22),CAPTAIN+Vector3(side*0.20,0.1,-0.73),0.068,BONE)
		_beam(CAPTAIN+Vector3(side*0.20,0.1,-0.73),CAPTAIN+Vector3(side*0.34,0.08,-1.17),0.052,BONE)
	_box(CAPTAIN+Vector3(-0.8,0.1,-0.32),Vector3(0.35,0.11,0.46),Color("#963d32"))
	_box(CAPTAIN+Vector3(-0.8,0.16,-0.32),Vector3(0.27,0.02,0.37),Color("#dfcc94"))
	for x in [-2.8,2.8]:
		_box(Vector3(x,5.06,5.02),Vector3(0.25,0.44,0.2),Color("#ffcc72"))
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffe1aa")
		lamp.light_energy = 2.5
		lamp.omni_range = 9
		add_child(lamp)
		lamp.position = Vector3(x,4.9,6)
