extends CanvasLayer
## Full-screen sea chart (M). Wheel to zoom, drag to pan; hovering a zone shows
## what is known about it on the side.

const Data := preload("res://src/data.gd")
const Style := preload("res://src/ui/style.gd")
const MapView := preload("res://src/ui/map_view.gd")

var game: Node
var player: Node3D
var boat: Node3D
var thumbs: Node
var is_open := false

var _root: Control
var _map: Control
var _side: VBoxContainer
var _shown_zone := ""
var _shown_version := -1
var _dragging := false


func _ready() -> void:
	layer = 10
	var built := Style.modal(self, Vector2(1340.0, 0.0))
	_root = built[0]
	var col: VBoxContainer = built[1]
	col.add_child(Style.header("해도", "map", "갈매기항에서 지도 밖까지 — 가 본 바다만 그려진다"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	_map = MapView.new()
	_map.custom_minimum_size = Vector2(900.0, 660.0)
	_map.mpp = 6.6
	_map.center = Vector2(0.0, -1800.0)
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.gui_input.connect(_on_map_input)
	row.add_child(_map)
	var side_panel := PanelContainer.new()
	side_panel.add_theme_stylebox_override("panel", Style.box(Style.PAPER_DARK, Style.INK, 3, 16, 18.0))
	side_panel.custom_minimum_size = Vector2(370.0, 660.0)
	row.add_child(side_panel)
	var side_scroll := ScrollContainer.new()
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_panel.add_child(side_scroll)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 8)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(_side)
	var prompts := HBoxContainer.new()
	prompts.add_theme_constant_override("separation", 10)
	col.add_child(prompts)
	for pair in [["휠", "확대·축소"], ["드래그", "이동"], ["M", "닫기"]]:
		prompts.add_child(Style.keycap(pair[0], 17))
		prompts.add_child(Style.label(pair[1] + "     ", 18, Style.INK_SOFT, 700))
	_root.visible = false


func open() -> void:
	is_open = true
	_map.boat = boat
	_map.player = player
	_map.game = game
	_frame_explored()
	_shown_zone = ""
	_root.visible = true
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Open on what has been seen so far: the explored sea plus where we are, with a
## margin, instead of a mostly blank sheet of parchment.
func _frame_explored() -> void:
	var here: Vector3 = boat.global_position if player.aboard else player.global_position
	var lo := Vector2(here.x, here.z)
	var hi := lo
	for y in game.map_h:
		var z: float = game.MAP_MIN.y + (y + 0.5) * game.CELL
		if z > 40.0:
			continue    # the town strip is always "seen"; it says nothing about voyages
		for x in game.map_w:
			if game.explored[y * game.map_w + x] != 0:
				var cx: float = game.MAP_MIN.x + (x + 0.5) * game.CELL
				lo = Vector2(minf(lo.x, cx), minf(lo.y, z))
				hi = Vector2(maxf(hi.x, cx), maxf(hi.y, z))
	lo -= Vector2(220.0, 220.0)
	hi += Vector2(220.0, 160.0)
	var span := (hi - lo).max(Vector2(700.0, 500.0))
	var px: Vector2 = _map.size if _map.size.x > 10.0 else Vector2(1000.0, 680.0)
	_map.mpp = clampf(maxf(span.x / px.x, span.y / px.y), 0.6, 9.0)
	_map.center = (lo + hi) * 0.5


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	if not is_open:
		return
	# The zone under the mouse, or else the one we are in.
	var zone := Data.zone_at(player.global_position)
	var mp := _map.get_local_mouse_position()
	if Rect2(Vector2.ZERO, _map.size).has_point(mp):
		var w: Vector2 = _map.s2w(mp)
		zone = Data.zone_at(Vector3(w.x, 0.0, w.y))
	_map.hover_zone = zone
	if zone != _shown_zone or game.explored_version != _shown_version:
		_shown_zone = zone
		_shown_version = game.explored_version
		_fill_side(zone)


func _fill_side(zone: String) -> void:
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	var z: Dictionary = Data.ZONES[zone]
	var known: bool = game.seen(z.get("center", z["label_at"]))
	if Data.zone_at(player.global_position) == zone:
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", Style.box(Style.CORAL, Color.TRANSPARENT, 0, 10, 6.0))
		tag.add_child(Style.label("  지금 여기  ", 16, Color.WHITE, 900))
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_side.add_child(tag)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(Style.icon_rect(z.get("icon", "anchor"), 72.0))
	var title := Style.label(z["name"] if known else "미지의 바다", 30, Style.INK, 900)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	_side.add_child(head)
	var desc := Style.label(z.get("desc", "") if known else "아직 가 보지 못했다. 배를 몰고 가서 해도를 채우자.", 18, Style.INK_SOFT, 600)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(320.0, 0.0)
	_side.add_child(desc)
	_side.add_child(HSeparator.new())
	var total := 0
	var got := 0
	for f in Data.FISH:
		if f["zones"].get(zone, 0.0) >= 5.0:
			total += 1
			got += int(game.caught(f["id"]))
	var need: String = game.zone_block(zone)
	if need != "":
		var warn := Style.label("⚠ " + need, 16, Style.CORAL_DARK, 800)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warn.custom_minimum_size = Vector2(320.0, 0.0)
		_side.add_child(warn)
	_side.add_child(Style.label("여기서 잡히는 물고기  %d / %d" % [got, total], 19, Style.INK, 900))
	var any := false
	for f in Data.FISH:
		if f["zones"].get(zone, 0.0) < 5.0:
			continue
		any = true
		var caught: bool = game.caught(f["id"])
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var pic := TextureRect.new()
		pic.texture = thumbs.texture(f["id"]) if thumbs else null
		pic.custom_minimum_size = Vector2(88.0, 44.0)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not caught:
			pic.modulate = Color(0, 0, 0, 0.75)
		line.add_child(pic)
		var nm := Style.label(f["name"] if caught else "???", 19, Style.INK if caught else Style.INK_SOFT, 800)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(nm)
		_side.add_child(line)
	if not any:
		_side.add_child(Style.label("낚시할 곳이 아니다.", 17, Style.INK_SOFT, 600))


func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom(0.8, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom(1.25, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_map.center -= event.relative * _map.mpp


func _zoom(factor: float, at: Vector2) -> void:
	var before: Vector2 = _map.s2w(at)
	_map.mpp = clampf(_map.mpp * factor, 0.3, 9.0)
	_map.center += before - _map.s2w(at)
