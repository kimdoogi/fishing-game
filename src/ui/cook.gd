extends CanvasLayer
## Cooking at a galley station (cutting board, burner, galley stove). Pick a dish,
## pick the fish, wait for it to cook, then a card says how full you are.
## Eating a fish takes it out of the hold, so it is a choice against selling it.

const Style := preload("res://src/ui/style.gd")
const Data := preload("res://src/data.gd")

var game: Node
var player: Node3D
var thumbs: Node
var net: Node

var is_open := false
var _station := ""
var _root: Control
var _box: VBoxContainer
var _picks: Dictionary = {}      # food id -> chosen hold item (one-fish dishes)
var _confirm := ""               # food id waiting for a second click (rare fish)
var _cooking := ""
var _cook_t := 0.0
var _cook_total := 1.0
var _bar: ProgressBar
var _result: Dictionary = {}
var _result_t := 0.0


func _ready() -> void:
	layer = 10
	var built := Style.modal(self, Vector2(720.0, 0.0))
	_root = built[0]
	_box = built[1]
	_root.visible = false


func open(station: String) -> void:
	_station = station
	_picks.clear()
	_confirm = ""
	_cooking = ""
	_result = {}
	is_open = true
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.visible = true
	_rebuild()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_cooking = ""
	_root.visible = false
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		if _cooking == "":
			close()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not is_open:
		return
	if _cooking != "":
		_cook_t += dt
		if _bar:
			_bar.value = _cook_t / _cook_total * 100.0
		if _cook_t >= _cook_total:
			_finish()
	elif not _result.is_empty():
		_result_t += dt
		if _result_t > 2.6:
			close()


## Foods this station can make, in menu order.
func _menu() -> Array:
	var out: Array = []
	for id in Data.FOOD_ORDER:
		var f: Dictionary = Data.FOODS[id]
		if f["station"] != "hand" and Data.STATION_CAN[_station].has(f["station"]):
			out.append(id)
	return out


func _items_for(food_id: String) -> Array:
	var f: Dictionary = Data.FOODS[food_id]
	if f["fish"] == 0:
		return []
	var edible: Array = game.edible()
	if f["fish"] == 1:
		var chosen = _picks.get(food_id)
		if chosen != null and game.hold.has(chosen):
			return [chosen]
		return edible.slice(0, 1)
	return edible.slice(0, f["fish"])


func _rebuild() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_bar = null
	var titles := {"board": ["도마", "cutting_board", "잡은 물고기를 바로 회 떠 먹는다."],
		"burner": ["버너", "burner", "생선을 굽고 라면 물을 끓인다. 도마도 같이 쓴다."],
		"galley": ["주방", "galley", "냄비에 매운탕을 끓인다. 구이·회도 된다."]}
	var t: Array = titles.get(_station, ["요리", "galley", ""])
	var head := Style.header(t[0], t[1], t[2])
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_fullness_meter())
	_box.add_child(head)

	if not _result.is_empty():
		_box.add_child(_result_card())
		return
	if _cooking != "":
		var f: Dictionary = Data.FOODS[_cooking]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(Style.icon_rect(f["icon"], 72.0))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(Style.label("%s 만드는 중…" % f["name"], 26, Style.INK, 900))
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.custom_minimum_size = Vector2(0.0, 18.0)
		_bar.add_theme_stylebox_override("background", Style.box(Color(Style.INK, 0.15), Color.TRANSPARENT, 0, 9, 0.0))
		_bar.add_theme_stylebox_override("fill", Style.box(Style.CORAL, Color.TRANSPARENT, 0, 9, 0.0))
		col.add_child(_bar)
		row.add_child(col)
		_box.add_child(row)
		return

	for id in _menu():
		_box.add_child(_recipe_card(id))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(Style.keycap("E", 16))
	foot.add_child(Style.label("또는", 16, Style.INK_SOFT, 600))
	foot.add_child(Style.keycap("Esc", 16))
	foot.add_child(Style.label("닫기     먹은 물고기는 팔 수 없다", 16, Style.INK_SOFT, 700))
	_box.add_child(foot)


func _fullness_meter() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var stage: int = game.hunger_stage()
	var txt := "포만감 %d" % int(round(game.fullness))
	if stage > 0:
		txt += " · " + game.HUNGER_NAMES[stage]
	col.add_child(Style.label(txt, 18, Style.CORAL_DARK if stage > 0 else Style.INK_SOFT, 900))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.value = game.fullness
	bar.custom_minimum_size = Vector2(180.0, 14.0)
	bar.add_theme_stylebox_override("background", Style.box(Color(Style.INK, 0.15), Color.TRANSPARENT, 0, 7, 0.0))
	bar.add_theme_stylebox_override("fill", Style.box(Style.GOLD if stage == 0 else Style.CORAL, Color.TRANSPARENT, 0, 7, 0.0))
	col.add_child(bar)
	return col


func _recipe_card(id: String) -> Control:
	var f: Dictionary = Data.FOODS[id]
	var why: String = game.cook_block(id, _station)
	var items := _items_for(id)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.box(Color(1, 1, 1, 0.6 if why == "" else 0.35),
		Color(Style.INK, 0.18), 2, 14, 10.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var icon := Style.icon_rect(f["icon"], 64.0)
	if why != "":
		icon.modulate = Color(1, 1, 1, 0.45)
	h.add_child(icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	h.add_child(col)
	col.add_child(Style.label(f["name"], 24, Style.INK, 900))
	var gain: float = game.food_value(id, items) if (items.size() == f["fish"]) else 0.0
	var info := "포만감 +%d" % int(round(gain)) if gain > 0.0 else "포만감 +?"
	for b in f["buffs"]:
		info += "  ·  %s %d분" % [Data.BUFFS[b[0]]["name"], int(b[1] / 60.0)]
	if id == "sashimi":
		info += "  ·  ★3 이상이면 신선함"
	if f.has("snack"):
		info += "  ·  가방에 %d개" % game.snacks.get(f["snack"], 0)
	col.add_child(Style.label(info, 17, Style.INK_SOFT, 700))
	if why != "":
		col.add_child(Style.label(why, 17, Style.CORAL_DARK, 800))
	elif f["fish"] == 1:
		col.add_child(_fish_picker(id, items[0]))
	elif f["fish"] > 1:
		var names: Array = []
		for it in items:
			names.append("%s %dcm" % [it["name"], int(it["cm"])])
		col.add_child(Style.label("재료: " + ", ".join(names) + " (싼 것부터)", 16, Style.INK_SOFT, 700))
	var go := Button.new()
	var rare := _rare(items)
	go.text = ("정말? 시세 %s원" % _commas(_value(items))) if _confirm == id else "만들기"
	go.custom_minimum_size = Vector2(150.0, 52.0)
	go.disabled = why != ""
	var top := Style.CORAL if _confirm == id else Style.GOLD
	var edge := Style.CORAL_DARK if _confirm == id else Style.GOLD_DARK
	go.add_theme_stylebox_override("normal", Style.button_box(top, edge))
	go.add_theme_stylebox_override("hover", Style.button_box(top.lightened(0.15), edge))
	go.add_theme_stylebox_override("pressed", Style.button_box(edge, edge.darkened(0.3), true))
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func() -> void:
		if rare and _confirm != id:
			_confirm = id
			_rebuild()
			return
		_start(id))
	h.add_child(go)
	return card


func _fish_picker(id: String, current: Dictionary) -> Control:
	var opt := OptionButton.new()
	opt.add_theme_font_size_override("font_size", 17)
	var edible: Array = game.edible()
	for i in edible.size():
		var it: Dictionary = edible[i]
		var tag := ""
		if it.get("variant", "normal") != "normal":
			for v in Data.VARIANTS:
				if v[0] == it["variant"]:
					tag = v[1] + " "
		opt.add_item("%s%s %dcm  ·  시세 %s원" % [tag, it["name"], int(it["cm"]), _commas(game.sale_price(it))], i)
		if it == current:
			opt.select(i)
	opt.item_selected.connect(func(i: int) -> void:
		_picks[id] = edible[i]
		_confirm = ""
		_rebuild())
	return opt


func _rare(items: Array) -> bool:
	for it in items:
		if it.get("variant", "normal") in ["gold", "rainbow"] or game.sale_price(it) >= 2000:
			return true
	return false


func _value(items: Array) -> int:
	var v := 0
	for it in items:
		v += game.sale_price(it)
	return v


func _start(id: String) -> void:
	_confirm = ""
	var f: Dictionary = Data.FOODS[id]
	_cooking = id
	_cook_t = 0.0
	_cook_total = maxf(0.3, f["secs"])
	_picks["_items"] = _items_for(id)
	_rebuild()


func _finish() -> void:
	var items: Array = _picks.get("_items", [])
	_result = net.act("eat", [_cooking, items])
	_result["fish"] = items
	_cooking = ""
	_result_t = 0.0
	_rebuild()


func _result_card() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(Style.icon_rect(_result["icon"], 96.0))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Style.label("%s — 맛있다!" % _result["name"], 30, Style.INK, 900))
	col.add_child(Style.label("포만감 +%d" % int(round(_result["gain"])), 24, Style.SEA_DARK, 900))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	for b in _result["buffs"]:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", Style.box(Style.MINT, Color.TRANSPARENT, 0, 10, 6.0))
		chip.add_child(Style.label("%s · %s" % [Data.BUFFS[b]["name"], Data.BUFFS[b]["desc"]], 16, Color.WHITE, 900))
		chips.add_child(chip)
	col.add_child(chips)
	row.add_child(col)
	return row


func _commas(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
