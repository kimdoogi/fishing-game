extends Node3D
## A live-well: a glass tank of water where every fish in the hold swims about.
## One sits on each boat's deck and one on the pier (the dock cooler). Walk up
## and press E to lean over and look in.

const Assets := preload("res://src/assets.gd")
const Data := preload("res://src/data.gd")

var size := Vector3(1.2, 0.7, 0.9)
var style := "glass"           # "glass" on boats, "cooler" on the pier

var _water: MeshInstance3D
var _school: Node3D
var _fish: Array = []          # {node, target, speed, phase}
var _shown_key := ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build()


func configure(new_size: Vector3, new_style: String) -> void:
	size = new_size
	style = new_style
	for c in get_children():
		c.queue_free()
	_fish.clear()
	_shown_key = ""
	_build()


func _mat(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = 0.25 if alpha < 1.0 else 0.8
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(center: Vector3, s: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = s
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	add_child(mi)
	return mi


func _build() -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var t := 0.04
	if style == "cooler":
		# A big open blue-and-white cooler.
		var blue := _mat(Color(0.16, 0.42, 0.82))
		_box(Vector3(0, 0.03, 0), Vector3(w, 0.06, d), blue)
		_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(t * 1.5, h, d), blue)
		_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(t * 1.5, h, d), blue)
		_box(Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, t * 1.5), blue)
		_box(Vector3(0, h * 0.5, d * 0.5), Vector3(w, h, t * 1.5), blue)
		var white := _mat(Color(0.95, 0.96, 0.98))
		_box(Vector3(0, h, -d * 0.5), Vector3(w + 0.06, 0.05, 0.08), white)
		_box(Vector3(0, h, d * 0.5), Vector3(w + 0.06, 0.05, 0.08), white)
		_box(Vector3(-w * 0.5, h, 0), Vector3(0.08, 0.05, d + 0.06), white)
		_box(Vector3(w * 0.5, h, 0), Vector3(0.08, 0.05, d + 0.06), white)
		var lid := _box(Vector3(0, h + 0.18, -d * 0.5 - 0.05), Vector3(w + 0.04, 0.4, 0.05), _mat(Color(0.95, 0.96, 0.98)))
		lid.rotation.x = 0.25
	else:
		# Wooden frame with glass sides.
		var wood := _mat(Color(0.55, 0.38, 0.24))
		var glass := _mat(Color(0.8, 0.95, 1.0), 0.18)
		_box(Vector3(0, 0.04, 0), Vector3(w + 0.08, 0.08, d + 0.08), wood)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(Vector3(sx * w * 0.5, h * 0.5, sz * d * 0.5), Vector3(0.06, h, 0.06), wood)
		_box(Vector3(0, h, -d * 0.5), Vector3(w + 0.06, 0.05, 0.06), wood)
		_box(Vector3(0, h, d * 0.5), Vector3(w + 0.06, 0.05, 0.06), wood)
		_box(Vector3(-w * 0.5, h, 0), Vector3(0.06, 0.05, d + 0.06), wood)
		_box(Vector3(w * 0.5, h, 0), Vector3(0.06, 0.05, d + 0.06), wood)
		_box(Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.01), glass)
		_box(Vector3(0, h * 0.5, d * 0.5), Vector3(w, h, 0.01), glass)
		_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.01, h, d), glass)
		_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(0.01, h, d), glass)
	# Pale sand on the bottom so the fish stand out, then clear water over them.
	_box(Vector3(0, 0.085, 0), Vector3(w - 0.06, 0.02, d - 0.06), _mat(Color(0.93, 0.88, 0.74)))
	_water = _box(Vector3(0, (h - 0.06) * 0.5 + 0.06, 0), Vector3(w - 0.05, h - 0.14, d - 0.05),
		_mat(Color(0.3, 0.8, 0.9), 0.12))
	var surface := _box(Vector3(0, h - 0.08, 0), Vector3(w - 0.05, 0.01, d - 0.05), _mat(Color(0.75, 0.97, 1.0), 0.16))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_school = Node3D.new()
	add_child(_school)


## Show exactly the fish in `items` (game.hold).
func show_items(items: Array) -> void:
	var key := ""
	for it in items:
		key += "%s%d%s|" % [it["id"], int(it["cm"]), it.get("variant", "")]
	if key == _shown_key:
		return
	_shown_key = key
	for c in _school.get_children():
		c.queue_free()
	_fish.clear()
	var longest := minf(size.x, size.z) * 0.75
	for it in items:
		var f := Data.fish_by_id(it["id"])
		if f.is_empty():
			continue
		# Real size, squeezed to fit: a 2 m tuna still has to fit in the tank.
		var length := clampf(it["cm"] / 100.0, 0.1, longest)
		if it["cm"] / 100.0 > longest:
			length = lerpf(longest * 0.7, longest, clampf((it["cm"] / 100.0 - longest) / 2.0, 0.0, 1.0))
		var model := Assets.load_fitted(Data.model_id(f), length)
		if model == null:
			continue
		Assets.tint_variant(model, it.get("variant", "normal"))
		var holder := Node3D.new()
		model.position.y -= model.get_meta("size", Vector3.ONE).y * 0.5
		holder.add_child(model)
		_school.add_child(holder)
		holder.position = _random_point()
		_fish.append({"node": holder, "target": _random_point(), "speed": _rng.randf_range(0.08, 0.2),
			"phase": _rng.randf() * TAU, "len": length})


func _random_point() -> Vector3:
	var m := 0.12
	return Vector3(
		_rng.randf_range(-size.x * 0.5 + m, size.x * 0.5 - m),
		_rng.randf_range(0.18, size.y - 0.18),
		_rng.randf_range(-size.z * 0.5 + m, size.z * 0.5 - m))


func _process(dt: float) -> void:
	for f in _fish:
		var n: Node3D = f["node"]
		var to: Vector3 = f["target"] - n.position
		if to.length() < 0.05:
			f["target"] = _random_point()
			f["speed"] = _rng.randf_range(0.06, 0.22)
			continue
		var dir := to.normalized()
		n.position += dir * f["speed"] * dt
		f["phase"] += dt * (6.0 + f["speed"] * 30.0)
		# Fish models face +Z: turn toward travel, with a tail-wag wiggle.
		var want := atan2(dir.x, dir.z)
		n.rotation.y = lerp_angle(n.rotation.y, want + sin(f["phase"]) * 0.18, 1.0 - exp(-dt * 4.0))
		n.rotation.x = lerp_angle(n.rotation.x, -dir.y * 0.4, 1.0 - exp(-dt * 3.0))
