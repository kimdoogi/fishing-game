extends Node3D
## The crew's boat: no boat at all, a rowboat, a small motorboat or the coastal
## fishing boat. Which one is set with set_hull(); HULLS holds each one's shape,
## Data.BOATS its price and stats.
##
## The boat is kinematic: it rides the ocean by sampling wave height under the
## hull and easing toward it with springs. People on board do not collide with
## this moving node. They walk inside a motionless copy of the deck colliders
## (the "ghost", parked far below the world), and their view is placed at
## boat_transform * ghost_local_position. That keeps walking rock-solid however
## hard the boat pitches, and it is trivial to sync over the network later.

const Assets := preload("res://src/assets.gd")
const LampShader := preload("res://src/boat/boat_lamps.gdshader")
const Stations := preload("res://src/world/stations.gd")
const DeckhouseScript := preload("res://src/boat/deckhouse.gd")
const Data := preload("res://src/data.gd")

signal bumped(strength: float)
signal blocked(reason: String)
signal ran_dry(what: String)        # "fuel" or "stamina"

const GHOST_ORIGIN := Vector3(0.0, -2000.0, 0.0)
const GHOST_LAYER := 2

enum EngineState { OFF, STARTING, ON }
const GEAR_NAMES: Array = ["후진", "정지", "미속", "반속", "전속"]   # gear -1..3
const GEAR_SPEED: Array = [-0.3, 0.0, 0.3, 0.62, 1.0]
const FUEL_RATE: Array = [0.55, 0.05, 0.3, 0.55, 1.0]             # minutes of fuel per minute
const START_TIME := 1.1

## Hull shapes. Boat space: forward is -Z, y = 0 at the waterline.
## colliders: [centre, size, pitch°]; props: [asset, metres, turn°, position].
const HULLS: Dictionary = {
	"rowboat": {
		"model": "harbor_rowboat", "turn": 90.0, "length": 4.2, "half_beam": 1.1, "draft": 0.4, "deck": 0.25,
		"rowing": true, "eye_drop": 0.55, "wave_k": 1.4, "moor_x": 1.7,
		"colliders": [
			[Vector3(0.0, 0.1, 0.0), Vector3(1.9, 0.3, 3.6), 0.0],
			[Vector3(-1.0, 0.6, 0.0), Vector3(0.15, 0.7, 3.8), 0.0],
			[Vector3(1.0, 0.6, 0.0), Vector3(0.15, 0.7, 3.8), 0.0],
			[Vector3(0.0, 0.6, -1.9), Vector3(2.0, 0.7, 0.15), 0.0],
			[Vector3(0.0, 0.6, 1.9), Vector3(2.0, 0.7, 0.15), 0.0],
		],
		"helm": Vector3(0.0, 0.25, 0.35), "spawn": Vector3(0.3, 0.3, -0.6), "gangway": Vector3(0.6, 0.3, 0.0),
		"tank": Vector3(-0.45, 0.25, 1.25), "tank_size": Vector3(0.55, 0.32, 0.45), "smoke": Vector3.ZERO,
		"props": [],
	},
	"motorboat": {
		# Measured from the model: 7 m x 2.7 m, deck 1.06 m above the keel, wheelhouse
		# aft (boat z +1.1..+2.4), outboard on the stern, open deck forward.
		"model": "boat_motorboat", "turn": 180.0, "length": 7.0, "half_beam": 1.35, "draft": 0.5, "deck": 0.55,
		"rowing": false, "eye_drop": 0.0, "wave_k": 1.2, "moor_x": 1.25,
		"colliders": [
			[Vector3(0.0, 0.35, 0.2), Vector3(2.5, 0.4, 6.4), 0.0],
			[Vector3(-1.25, 0.95, 0.0), Vector3(0.15, 0.8, 6.6), 0.0],
			[Vector3(1.25, 0.95, 0.0), Vector3(0.15, 0.8, 6.6), 0.0],
			[Vector3(0.0, 0.95, -3.3), Vector3(2.5, 0.8, 0.15), 0.0],
			[Vector3(0.0, 0.95, 3.2), Vector3(2.5, 0.8, 0.15), 0.0],
			[Vector3(0.0, 1.4, 1.75), Vector3(1.4, 1.7, 1.3), 0.0],
		],
		"helm": Vector3(0.0, 0.55, 0.75), "spawn": Vector3(0.5, 0.6, -1.2), "gangway": Vector3(0.9, 0.6, -0.5),
		"tank": Vector3(-0.55, 0.55, -1.6), "tank_size": Vector3(0.9, 0.5, 0.7), "smoke": Vector3(0.0, 0.9, 3.35),
		"props": [],
		# [kind, floor position, turn in degrees (front toward the cook)]
		"stations": [["board", Vector3(0.78, 0.55, -2.45), 90.0]],
	},
	"trawler": {
		"lamps": true, "model": "boat", "turn": 180.0, "length": 14.0, "half_beam": 2.6, "draft": 0.75, "deck": 1.0,
		"rowing": false, "eye_drop": 0.0, "wave_k": 1.0, "moor_x": 0.0,
		"colliders": [
			[Vector3(0.0, 0.75, 0.3), Vector3(4.9, 0.5, 13.2), 0.0],
			[Vector3(0.0, 1.12, -4.4), Vector3(4.9, 0.5, 4.8), 9.0],
			[Vector3(-2.4, 1.7, 0.0), Vector3(0.2, 1.9, 13.6), 0.0],
			[Vector3(2.4, 1.7, 0.0), Vector3(0.2, 1.9, 13.6), 0.0],
			[Vector3(0.0, 1.9, -6.6), Vector3(4.9, 2.2, 0.2), 0.0],
			[Vector3(0.0, 1.7, 6.8), Vector3(4.9, 1.9, 0.2), 0.0],
			[Vector3(0.0, 2.4, 4.2), Vector3(3.3, 2.8, 4.2), 0.0],
		],
		"helm": Vector3(0.0, 1.0, 1.5), "spawn": Vector3(1.5, 1.05, 0.4), "gangway": Vector3(1.7, 1.05, 0.5),
		"tank": Vector3(-1.6, 1.0, 1.0), "tank_size": Vector3(1.3, 0.75, 0.9), "smoke": Vector3(0.8, 4.3, 5.0),
		"props": [
			["ajeossi_yellow", 1.6, 270.0, Vector3(-1.5, 1.0, -1.0)],
			["water_cannon", 1.2, 180.0, Vector3(0.0, 1.75, -5.9)],
			["bucket", 0.4, 0.0, Vector3(-1.9, 1.0, -0.4)],
			["seagull", 0.42, 200.0, Vector3(-2.3, 2.62, -3.0)],
		],
		"stations": [["board", Vector3(1.78, 1.0, -2.7), 90.0], ["burner", Vector3(1.85, 1.0, -1.4), 90.0]],
	},
	"deepsea": {
		# Measured from the model (24 m): deck sags from ~1.8 m at bow and stern to 1.5 m
		# amidships, bulwark 0.9 m high, 7.2 m between the bulwarks. The walk-in
		# deckhouse is built in code (deckhouse.gd) on the flat middle of the deck.
		"model": "boat_deepsea", "turn": 180.0, "length": 24.0, "half_beam": 3.85, "draft": 2.6, "deck": 1.5,
		"rowing": false, "eye_drop": 0.0, "wave_k": 0.6, "moor_x": -1.4, "moor_z": -2.5, "deckhouse": true, "helm_reach": 0.9,
		# [centre, size, tilt about X (deg, + raises the bow end), turn about Y (deg)]
		"colliders": [
			# Deck boxes sit 0.2 m above the hull: the painted deck (deckhouse.gd) covers the rivets.
			[Vector3(0.0, 1.45, 2.4), Vector3(7.2, 0.5, 9.6), 0.0],
			[Vector3(0.0, 1.525, -4.5), Vector3(7.0, 0.5, 4.3), 2.0],
			[Vector3(0.0, 1.71, -8.35), Vector3(6.0, 0.5, 4.0), 2.3],
			[Vector3(0.0, 1.615, 9.4), Vector3(7.0, 0.5, 4.4), -3.5],
			[Vector3(0.1, 1.64, 9.88), Vector3(5.0, 0.5, 3.24), 0.0],
			[Vector3(-3.72, 2.2, 3.05), Vector3(0.28, 1.8, 17.1), 0.0],
			[Vector3(3.72, 2.2, 3.05), Vector3(0.28, 1.8, 17.1), 0.0],
			[Vector3(2.55, 2.4, -7.95), Vector3(0.28, 1.8, 5.3), 0.0, 21.2],
			[Vector3(-2.55, 2.4, -7.95), Vector3(0.28, 1.8, 5.3), 0.0, -21.2],
			[Vector3(0.0, 2.5, -10.5), Vector3(3.6, 1.8, 0.28), 0.0],
			[Vector3(0.0, 2.3, 11.75), Vector3(7.6, 1.8, 0.28), 0.0],
		],
		"helm": Vector3(0.0, 1.5, 1.55), "spawn": Vector3(0.6, 1.75, -3.2), "gangway": Vector3(2.9, 1.75, -1.2),
		"tank": Vector3(-2.3, 1.7, -3.6), "tank_size": Vector3(1.6, 0.9, 1.1), "smoke": Vector3(1.4, 5.95, 6.1),
		"props": [
			["ajeossi_yellow", 1.6, 300.0, Vector3(-1.2, 1.87, -6.2)],
			["bucket", 0.4, 0.0, Vector3(-3.0, 1.81, -5.0)],
			["seagull", 0.42, 160.0, Vector3(-1.6, 4.11, 2.0)],
		],
		"stations": [["board", Vector3(3.05, 1.81, -5.0), 90.0], ["burner", Vector3(3.1, 1.76, -3.6), 90.0]],
	},
}

var ocean: Node3D
var game: Node
var gate: Callable                      # zone -> "" or the reason the boat is turned back

var hull_id := ""                       # "" = no boat yet
## A guest's copy: the host simulates, we follow net_target() and only add the swell.
var puppet := false
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_speed := 0.0
var _net_age := 0.0
var hull: Dictionary = {}
var length := 14.0
var half_beam := 2.6
var deck_y := 1.0
var max_speed := 9.0
var rowing := false

var engine := EngineState.OFF
var gear := 0          # -1 astern, 0 neutral, 1..3 ahead; stays where the helm leaves it
var rudder := 0.0      # -1..1, +1 turns to starboard
var row := 0.0         # rowboat: -1..1 from the oars
var speed := 0.0
var speed_mult := 1.0  # engine upgrades
var yaw := 0.0

var helm_local := Vector3.ZERO
var spawn_local := Vector3.ZERO
var gangway_local := Vector3.ZERO
var tank_local := Vector3.ZERO
## Galley gear on this hull: [{"kind", "local" (where the cook stands)}].
var stations: Array = []
## How close to the wheel you must be to take it (smaller where a wall is close by).
var helm_reach := 1.6

## Tied up at the pier: the hull holds its berth but still rides the swell.
var ghost_ship: Node3D
var moored := true
var mooring_pos := Vector3.ZERO
var mooring_yaw := 0.0

var ghost: StaticBody3D
var visual: Node3D
var lamp_glow := 0.6
var _lamp_mats: Array[ShaderMaterial] = []
var _lamp_light: OmniLight3D

var _solids: Array = []
var _bump_cool := 0.0
var _block_cool := 0.0
var _start_t := 0.0
var _t := 0.0
var _smoke: CPUParticles3D

var _heave := 0.0
var _heave_v := 0.0
var _pitch := 0.0
var _pitch_v := 0.0
var _roll := 0.0
var _roll_v := 0.0


func _ready() -> void:
	ghost = StaticBody3D.new()
	ghost.name = "BoatGhost"
	ghost.top_level = true
	ghost.collision_layer = GHOST_LAYER
	ghost.collision_mask = 0
	add_child(ghost)
	ghost.global_position = GHOST_ORIGIN
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_build_smoke()
	_solids = Data.solids()
	_solids.append({"pos": Data.ISLAND, "r": Data.ISLAND_LAND_R * 0.9})


func has_boat() -> bool:
	return hull_id != ""


## Swap to another boat (or none). The new one waits at the berth.
## Make the trawler's squid-lamp bulbs glow (boat_lamps.gdshader).
func _light_lamps(model: Node3D) -> void:
	var hull: Dictionary = HULLS[hull_id]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var src := mesh.surface_get_material(0) as BaseMaterial3D
		if src == null or src.albedo_texture == null:
			continue
		var box := mesh.get_aabb()
		var m := ShaderMaterial.new()
		m.shader = LampShader
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
		m.set_shader_parameter("lamp_y", box.position.y + box.size.y * 0.55)
		m.set_shader_parameter("glow", lamp_glow)
		(mi as MeshInstance3D).material_override = m
		_lamp_mats.append(m)
	# A warm light under the lamp string so the deck is lit in dark zones.
	_add_deck_light(Vector3(0.0, hull["deck"] + 3.2, 0.0), 13.0)


## A warm work light over the deck that comes on as the sky darkens (set_lamp_glow).
func _add_deck_light(pos: Vector3, reach: float) -> void:
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = Color(1.0, 0.86, 0.62)
	_lamp_light.omni_range = reach
	_lamp_light.omni_attenuation = 1.2
	_lamp_light.shadow_enabled = false
	_lamp_light.position = pos
	visual.add_child(_lamp_light)
	set_lamp_glow(lamp_glow)


## Build a piece of galley gear on deck, give it a collider in the ghost deck and
## remember where the cook stands (half a metre in front of it).
func _add_station(kind: String, pos: Vector3, turn: float) -> void:
	var node := Stations.build(kind)
	node.position = pos
	node.rotation_degrees.y = turn
	visual.add_child(node)
	var basis := Basis(Vector3.UP, deg_to_rad(turn))
	var size: Vector3 = {"board": Vector3(0.8, 0.9, 0.5), "burner": Vector3(0.6, 0.8, 0.45),
		"galley": Vector3(1.0, 0.9, 0.6), "bunk": Vector3(2.0, 1.75, 0.9)}.get(kind, Vector3(0.6, 0.8, 0.6))
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos + Vector3(0.0, size.y * 0.5, 0.0)
	cs.basis = basis
	ghost.add_child(cs)
	stations.append({"kind": kind, "local": pos + basis * Vector3(0.0, 0.0, -(size.z * 0.5 + 0.35))})


## Brighter lamps where the sky is dark (set by Main from the zone look).
func set_lamp_glow(v: float) -> void:
	lamp_glow = v
	for m in _lamp_mats:
		m.set_shader_parameter("glow", v)
	if is_instance_valid(_lamp_light):
		_lamp_light.light_energy = maxf(0.0, v - 0.4) * 1.1
		_lamp_light.visible = _lamp_light.light_energy > 0.05


func set_hull(id: String) -> void:
	if ghost_ship:
		ghost_ship.tied = false
	hull_id = id
	for c in ghost.get_children():
		c.queue_free()
	_lamp_mats.clear()
	for c in visual.get_children():
		c.queue_free()
	engine = EngineState.OFF
	gear = 0
	speed = 0.0
	row = 0.0
	visible = id != ""
	if id == "":
		hull = {}
		ocean.set_boat(Vector3(0, -100, 0), Vector2(0, -1), 0.0, 1.0, 1.0)
		return
	hull = HULLS[id]
	var stats: Dictionary = Data.BOATS[id]
	length = hull["length"]
	half_beam = hull["half_beam"]
	deck_y = hull["deck"]
	max_speed = stats["speed"]
	rowing = hull["rowing"]
	helm_local = hull["helm"]
	spawn_local = hull["spawn"]
	gangway_local = hull["gangway"]
	tank_local = hull["tank"]
	helm_reach = hull.get("helm_reach", 1.6)
	for c in hull["colliders"]:
		var shape := BoxShape3D.new()
		shape.size = c[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = c[0]
		cs.rotation_degrees = Vector3(c[2], c[3] if c.size() > 3 else 0.0, 0.0)
		ghost.add_child(cs)
	var model := Assets.load_fitted(hull["model"], length, hull["turn"])
	if model:
		model.position.y = -hull["draft"]
		visual.add_child(model)
		if hull.get("lamps", false):
			_light_lamps(model)
	else:
		_build_placeholder()
	stations.clear()
	for st in hull.get("stations", []):
		_add_station(st[0], st[1], st[2])
	if hull.get("deckhouse", false):
		var house := DeckhouseScript.new()
		var built: Dictionary = house.build(visual, ghost, hull["deck"])
		helm_local = built["helm"]
		# Work lights on the mast over the fore deck.
		_add_deck_light(Vector3(0.0, hull["deck"] + 5.0, -2.5), 18.0)
		for st in built["stations"]:
			_add_station(st[0], st[1], st[2])
	for p in hull["props"]:
		if p[1] <= 0.0:
			continue
		var node := Assets.load_fitted(p[0], p[1], p[2])
		if node:
			node.position = p[3]
			visual.add_child(node)
			var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap and ap.has_animation("idle"):
				ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
				ap.play("idle")
	_smoke.position = hull["smoke"]
	mooring_pos = Vector3(hull["moor_x"], 0.0, hull.get("moor_z", 0.0))
	mooring_yaw = 0.0
	yaw = 0.0
	global_position = mooring_pos
	moored = true


func _box(parent: Node3D, center: Vector3, size: Vector3, color: Color, pitch_deg := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation_degrees.x = pitch_deg
	parent.add_child(mi)


## Blockout shown only while the boat's model is missing.
func _build_placeholder() -> void:
	var white := Color(0.95, 0.95, 0.93)
	_box(visual, Vector3(0.0, deck_y * 0.5 - 0.3, 0.0), Vector3(half_beam * 2.0, deck_y + 0.6, length * 0.95), white)
	_box(visual, Vector3(0.0, -0.35, 0.0), Vector3(half_beam * 1.9, 0.3, length * 0.9), Color(0.8, 0.22, 0.2))
	for c in hull["colliders"]:
		_box(visual, c[0], c[1], white if c[1].y > 1.5 else Color(0.2, 0.4, 0.8), c[2])


## Debug: draw the deck colliders over the model.
func show_colliders() -> void:
	for c in hull.get("colliders", []):
		_box(self, c[0], c[1], Color(1.0, 0.2, 0.8, 0.35), c[2])


func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.amount = 18
	_smoke.lifetime = 2.4
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.direction = Vector3(0.0, 1.0, 0.0)
	_smoke.spread = 12.0
	_smoke.initial_velocity_min = 1.2
	_smoke.initial_velocity_max = 1.8
	_smoke.gravity = Vector3(0.0, 0.4, 0.0)
	_smoke.scale_amount_min = 0.35
	_smoke.scale_amount_max = 0.7
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.6))
	_smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.55, 0.55, 0.58, 0.75))
	fade.set_color(1, Color(0.85, 0.85, 0.88, 0.0))
	_smoke.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 6
	puff.rings = 3
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = m
	_smoke.mesh = puff
	add_child(_smoke)


## Host's boat state arrived (guests only).
func net_target(pos: Vector3, p_yaw: float, p_speed: float, snap: bool) -> void:
	_net_pos = pos
	_net_yaw = p_yaw
	_net_speed = p_speed
	_net_age = 0.0
	if snap:
		yaw = p_yaw
		global_position = Vector3(pos.x, global_position.y, pos.z)


func toggle_engine() -> bool:
	if rowing:
		return false
	if engine == EngineState.OFF:
		if game and game.fuel <= 0.0:
			ran_dry.emit("fuel")
			return false
		engine = EngineState.STARTING
		_start_t = START_TIME
	else:
		engine = EngineState.OFF
		gear = 0
	return true


func shift(step: int) -> void:
	if not rowing:
		gear = clampi(gear + step, -1, 3)


func running() -> bool:
	return engine == EngineState.ON


func gear_name() -> String:
	return GEAR_NAMES[gear + 1]


func knots() -> float:
	return speed * 1.944


## Compass heading in degrees, 0 = north (open sea, -Z), clockwise.
func heading() -> float:
	return fposmod(rad_to_deg(-yaw), 360.0)


## Close enough to the berth, and slow enough, to tie up.
func can_dock() -> bool:
	var d := global_position - mooring_pos
	d.y = 0.0
	return moored or (d.length() < 18.0 and absf(speed) < 2.0)


func moor() -> void:
	if ghost_ship:
		ghost_ship.tied = false
	moored = true
	engine = EngineState.OFF
	gear = 0
	rudder = 0.0
	row = 0.0


## Straight back to the berth (towed home).
func return_to_berth() -> void:
	moor()
	speed = 0.0
	yaw = mooring_yaw
	global_position = mooring_pos


## Keeps bow, middle and stern out of every solid circle and land rectangle.
## Hitting something kills the way and knocks the boat back a little.
func _collide(pos: Vector3, fwd: Vector3) -> Vector3:
	var R := minf(half_beam, 2.6)
	var hit := 0.0
	for off in [length * 0.42, 0.0, -length * 0.38]:
		var q := Vector2(pos.x + fwd.x * off, pos.z + fwd.z * off)
		if ghost_ship:
			var correction: Vector2 = ghost_ship.hull_push(q, half_beam)
			if correction.length_squared() > 0.0:
				pos.x += correction.x
				pos.z += correction.y
				q += correction
				hit = maxf(hit, absf(speed))
		for s in _solids:
			var c: Vector2 = s["pos"]
			var rr: float = s["r"] + R
			var d := q - c
			if absf(d.x) > rr or absf(d.y) > rr:
				continue
			var dc := d.length()
			if dc < rr:
				var push := (d / maxf(dc, 0.01)) * (rr - dc)
				pos.x += push.x
				pos.z += push.y
				q += push
				hit = maxf(hit, absf(speed))
		for r in Data.LAND_RECTS:
			if q.x > r[0] - R and q.x < r[2] + R and q.y > r[1] - R and q.y < r[3] + R:
				var dl: float = q.x - (r[0] - R)
				var dr: float = (r[2] + R) - q.x
				var dn: float = q.y - (r[1] - R)
				var ds: float = (r[3] + R) - q.y
				var m := minf(minf(dl, dr), minf(dn, ds))
				if m == dl:
					pos.x -= dl
				elif m == dr:
					pos.x += dr
				elif m == dn:
					pos.z -= dn
				else:
					pos.z += ds
				hit = maxf(hit, absf(speed))
	# A real knock bounces the boat back once; after that she just slides along.
	if hit > 1.0 and _bump_cool <= 0.0:
		speed *= -0.3
		bumped.emit(hit)
		_bump_cool = 1.0
	elif hit > 0.0:
		speed = move_toward(speed, 0.0, 0.8 * get_process_delta_time())
	return pos


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _process(dt: float) -> void:
	if ocean == null or not has_boat():
		return
	_t += dt
	if engine == EngineState.STARTING:
		_start_t -= dt
		if _start_t <= 0.0:
			engine = EngineState.ON
	_smoke.emitting = engine != EngineState.OFF

	var top := max_speed * (speed_mult if not rowing else 1.0)
	var steer := 0.0
	var fwd: Vector3
	var right: Vector3
	var pos: Vector3
	if ghost_ship and ghost_ship.tied:
		speed = 0.0
		yaw = ghost_ship.rotation.y + (PI if ghost_ship.dock_side > 0 else 0.0)
		pos = ghost_ship.berth_position(half_beam)
		fwd = forward()
		right = Vector3(cos(yaw), 0, -sin(yaw))
	elif puppet:
		# A guest's copy of the host's boat: follow its position, keep our own swell.
		_net_age += dt
		var k := 1.0 - exp(-dt * 10.0)
		var ahead := _net_pos + Vector3(-sin(_net_yaw), 0.0, -cos(_net_yaw)) * _net_speed * minf(_net_age, 0.3)
		yaw = lerp_angle(yaw, _net_yaw, k)
		speed = _net_speed
		fwd = forward()
		right = Vector3(cos(yaw), 0.0, -sin(yaw))
		pos = global_position.lerp(Vector3(ahead.x, global_position.y, ahead.z), k)
		steer = rudder * 0.38 * (10.0 / maxf(length, 4.0)) ** 0.5 * clampf(absf(speed) / 3.0, 0.0, 1.0)
	else:
		# Fuel burns by gear; oars burn the rower's strength.
		if game:
			if running():
				game.fuel = maxf(0.0, game.fuel - FUEL_RATE[gear + 1] * dt / 60.0)
				if game.fuel <= 0.0:
					engine = EngineState.OFF
					gear = 0
					ran_dry.emit("fuel")
			if rowing:
				if absf(row) > 0.05 and game.stamina > 0.0:
					game.stamina = maxf(0.0, game.stamina - dt / 60.0)
					if game.stamina <= 0.0:
						ran_dry.emit("stamina")
				elif absf(row) <= 0.05:
					game.stamina = minf(game.stamina_max(), game.stamina + 0.5 * game.recover_mul() * dt / 60.0)

		if moored and ((running() and gear != 0) or (rowing and absf(row) > 0.05)):
			moored = false
		if moored:
			speed = move_toward(speed, 0.0, 4.0 * dt)
			yaw = lerp_angle(yaw, mooring_yaw, 1.0 - exp(-dt * 1.2))
		var target_speed := 0.0
		if rowing:
			var can_row: bool = game == null or game.stamina > 0.0
			target_speed = row * top * (1.0 if row >= 0.0 else 0.5) if can_row else 0.0
		elif running():
			target_speed = GEAR_SPEED[gear + 1] * top
		var accel := 2.2 if not rowing else 1.2
		if absf(target_speed) < absf(speed):
			accel = 1.6 if running() else (0.8 if rowing else 0.45)
		speed = move_toward(speed, target_speed, accel * dt)

		# Steering needs water over the rudder: forward way, or prop wash with a gear in.
		# Oars can spin a rowboat on the spot.
		var flow := clampf(absf(speed) / 3.0, 0.0, 1.0)
		if running() and gear != 0:
			flow = maxf(flow, 0.45)
		if rowing:
			flow = maxf(flow, 0.8)
		var dir := signf(speed) if absf(speed) > 0.3 else (signf(gear) if gear != 0 else 1.0)
		var turn_rate := 0.38 * (10.0 / maxf(length, 4.0)) ** 0.5
		steer = rudder * turn_rate * flow * dir
		yaw -= steer * dt
		fwd = forward()
		right = Vector3(cos(yaw), 0.0, -sin(yaw))
		pos = global_position + fwd * speed * dt
		if moored:
			var ease := 1.0 - exp(-dt * 1.2)
			pos.x = lerpf(pos.x, mooring_pos.x, ease)
			pos.z = lerpf(pos.z, mooring_pos.z, ease)
		else:
			# Waters this boat can't handle push it back out.
			_block_cool = maxf(0.0, _block_cool - dt)
			if gate.is_valid():
				var bow := pos + fwd * length * 0.5
				var reason: String = gate.call(bow)
				if reason != "":
					pos = global_position - fwd * 0.4
					speed = -absf(speed) * 0.3
					if _block_cool <= 0.0:
						blocked.emit(reason)
						_block_cool = 3.0
			pos = _collide(pos, fwd)
		_bump_cool = maxf(0.0, _bump_cool - dt)

	# Wave heights under bow, stern and both sides.
	var hl := length * 0.4
	var hb := half_beam * 0.8
	var h_bow: float = ocean.get_height(pos.x + fwd.x * hl, pos.z + fwd.z * hl)
	var h_stern: float = ocean.get_height(pos.x - fwd.x * hl, pos.z - fwd.z * hl)
	var h_port: float = ocean.get_height(pos.x - right.x * hb, pos.z - right.z * hb)
	var h_star: float = ocean.get_height(pos.x + right.x * hb, pos.z + right.z * hb)

	var wk: float = hull.get("wave_k", 1.0)
	var speed_t := clampf(speed / top, -1.0, 1.0)
	var target_heave := (h_bow + h_stern + h_port + h_star) * 0.25
	var target_pitch := atan2(h_bow - h_stern, hl * 2.0) * 0.8 * wk + speed_t * 0.035
	var target_roll := atan2(h_star - h_port, hb * 2.0) * 0.7 * wk - steer * 0.22
	if rowing and absf(row) > 0.05:
		target_pitch += sin(_t * 5.0) * 0.015   # each oar stroke

	# Underdamped springs give the hull weight and a little wallow.
	_heave_v += ((target_heave - _heave) * 22.0 - _heave_v * 5.5) * dt
	_heave += _heave_v * dt
	_pitch_v += ((target_pitch - _pitch) * 16.0 - _pitch_v * 4.5) * dt
	_pitch += _pitch_v * dt
	_roll_v += ((target_roll - _roll) * 12.0 - _roll_v * 3.2) * dt
	_roll += _roll_v * dt

	# The diesel shakes the whole boat a little; harder while it catches.
	var shake := 0.0
	if engine == EngineState.STARTING:
		shake = 0.02 * sin(_t * 47.0) + 0.012 * sin(_t * 23.0)
	elif engine == EngineState.ON:
		shake = (0.004 + 0.004 * absf(GEAR_SPEED[gear + 1])) * sin(_t * 61.0)

	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll + shake * 0.3)
	global_transform = Transform3D(b, Vector3(pos.x, _heave + shake, pos.z))
	if ghost_ship and ghost_ship.tied:
		ghost_ship.tie_line(self)
	ocean.set_boat(global_position, Vector2(fwd.x, fwd.z), speed, length * 0.5, half_beam)
