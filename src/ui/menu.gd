extends CanvasLayer
## The fish market and tackle shop. One modal paper panel, rebuilt on every change.
## While it is open the mouse is free and the player cannot move or fish.

const Style := preload("res://src/ui/style.gd")
const Data := preload("res://src/data.gd")

const SHOP_ICONS := {"rod": "rod", "reel": "reel", "line": "line", "bait": "bait", "engine": "engine", "hold": "hold",
	"tank": "engine", "hull": "anchor"}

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
	var built := Style.modal(self, Vector2(760.0, 0.0))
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
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(Style.keycap("E", 16))
	foot.add_child(Style.label("또는", 16, Style.INK_SOFT, 600))
	foot.add_child(Style.keycap("Esc", 16))
	foot.add_child(Style.label("닫기", 16, Style.INK_SOFT, 700))
	_box.add_child(foot)


func _wallet() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(Style.icon_rect("coin", 34.0))
	row.add_child(Style.label("%s원" % _commas(game.money), 26, Style.GOLD_DARK, 900))
	return row


func _build_market() -> void:
	var head := Style.header("갈매기항 수산시장", "fish_school", "잡아 온 물고기를 판다. 크고 귀한 놈일수록 비싸다.")
	head.add_child(_spacer())
	head.add_child(_wallet())
	_box.add_child(head)
	if game.bonus_fish != "":
		var deal := PanelContainer.new()
		deal.add_theme_stylebox_override("panel", Style.box(Color("#fde3c8"), Style.CORAL, 2, 12, 10.0))
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 10)
		dr.add_child(Style.icon_rect("alert", 30.0))
		dr.add_child(Style.label("오늘의 시세 — %s 1.5배!" % game.bonus_fish, 21, Style.CORAL_DARK, 900))
		deal.add_child(dr)
		_box.add_child(deal)
	if game.hold.is_empty():
		var msg := ("다 팔았다!  +%s원" % _commas(_last_sale)) if _last_sale >= 0 else "어창이 비었다. 바다에 나가서 잡아 오자."
		_box.add_child(Style.label(msg, 24, Style.SEA_DARK if _last_sale >= 0 else Style.INK_SOFT, 900))
	else:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0.0, mini(game.hold.size(), 5) * 72.0)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_box.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		scroll.add_child(list)
		for item in game.hold:
			list.add_child(_fish_row(item))
	var sell := Button.new()
	sell.text = "전부 팔기   +%s원" % _commas(game.hold_value())
	sell.disabled = game.hold.is_empty()
	sell.custom_minimum_size = Vector2(0.0, 64.0)
	sell.add_theme_font_size_override("font_size", 26)
	sell.add_theme_stylebox_override("normal", Style.button_box(Style.GOLD, Style.GOLD_DARK))
	sell.add_theme_stylebox_override("hover", Style.button_box(Style.GOLD.lightened(0.15), Style.GOLD_DARK))
	sell.add_theme_stylebox_override("pressed", Style.button_box(Style.GOLD_DARK, Style.GOLD_DARK.darkened(0.3), true))
	sell.pressed.connect(_sell)
	_box.add_child(sell)
	_box.add_child(_snack_bar())


## The market's snack stall: food to carry out to sea (H to eat).
func _snack_bar() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Color("#fff3d6"), Color(Style.INK, 0.18), 2, 14, 10.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(Style.label("매점", 22, Style.INK, 900))
	title.add_child(Style.label("바다에서 배고프면 꺼내 먹자 — [H] 김밥, 컵라면은 버너·주방에서", 16, Style.INK_SOFT, 600))
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	for id in ["kimbap", "cup_noodle"]:
		var sn: Dictionary = Data.SNACKS[id]
		var have: int = game.snacks.get(id, 0)
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 8)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(Style.icon_rect(sn["icon"], 44.0))
		cell.add_child(Style.label("%s  %d/%d" % [sn["name"], have, sn["max"]], 20, Style.INK, 800))
		var b := Button.new()
		b.text = "%s원" % _commas(sn["price"])
		b.custom_minimum_size = Vector2(96.0, 40.0)
		b.disabled = have >= sn["max"] or game.money < sn["price"]
		b.add_theme_stylebox_override("normal", Style.button_box(Style.MINT, Style.MINT.darkened(0.35)))
		b.add_theme_stylebox_override("hover", Style.button_box(Style.MINT.lightened(0.15), Style.MINT.darkened(0.35)))
		b.pressed.connect(func() -> void:
			net.act("buy_snack", [id])
			_rebuild())
		cell.add_child(b)
		row.add_child(cell)
	return panel


func _fish_row(item: Dictionary) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", Style.box(Color(1, 1, 1, 0.55), Color(Style.INK, 0.15), 2, 12, 6.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var pic := TextureRect.new()
	pic.texture = thumbs.texture(item["id"]) if thumbs else null
	pic.custom_minimum_size = Vector2(110.0, 55.0)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(pic)
	var nm := Style.label("%s" % item["name"], 22, Style.INK, 900)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.custom_minimum_size = Vector2(170.0, 0.0)
	h.add_child(nm)
	var size_l := Style.label("%dcm" % int(item["cm"]), 20, Style.INK_SOFT, 800)
	size_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(size_l)
	if item["name"] == game.bonus_fish:
		h.add_child(Style.icon_rect("alert", 26.0))
	var price := Style.label("%s원" % _commas(game.sale_price(item)), 22, Style.GOLD_DARK, 900)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(price)
	return row


func _sell() -> void:
	_last_sale = net.act("sell_all")
	_rebuild()


func _build_shop() -> void:
	var head := Style.header("낚시점 · 조선소", "anchor", "번 돈으로 장비를 올리고 더 큰 배로 갈아탄다.")
	head.add_child(_spacer())
	head.add_child(_wallet())
	_box.add_child(head)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	for t in [["gear", "장비 업그레이드"], ["boats", "배 사기"]]:
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(200.0, 46.0)
		if t[0] == _tab:
			b.add_theme_stylebox_override("normal", Style.button_box(Style.CORAL, Style.CORAL_DARK))
			b.add_theme_stylebox_override("hover", Style.button_box(Style.CORAL, Style.CORAL_DARK))
		else:
			b.add_theme_stylebox_override("normal", Style.button_box(Color("#b9ad92"), Color("#8f8470")))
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
	grid.custom_minimum_size = Vector2(760.0, 0.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_box.add_child(grid)
	for key in game.ORDER:
		grid.add_child(_upgrade_card(key))


func _build_boats() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_box.add_child(list)
	var now: String = "부두 낚시 (배 없음)" if game.boat == "" else Data.BOATS[game.boat]["name"]
	list.add_child(Style.label("지금: " + now, 19, Style.INK_SOFT, 800))
	for id in Data.BOAT_ORDER:
		var b: Dictionary = Data.BOATS[id]
		var card := PanelContainer.new()
		var owned: bool = game.boat == id
		card.add_theme_stylebox_override("panel", Style.box(Color(1, 1, 1, 0.75) if owned else Color(1, 1, 1, 0.55),
			Style.MINT if owned else Color(Style.INK, 0.2), 3 if owned else 2, 16, 14.0))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		card.add_child(h)
		var pic := TextureRect.new()
		pic.texture = thumbs.boat_texture(id) if thumbs else Style.icon("boat")
		pic.custom_minimum_size = Vector2(170.0, 104.0)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(pic)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(col)
		col.add_child(Style.label(b["name"], 24, Style.INK, 900))
		var limit: String = "노 젓기 체력 %.0f분" % b["stamina"] if b["stamina"] > 0.0 else "연료 %.0f분" % b["fuel"]
		col.add_child(Style.label("어창 %d칸 · %s · %.1f노트" % [b["hold"], limit, b["speed"] * 1.944], 17, Style.SEA_DARK, 800))
		var places: Array[String] = []
		for z in Data.ZONE_ORDER:
			if Data.ZONE_NEEDS.has(z) and Data.ZONE_NEEDS[z][0] == b["tier"] and Data.ZONE_NEEDS[z][1] == 0:
				places.append(Data.ZONES[z]["name"])
		var desc := Style.label(b["desc"] + ("
새로 갈 수 있는 곳: " + ", ".join(places) if not places.is_empty() else ""), 16, Style.INK_SOFT, 600)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(430.0, 0.0)
		col.add_child(desc)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(170.0, 56.0)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if owned:
			btn.text = "타는 중"
			btn.disabled = true
		elif b["tier"] <= game.boat_tier():
			btn.text = "이미 더 큰 배"
			btn.disabled = true
		else:
			btn.text = "%s원" % _commas(b["price"])
			btn.disabled = not game.can_buy_boat(id)
			btn.pressed.connect(func() -> void:
				if net.act("buy_boat", [id]):
					_rebuild())
		h.add_child(btn)
		list.add_child(card)
	list.add_child(Style.label("새 배는 잔교에 묶여 있다. 헌 배는 조선소가 가져간다.", 16, Style.INK_SOFT, 600))


func _upgrade_card(key: String) -> Control:
	var info: Dictionary = game.UPGRADES[key]
	var lv: int = game.level(key)
	var top: int = game.max_level(key)
	var price: int = game.next_price(key)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.box(Color(1, 1, 1, 0.6), Color(Style.INK, 0.2), 2, 16, 14.0))
	card.custom_minimum_size = Vector2(370.0, 0.0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	h.add_child(Style.icon_rect(SHOP_ICONS.get(key, "star"), 64.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(Style.label(info["name"], 22, Style.INK, 900))
	# Level pips.
	for i in top:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(14.0, 14.0)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.add_theme_stylebox_override("panel", Style.box(Style.MINT if i < lv else Color(Style.INK, 0.15), Color.TRANSPARENT, 0, 7, 0.0))
		title.add_child(pip)
	col.add_child(title)
	var desc := Style.label(info["desc"], 16, Style.INK_SOFT, 600)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(200.0, 0.0)
	col.add_child(desc)
	var b := Button.new()
	if price < 0:
		b.text = "최고 단계"
		b.disabled = true
	else:
		b.text = "%s원" % _commas(price)
		b.disabled = game.money < price
		b.pressed.connect(_buy.bind(key))
	b.add_theme_font_size_override("font_size", 19)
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
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
