extends Node
## Renders every species once, side-on, into its own little world, so the catch
## card, the market and the encyclopedia can all show the same fish pictures.

const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")

var _views: Dictionary = {}


func _ready() -> void:
	for f in Data.FISH:
		_views[f["id"]] = _make(f["id"])


func texture(id: String) -> Texture2D:
	return _views[id].get_texture() if _views.has(id) else null


func refresh() -> void:
	for vp in _views.values():
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _make(id: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 160)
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
