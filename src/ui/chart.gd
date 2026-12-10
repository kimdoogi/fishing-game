extends CanvasLayer
## Full-screen sea chart (M). Wheel to zoom, drag to pan; hovering a zone shows
## what is known about it on the side.

const Data := preload("res://src/data.gd")
const Style := preload("res://src/ui/style.gd")
const MapView := preload("res://src/ui/map_view.gd")
const LOCAL_MPP := 1.5

var game: Node
var player: Node3D
var boat: Node3D
var thumbs: Node
var is_open := false

var _root: Control
var _map: Control
var _overview: TextureRect
var _overview_version := -1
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
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.gui_input.connect(_on_map_input)
	row.add_child(_map)
	var side_panel := PanelContainer.new()
	side_panel.add_theme_stylebox_override("panel", Style.box(Style.PAPER_DARK, Style.INK, 3, 16, 18.0))
	side_panel.custom_minimum_size = Vector2(370.0, 660.0)
	row.add_child(side_panel)
	var side_column := VBoxContainer.new()
	side_column.add_theme_constant_override("separation", 10)
	side_panel.add_child(side_column)
	var overview_row := HBoxContainer.new()
	overview_row.add_theme_constant_override("separation", 18)
	side_column.add_child(overview_row)
	_overview = TextureRect.new()
	_overview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overview.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_overview.draw.connect(_draw_viewport_marker)
	_overview.gui_input.connect(_on_overview_input)
	overview_row.add_child(_overview)
	var legend := VBoxContainer.new()
	legend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overview_row.add_child(legend)
	legend.add_child(Style.label("전체 해도", 22, Style.INK, 900))
	legend.add_child(Style.label("□  보는 범위", 17, Style.INK, 700))
	legend.add_child(Style.label("●  내 위치", 17, Style.CORAL_DARK, 700))
	legend.add_child(Style.label("클릭으로 이동", 15, Style.INK_SOFT, 600))
	side_column.add_child(HSeparator.new())
	var side_scroll := ScrollContainer.new()
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_column.add_child(side_scroll)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 8)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(_side)
	var prompts := HBoxContainer.new()
	prompts.add_theme_constant_override("separation", 10)
	col.add_child(prompts)
	for pair in [["휠", "확대·축소"], ["드래그 / WASD", "이동"], ["M", "닫기"]]:
		prompts.add_child(Style.keycap(pair[0], 17))
		prompts.add_child(Style.label(pair[1] + "     ", 18, Style.INK_SOFT, 700))
	var overview := Button.new()
	overview.text = "전체 해도 보기"
	overview.pressed.connect(_fit_chart)
	prompts.add_child(overview)
	_root.visible = false


func open() -> void:
	is_open = true
	_map.boat = boat
	_map.player = player
	_map.game = game
	_shown_zone = ""
	_root.visible = true
	var extent: Vector2 = game.MAP_MAX - game.MAP_MIN
	_overview.custom_minimum_size = extent * (190.0 / extent.y)
	_map.center = Vector2(player.global_position.x, player.global_position.z)
	_map.mpp = LOCAL_MPP
	_limit_center()
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not is_open:
		return
	is_open = false
	_dragging = false
	_root.visible = false
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not is_open:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if direction != Vector2.ZERO:
		_map.center += direction * 520.0 * _map.mpp * dt
		_limit_center()
	_update_overview()
	_overview.queue_redraw()
	# The zone under the mouse, or else the one we are in.
	var zone := Data.zone_at(player.global_position)
	var mp := _map.get_local_mouse_position()
	if Rect2(Vector2.ZERO, _map.size).has_point(mp):
		var w: Vector2 = _map.s2w(mp)
		if Rect2(game.MAP_MIN, game.MAP_MAX - game.MAP_MIN).has_point(w):
			zone = Data.zone_at(Vector3(w.x, 0.0, w.y))
		else:
			zone = "outside_chart"
	_map.hover_zone = zone
	if zone != _shown_zone or game.explored_version != _shown_version:
		_shown_zone = zone
		_shown_version = game.explored_version
		_fill_side(zone)


func _update_overview() -> void:
	if _overview_version == game.explored_version:
		return
	_overview_version = game.explored_version
	var img := Image.create(game.map_w, game.map_h, false, Image.FORMAT_RGB8)
	img.fill(Style.INK_SOFT)
	for y in game.map_h:
		for x in game.map_w:
			if game.explored[y * game.map_w + x] == 0:
				continue
			var world: Vector2 = game.MAP_MIN + (Vector2(x, y) + Vector2(0.5, 0.5)) * game.CELL
			var p := Vector3(world.x, 0.0, world.y)
			var color: Color = Data.ZONES[Data.zone_at(p)]["color"]
			if world.y > 40.0 or Data.is_land(p):
				color = MapView.GRASS
			img.set_pixel(x, y, color)
	_overview.texture = ImageTexture.create_from_image(img)


func _draw_viewport_marker() -> void:
	if not is_open:
		return
	var scale_to_mini: Vector2 = _overview.size / (game.MAP_MAX - game.MAP_MIN)
	var origin: Vector2 = (_map.s2w(Vector2.ZERO) - game.MAP_MIN) * scale_to_mini
	var visible_area := Rect2(origin, _map.size * _map.mpp * scale_to_mini)
	var bounds := Rect2(Vector2.ZERO, _overview.size)
	var marker := visible_area.intersection(bounds)
	_overview.draw_rect(bounds, Style.INK, false, 2.0)
	_overview.draw_rect(marker, Color(Style.CREAM, 0.15))
	_overview.draw_rect(marker, Style.CREAM, false, 2.0)
	var here := Vector2(player.global_position.x, player.global_position.z)
	var dot: Vector2 = (here - game.MAP_MIN) * scale_to_mini
	if bounds.has_point(dot):
		_overview.draw_circle(dot, 4.0, Style.INK)
		_overview.draw_circle(dot, 3.0, Style.CORAL)


func _on_overview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_equal_approx(_map.mpp, _overview_mpp()):
			_map.mpp = LOCAL_MPP
		_map.center = game.MAP_MIN + event.position / _overview.size * (game.MAP_MAX - game.MAP_MIN)
		_limit_center()


func _fill_side(zone: String) -> void:
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	if zone == "outside_chart":
		_side.add_child(Style.label("해도 범위 밖", 26, Style.INK_SOFT, 800))
		return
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
		if _listed(f, zone):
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
		if not _listed(f, zone):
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


func _listed(fish: Dictionary, zone: String) -> bool:
	if fish["id"] == Data.LEGEND_ID:
		return zone == "storm" and game.discoveries.has("ghost")
	return fish["zones"].get(zone, 0.0) >= 5.0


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
		_limit_center()


func _overview_mpp() -> float:
	var extent: Vector2 = game.MAP_MAX - game.MAP_MIN
	var usable := _map.size.max(_map.custom_minimum_size) - Vector2(64, 64)
	return maxf(extent.x / usable.x, extent.y / usable.y)


func _fit_chart() -> void:
	_map.center = (game.MAP_MIN + game.MAP_MAX) * 0.5
	_map.mpp = _overview_mpp()


func _limit_center() -> void:
	var midpoint: Vector2 = (game.MAP_MIN + game.MAP_MAX) * 0.5
	var half_view: Vector2 = (_map.size - Vector2(64, 64)) * _map.mpp * 0.5
	_map.center = _map.center.clamp(midpoint.min(game.MAP_MIN + half_view), midpoint.max(game.MAP_MAX - half_view))


func _zoom(factor: float, at: Vector2) -> void:
	var before: Vector2 = _map.s2w(at)
	_map.mpp = clampf(_map.mpp * factor, 0.3, _overview_mpp())
	_map.center += before - _map.s2w(at)
	_limit_center()
