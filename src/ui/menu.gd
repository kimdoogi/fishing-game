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
var _focus_note := ""
var _just_found := false
var _shown_notes: Array = []
var _shown_high := false
var _highlight_high := false
var _dialogue := preload("res://src/ui/mentor_dialogue.gd").new()


func _ready() -> void:
	layer = 10
	var built := Style.modal(self, Vector2(780.0, 0.0))
	_root = built[0]
	_box = built[1]
	_root.visible = false
	add_child(_dialogue)
	_dialogue.hide()
	game.changed.connect(_refresh_open_notes)


func _refresh_open_notes() -> void:
	if is_open and (_kind == "kit" or (_kind == "shop" and _tab == "baits")) and _shown_high != game.bait_known("high"):
		_rebuild()
	if is_open and _kind == "notes" and game.discoveries != _shown_notes:
		var latest: String = game.discoveries.back() if not game.discoveries.is_empty() else ""
		_just_found = latest != "" and not _shown_notes.has(latest)
		_focus_note = latest
		_rebuild()


func open(kind: String, focus_note := "", just_found := false) -> void:
	_kind = kind
	_focus_note = focus_note
	_just_found = just_found
	_last_sale = -1
	is_open = true
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.visible = kind != "mentor"
	_dialogue.visible = kind == "mentor"
	_highlight_high = kind == "kit" and game.bait_known("high") and not game.seen_high_bait
	if _highlight_high:
		net.mark_high_bait_seen()
	if _dialogue.visible:
		_dialogue.begin(game.bait_known("high"))
	else:
		_rebuild()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_dialogue.hide()
	_root.visible = false
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit and not event.is_action_pressed("ui_cancel"):
		return
	if is_open and _kind == "mentor" and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _dialogue.advance():
			if game.bait_known("high"):
				close()
			else:
				net.act("discover", ["bait_lesson"])
				open("mentor_reward")
		return
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if _kind == "market":
		_build_market()
	elif _kind == "mentor_reward":
		_box.add_child(Style.header("기술 해금", "bait"))
		_note_card(_box, "상급 미끼 손질법", "미끼 상자에서 만들고, 낚시점에서 산다.", "전수 완료")
	elif _kind in ["kit", "notes"]:
		_box.add_child(Style.header("낚시 가방", "bait", "", Style.SEA))
		_bag_tabs()
		if _kind == "kit":
			_build_baits(false)
		else:
			_build_notes()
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
	for t in [["gear", "장비"], ["boats", "배"], ["baits", "미끼"]]:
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
	if _tab == "baits":
		_build_baits(true)
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(780.0, 0.0)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_box.add_child(grid)
	for key in game.ORDER:
		grid.add_child(_upgrade_card(key))


func _action(parent: Control, title: String, callback: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = title
	button.disabled = disabled
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


## Bait box rows: name and stock, equip; then the recipe with craft and buy.
func _build_baits(at_shop: bool) -> void:
	_shown_high = game.bait_known("high")
	for id in Data.BAITS:
		if not game.bait_known(id):
			continue
		var fresh: bool = _highlight_high and id == "high"
		var selected: bool = id == game.selected_bait
		var card := PanelContainer.new()
		var rim: Color = Style.GOLD_DARK if fresh else (Style.MINT_DARK if selected else Style.OUTLINE)
		card.add_theme_stylebox_override("panel", Style.slot(Color("#fff3cc") if fresh else Style.SLOT, rim, 10.0))
		_box.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		card.add_child(col)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		col.add_child(row)
		row.add_child(Style.icon_rect("bait", 44.0))
		var nm := Style.title(Data.BAITS[id]["name"], 26, Style.INK)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nm)
		var count: String = "∞" if id == "basic" else "×%d" % game.bait_stock[id]
		row.add_child(Style.chip("", count, Style.SEA_DARK, 24))
		if fresh:
			row.add_child(_badge("NEW"))
		row.add_child(_spacer())
		var equip := _action(row, "장착 중" if selected else "장착", _bait_action.bind("equip", id),
			selected or (id != "basic" and game.bait_stock[id] < 1))
		if not selected:
			Style.paint_button(equip, Style.SEA, Style.SEA_DARK)
		if id == "basic":
			continue
		var controls := HBoxContainer.new()
		controls.add_theme_constant_override("separation", 10)
		col.add_child(controls)
		var ingredients: Array = game.bait_ingredients(id)
		var recipe: String = {"medium": "물고기 1마리", "high": "350원 넘는 물고기 %d마리" % Data.BAITS.high.fish_needed, "storm": "유령멸치 1마리"}[id]
		if not ingredients.is_empty():
			var names := PackedStringArray()
			for item in ingredients:
				names.append("%s %d원" % [item.name, item.price])
			recipe = ", ".join(names)
		var need := Style.label(recipe, 16, Style.INK_SOFT if ingredients.is_empty() else Style.INK, 800)
		need.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		need.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controls.add_child(need)
		var craft := _action(controls, "제작 +%d" % (1 if id == "storm" else 3),
			_bait_action.bind("craft", id, ingredients.duplicate(true)), ingredients.is_empty())
		Style.paint_button(craft, Style.GOLD, Style.GOLD_DARK)
		if at_shop and id != "storm":
			var price: int = Data.BAITS[id]["price"]
			var buy := _action(controls, "%s원" % Style.commas(price), _bait_action.bind("buy", id), game.money < price)
			Style.paint_button(buy, Style.MINT, Style.MINT_DARK)


func _bait_action(action: String, id: String, ingredients := []) -> void:
	match action:
		"equip": game.equip_bait(id)
		"buy": net.act("buy_bait", [id])
		"craft": net.act("craft_bait", [id, ingredients])
	_rebuild()


func _bag_tabs() -> void:
	var tabs := TabBar.new()
	tabs.add_tab("미끼 상자")
	tabs.add_tab("발견 수첩")
	tabs.current_tab = 0 if _kind == "kit" else 1
	tabs.add_theme_font_override("font", Style.display())
	tabs.add_theme_font_size_override("font_size", 22)
	tabs.add_theme_constant_override("h_separation", 10)
	var active := Style.box(Style.NAVY, Style.OUTLINE, 3, 10, 10)
	active.border_width_bottom = 8
	active.content_margin_left = 26
	active.content_margin_right = 26
	var inactive := active.duplicate() as StyleBoxFlat
	inactive.bg_color = Color("#d9cba7")
	var hover := inactive.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#e8dcbc")
	tabs.add_theme_stylebox_override("tab_selected", active)
	tabs.add_theme_stylebox_override("tab_unselected", inactive)
	tabs.add_theme_stylebox_override("tab_hovered", hover)
	tabs.add_theme_color_override("font_selected_color", Color.WHITE)
	tabs.add_theme_color_override("font_unselected_color", Style.INK)
	tabs.add_theme_color_override("font_outline_color", Style.OUTLINE)
	tabs.add_theme_color_override("font_hovered_color", Style.INK)
	tabs.tab_changed.connect(func(index: int) -> void:
		var focused := tabs.has_focus()
		open("kit" if index == 0 else "notes")
		if focused:
			var next_tabs := _box.get_child(1) as TabBar
			next_tabs.grab_focus())
	_box.add_child(tabs)


func _build_notes() -> void:
	_shown_notes = game.discoveries.duplicate()
	if _shown_notes.is_empty():
		_note_card(_box, "첫 장에 써 둔 꿈", "언젠가 내 손으로 전설을 낚고 낚시왕이 되자.\n오늘은 갈매기항 잔교에서 첫 줄을 던진다.", "")
		return

	var ids := _shown_notes.duplicate()
	ids.reverse()
	var latest: String = ids.front()
	var focus: String = _focus_note if ids.has(_focus_note) else latest
	ids.erase(focus)
	ids.push_front(focus)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(138.0 * ids.size(), 450.0)
	_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for id in ids:
		var marker := ""
		if id == focus:
			marker = "NEW" if _just_found else ("최근" if id == latest else "")
		var note: Array = game.NOTES[id]
		_note_card(list, note[0], note[1], marker)


func _note_card(parent: Control, title: String, text: String, marker: String) -> void:
	var highlighted := not marker.is_empty()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.slot(Color("#fff3cc") if highlighted else Style.SLOT,
		Style.GOLD_DARK if highlighted else Style.OUTLINE, 14.0))
	parent.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	card.add_child(content)
	var heading := HBoxContainer.new()
	content.add_child(heading)
	heading.add_child(Style.title(title, 26, Style.INK))
	if highlighted:
		heading.add_child(_spacer())
		heading.add_child(_badge(marker))
	var body := Style.label(text, 18, Style.INK_SOFT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(body)


func _badge(text: String) -> PanelContainer:
	var tag := PanelContainer.new()
	var fill := Style.box(Style.CORAL, Style.OUTLINE, 2, 6, 2)
	fill.content_margin_left = 9
	fill.content_margin_right = 9
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.add_theme_stylebox_override("panel", fill)
	tag.add_child(Style.title(text, 17, Color.WHITE))
	return tag


func _build_boats() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_box.add_child(list)
	if game.boat != "":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		var cap := Style.title("배 이름", 22, Style.INK)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cap)
		var field := LineEdit.new()
		field.placeholder_text = Data.BOATS[game.boat]["name"]
		field.text = game.ship_name()
		field.max_length = 18
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(field)
		var hull_id: String = game.boat
		var submit := func(value: String) -> void:
			if net.act("rename_boat", [hull_id, value]):
				_rebuild()
		field.text_submitted.connect(submit)
		_action(row, "저장", func() -> void: submit.call(field.text))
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
