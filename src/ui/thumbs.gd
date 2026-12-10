extends Node
## Renders every species once, side-on, into its own little world, so the catch
## card, the market and the encyclopedia can all show the same fish pictures.

const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")
const Stations := preload("res://src/world/stations.gd")

var _views: Dictionary = {}


func _ready() -> void:
	for f in Data.FISH:
		_views[f["id"]] = _make(f["id"])


func texture(id: String) -> Texture2D:
	return _views[id].get_texture() if _views.has(id) else null


func refresh() -> void:
	for vp in _views.values():
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## A three-quarter picture of a boat for the shipyard cards, built from its hull
## definition (model, walk-in cabin, galley gear) and drawn bigger the bigger the
## boat is. Made on first use.
func boat_texture(hull_id: String) -> Texture2D:
	var key := "boat:" + hull_id
	if not _views.has(key):
		_views[key] = _make_boat(hull_id)
	return _views[key].get_texture()


func _make_boat(hull_id: String) -> SubViewport:
	var BoatScript = load("res://src/boat/boat.gd")
	var hull: Dictionary = BoatScript.HULLS[hull_id]
	var vp := _stage(Vector2i(360, 220))
	var holder := Node3D.new()
	vp.add_child(holder)
	var model := Assets.load_fitted(hull["model"], hull["length"], hull["turn"])
	if model:
		model.position.y = -hull["draft"]
		holder.add_child(model)
	for st in hull.get("stations", []):
		var gear := Stations.build(st[0])
		gear.position = st[1]
		gear.rotation_degrees.y = st[2]
		holder.add_child(gear)
	if hull.get("deckhouse", false):
		var house = load("res://src/boat/deckhouse.gd").new()
		var body := StaticBody3D.new()     # colliders are not needed here, but keep them owned
		holder.add_child(body)
		house.build(holder, body, hull["deck"])
	# Rowboat small, deep-sea boat filling the frame.
	var fit := lerpf(0.55, 1.0, clampf((hull["length"] - 4.0) / 20.0, 0.0, 1.0))
	holder.scale = Vector3.ONE * fit / hull["length"]
	holder.rotation_degrees.y = 145.0
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0.0, 0.46, 1.3)
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.02, 0.0))
	return vp


func _make(id: String) -> SubViewport:
	var vp := _stage(Vector2i(320, 160))
	# Fish lie along Z, head at +Z: turn them side-on, head to the right.
	var model := Assets.load_fitted(Data.model_id(Data.fish_by_id(id)), 1.0, 90.0)
	if model:
		var size: Vector3 = model.get_meta("size", Vector3.ONE)
		model.position.y -= size.y * 0.5
		vp.add_child(model)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0.0, 0.12, 1.65)
	vp.add_child(cam)
	cam.look_at(Vector3.ZERO)
	return vp


## An empty little world with its own light, rendered once.
func _stage(px: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
	light.light_energy = 1.2
	vp.add_child(light)
	return vp
