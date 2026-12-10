extends CanvasLayer
## Fish encyclopedia (Tab). Uncaught species show as a silhouette with a rumour of
## where they live; caught ones show their picture, best size and catch count.

const Data := preload("res://src/data.gd")
const Style := preload("res://src/ui/style.gd")

var game: Node
var player: Node3D
var thumbs: Node
var is_open := false

var _root: Control
var _count: Label
var _bar: ProgressBar
var _grid: GridContainer


func _ready() -> void:
	layer = 10
	var built := Style.modal(self, Vector2(1220.0, 0.0))
	_root = built[0]
	var col: VBoxContainer = built[1]
	var head := Style.header("도감", "dex", "", Style.SEA)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var prog := VBoxContainer.new()
	prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count = Style.title("", 30, Style.INK)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prog.add_child(_count)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(260.0, 16.0)
	_bar.show_percentage = false
	prog.add_child(_bar)
	head.add_child(prog)
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1170.0, 600.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)
	col.add_child(Style.key_row([["휠", "넘기기"], ["Tab", "닫기"]]))
	_root.visible = false


func _card(f: Dictionary, index: int) -> Control:
	var known: bool = game.caught(f["id"])
	var card := PanelContainer.new()
	var s := Style.slot(Style.SLOT if known else Color("#ddd0b0"), Style.OUTLINE if known else Color(Style.OUTLINE, 0.4), 12.0)
	card.add_theme_stylebox_override("panel", s)
	card.custom_minimum_size = Vector2(278.0, 0.0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var top := HBoxContainer.new()
	top.add_child(Style.title("%02d" % (index + 1), 18, Style.INK_SOFT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var stars := Data.stars(f)
	for i in stars:
		var st := Style.icon_rect("star", 18.0)
		if not known:
			st.modulate = Color(0, 0, 0, 0.2)
		top.add_child(st)
	col.add_child(top)
	var pic := TextureRect.new()
	pic.texture = thumbs.texture(f["id"]) if thumbs else null
	pic.custom_minimum_size = Vector2(250.0, 125.0)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if not known:
		pic.modulate = Color(0.0, 0.0, 0.0, 0.8)
	col.add_child(pic)
	var name_row := HFlowContainer.new()
	name_row.custom_minimum_size.x = 250
	name_row.add_theme_constant_override("separation", 6)
	name_row.add_child(Style.title(f["name"] if known else "???", 26, Style.INK if known else Style.INK_SOFT))
	if known and not f["id"].begins_with("junk"):
		var got: Dictionary = game.dex[f["id"]]["variants"]
		for v in Data.VARIANTS:
			var chip := PanelContainer.new()
			var on: bool = got.has(v[0])
			var col_v: Color = {"giant": Style.SEA, "gold": Style.GOLD, "rainbow": Style.CORAL}[v[0]]
			chip.add_theme_stylebox_override("panel", Style.box(col_v if on else Color(Style.INK, 0.06), Style.OUTLINE if on else Color(Style.INK, 0.2), 2, 5, 3.0))
			chip.add_child(Style.label(v[1], 12, Color.WHITE if on else Color(Style.INK, 0.35), 900))
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			name_row.add_child(chip)
	col.add_child(name_row)
	var info := Style.label("", 15, Style.INK_SOFT, 600)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(252.0, 0.0)
	if known:
		var e: Dictionary = game.dex[f["id"]]
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 14)
		stats.add_child(Style.chip("line", "%dcm" % int(e["best"]), Style.INK, 18))
		stats.add_child(Style.chip("cooler", "×%d" % e["count"], Style.INK, 18))
		col.add_child(stats)
		info.text = f["desc"]
	elif f["id"] == Data.LEGEND_ID:
		# The legend's card hints at the ghost ship once its log has been found.
		info.text = "은갈치호의 일지: 폭풍 해협, 뇌광 미끼" if game.discoveries.has("ghost") else "전설"
	info.visible = info.text != ""
	col.add_child(info)
	var where := Style.label(Data.zone_names(f).replace(" · ", ", "), 14, Style.SEA_DARK if known else Style.INK_SOFT, 800)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.custom_minimum_size = Vector2(252.0, 0.0)
	col.add_child(where)
	return card


func _rebuild() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var known := 0
	for i in Data.FISH.size():
		var f: Dictionary = Data.FISH[i]
		if game.caught(f["id"]):
			known += 1
		_grid.add_child(_card(f, i))
	_count.text = "%d / %d    변종 %d / %d" % [known, Data.FISH.size(), game.variants_caught(), (Data.FISH.size() - 1) * Data.VARIANTS.size()]
	_bar.max_value = Data.FISH.size()
	_bar.value = known


func open() -> void:
	is_open = true
	if thumbs:
		thumbs.refresh()
	_rebuild()
	_root.visible = true
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
