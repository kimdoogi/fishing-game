extends CanvasLayer
## The fish market and tackle shop. One modal board, rebuilt on every change.
## While it is open the mouse is free and the player cannot move or fish.

const Style := preload("res://src/ui/style.gd")
const Data := preload("res://src/data.gd")

const SHOP_ICONS := {"rod": "rod", "reel": "reel", "line": "line", "bait": "bait", "engine": "engine", "hold": "hold",
	"tank": "engine", "hull": "anchor"}
## What each upgrade does, in as few words as a shop tag.
const SHORT := {"rod": "감기 속도 ▲", "reel": "던지기 거리 ▲", "line": "끊김 ▼", "bait": "입질 ▲",
	"engine": "배 속도 ▲", "hold": "어창 +6칸", "tank": "연료 +3분", "hull": "새 바다 개방"}
## What a boat brings aboard, as a tag.
const BOAT_TAG := {"rowboat": "노 젓는 배", "motorboat": "도마", "trawler": "버너 · 집어등", "deepsea": "선실 · 주방 · 침실"}

var game: Node
var player: Node3D
var net: Node
var thumbs: Node

var is_open := false
var _kind := ""
var _root: Control
var _box: VBoxContainer
var _last_sale := -1
var _tab := "gear"


func _ready() -> void:
	layer = 10
	var built := Style.modal(self, Vector2(780.0, 0.0))
	_root = built[0]
	_box = built[1]
	_root.visible = false


func open(kind: String) -> void:
	_kind = kind
	_last_sale = -1
	is_open = true
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.visible = true
	_rebuild()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if _kind == "market":
		_build_market()
	else:
		_build_shop()
	_box.add_child(Style.key_row([["Esc", "닫기"]]))


func _head(title: String, icon: String, color: Color) -> HBoxContainer:
	var head := Style.header(title, icon, "", color)
	head.add_child(_spacer())
	head.add_child(Style.money_tag(Style.commas(game.money) + "원", 30))
	return head


func _build_market() -> void:
	_box.add_child(_head("수산시장", "fish_school", Style.SEA))
	if game.bonus_fish != "":
		var deal := PanelContainer.new()
		deal.add_theme_stylebox_override("panel", Style.slot(Color("#ffe1cf"), Style.CORAL_DARK, 6.0))
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 10)
		dr.add_child(Style.icon_rect("alert", 30.0))
		dr.add_child(Style.title("오늘의 특가", 22, Style.CORAL_DARK))
		dr.add_child(Style.title("%s  ×1.5" % game.bonus_fish, 22, Style.INK))
		deal.add_child(dr)
		_box.add_child(deal)
	if game.hold.is_empty():
		if _last_sale >= 0:
			_box.add_child(Style.title("+%s원" % Style.commas(_last_sale), 44, Style.GOLD, 8))
		else:
			_box.add_child(Style.title("어창이 비었다", 26, Style.INK_SOFT))
	else:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0.0, mini(game.hold.size(), 5) * 74.0)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_box.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
		scroll.add_child(list)
		for item in game.hold:
			list.add_child(_fish_row(item))
	var sell := Button.new()
	sell.text = "전부 팔기   +%s원" % Style.commas(game.hold_value())
	sell.disabled = game.hold.is_empty()
	sell.custom_minimum_size = Vector2(0.0, 70.0)
	sell.add_theme_font_size_override("font_size", 30)
	Style.paint_button(sell, Style.GOLD, Style.GOLD_DARK)
	sell.pressed.connect(_sell)
	_box.add_child(sell)
	_box.add_child(_snack_bar())


## The market's snack stall: food to carry out to sea.
func _snack_bar() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.slot(Color("#fff1cc"), Style.OUTLINE, 10.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	row.add_child(Style.title("매점", 26, Style.INK))
	for id in ["kimbap", "cup_noodle"]:
		var sn: Dictionary = Data.SNACKS[id]
		var have: int = game.snacks.get(id, 0)
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 8)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(Style.icon_rect(sn["icon"], 46.0))
		var nm := Style.title("%s %d/%d" % [sn["name"], have, sn["max"]], 21, Style.INK)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(nm)
		if id == "kimbap":
			cell.add_child(Style.keycap("H", 15))
		var b := Button.new()
		b.text = "%s원" % Style.commas(sn["price"])
		b.custom_minimum_size = Vector2(100.0, 46.0)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 20)
		b.disabled = have >= sn["max"] or game.money < sn["price"]
		Style.paint_button(b, Style.MINT, Style.MINT_DARK)
		b.pressed.connect(func() -> void:
			net.act("buy_snack", [id])
			_rebuild())
		cell.add_child(b)
		row.add_child(cell)
	return panel


func _fish_row(item: Dictionary) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", Style.slot(Style.SLOT, Style.OUTLINE, 6.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var pic := TextureRect.new()
	pic.texture = thumbs.texture(item["id"]) if thumbs else null
	pic.custom_minimum_size = Vector2(110.0, 55.0)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(pic)
	var nm := Style.title(item["name"], 24, Style.INK)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.custom_minimum_size = Vector2(190.0, 0.0)
	h.add_child(nm)
	var size_l := Style.title("%dcm" % int(item["cm"]), 22, Style.INK_SOFT)
	size_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(size_l)
	if item["name"] == game.bonus_fish:
		h.add_child(Style.chip("alert", "×1.5", Style.CORAL_DARK, 18))
	var price := Style.title("%s원" % Style.commas(game.sale_price(item)), 24, Style.GOLD_DARK)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(price)
	return row


func _sell() -> void:
	_last_sale = net.act("sell_all")
	_rebuild()


func _build_shop() -> void:
	_box.add_child(_head("낚시점", "anchor", Style.CORAL))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for t in [["gear", "장비"], ["boats", "배"]]:
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(170.0, 52.0)
		if t[0] == _tab:
			Style.paint_button(b, Style.NAVY, Style.OUTLINE)
		else:
			Style.paint_button(b, Color("#d9cba7"), Color("#a99a74"), Style.INK)
		b.pressed.connect(func() -> void:
			_tab = t[0]
			_rebuild())
		tabs.add_child(b)
	_box.add_child(tabs)
	if _tab == "boats":
		_build_boats()
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(780.0, 0.0)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_box.add_child(grid)
	for key in game.ORDER:
		grid.add_child(_upgrade_card(key))


func _build_boats() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_box.add_child(list)
	for id in Data.BOAT_ORDER:
		var b: Dictionary = Data.BOATS[id]
		var card := PanelContainer.new()
		var owned: bool = game.boat == id
		card.add_theme_stylebox_override("panel", Style.slot(Color("#e5f8ee") if owned else Style.SLOT,
			Style.MINT_DARK if owned else Style.OUTLINE, 12.0))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		card.add_child(h)
		var pic := TextureRect.new()
		pic.texture = thumbs.boat_texture(id) if thumbs else Style.icon("boat")
		pic.custom_minimum_size = Vector2(170.0, 100.0)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(pic)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(col)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		top.add_child(Style.title(b["name"], 28, Style.INK))
		var tag := Style.label(BOAT_TAG.get(id, ""), 17, Style.SEA_DARK, 900)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tag)
		col.add_child(top)
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 16)
		stats.add_child(Style.chip("cooler", "%d칸" % b["hold"], Style.INK, 18))
		if b["stamina"] > 0.0:
			stats.add_child(Style.chip("hunger", "체력 %d분" % int(b["stamina"]), Style.INK, 18))
		else:
			stats.add_child(Style.chip("engine", "%d분" % int(b["fuel"]), Style.INK, 18))
		stats.add_child(Style.chip("compass", "%.1f노트" % (b["speed"] * 1.944), Style.INK, 18))
		col.add_child(stats)
		var places: Array[String] = []
		for z in Data.ZONE_ORDER:
			if Data.ZONE_NEEDS.has(z) and Data.ZONE_NEEDS[z][0] == b["tier"] and Data.ZONE_NEEDS[z][1] == 0:
				places.append(Data.ZONES[z]["name"])
		if not places.is_empty():
			col.add_child(Style.chip("map", ", ".join(places), Style.SEA_DARK, 16))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(170.0, 60.0)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if owned:
			btn.text = "내 배"
			btn.disabled = true
		elif b["tier"] <= game.boat_tier():
			btn.text = "-"
			btn.disabled = true
		else:
			btn.text = "%s원" % Style.commas(b["price"])
			btn.disabled = not game.can_buy_boat(id)
			Style.paint_button(btn, Style.GOLD, Style.GOLD_DARK)
			btn.pressed.connect(func() -> void:
				if net.act("buy_boat", [id]):
					_rebuild())
		h.add_child(btn)
		list.add_child(card)


func _upgrade_card(key: String) -> Control:
	var info: Dictionary = game.UPGRADES[key]
	var lv: int = game.level(key)
	var top: int = game.max_level(key)
	var price: int = game.next_price(key)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.slot(Style.SLOT, Style.OUTLINE, 12.0))
	card.custom_minimum_size = Vector2(380.0, 0.0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var ic := Style.icon_rect(SHOP_ICONS.get(key, "star"), 72.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 5)
	title.add_child(Style.title(info["name"], 24, Style.INK))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(4.0, 0.0)
	title.add_child(gap)
	# Level pips: chunky squares.
	for i in top:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(16.0, 16.0)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.add_theme_stylebox_override("panel", Style.box(Style.GOLD if i < lv else Color(Style.INK, 0.12), Style.OUTLINE, 2, 4, 0.0))
		title.add_child(pip)
	col.add_child(title)
	col.add_child(Style.label(SHORT.get(key, info["desc"]), 17, Style.SEA_DARK, 900))
	var b := Button.new()
	if price < 0:
		b.text = "MAX"
		b.disabled = true
	else:
		b.text = "%s원" % Style.commas(price)
		b.disabled = game.money < price
		b.pressed.connect(_buy.bind(key))
	b.add_theme_font_size_override("font_size", 22)
	col.add_child(b)
	return card


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _buy(key: String) -> void:
	net.act("buy", [key])
	_rebuild()


static func _commas(n: int) -> String:
	return Style.commas(n)
