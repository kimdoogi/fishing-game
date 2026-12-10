extends CanvasLayer
## Title screen (이어서 항해 · 새 항해 · 친구 배 타기 · 나가기) and the in-game
## pause menu (Esc). The world runs behind it with a slow orbit camera.

const Style := preload("res://src/ui/style.gd")
const Data := preload("res://src/data.gd")
const SaveScript := preload("res://src/net/save.gd")

var main: Node
var is_open := false
var pause_open := false

var _root: Control
var _menu: VBoxContainer
var _side: VBoxContainer
var _side_panel: PanelContainer
var _note: Label
var _confirm := -1
var _cam: Camera3D
var _logo: Label
var _orbit := 0.0


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Style.theme()
	add_child(_root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.06, 0.12, 0.45)
	_root.add_child(shade)

	var left := VBoxContainer.new()
	left.position = Vector2(90.0, 120.0)
	left.add_theme_constant_override("separation", 10)
	_root.add_child(left)
	_logo = Style.title("만선!", 150, Style.GOLD, 36)
	_logo.rotation_degrees = -4.0
	left.add_child(_logo)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	left.add_child(gap)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	left.add_child(_menu)
	_note = Style.hud_title("", 24, Style.CREAM)
	left.add_child(_note)

	_side_panel = PanelContainer.new()
	_side_panel.add_theme_stylebox_override("panel", Style.paper(22.0))
	_side_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_side_panel.offset_left = -700.0
	_side_panel.offset_right = -90.0
	_side_panel.offset_top = -220.0
	_side_panel.offset_bottom = 220.0
	_side_panel.visible = false
	_root.add_child(_side_panel)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 10)
	_side_panel.add_child(_side)
	_root.visible = false


# --- Title --------------------------------------------------------------------

func open(reason := "") -> void:
	is_open = true
	pause_open = false
	_root.visible = true
	_note.text = reason
	_logo.text = "만선!"
	main.player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 55.0
		_cam.far = 6000.0
		main.add_child(_cam)
	_cam.make_current()
	_build_title()


func close() -> void:
	is_open = false
	pause_open = false
	_root.visible = false
	_side_panel.visible = false
	main.player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _cam:
		_cam.queue_free()
		_cam = null
	main.player.cam.make_current()


func _process(dt: float) -> void:
	if is_open and _cam:
		_orbit += dt * 0.04
		var c := Vector3(0.0, 0.0, 0.0)
		_cam.global_position = c + Vector3(sin(_orbit) * 70.0, 22.0, -cos(_orbit) * 70.0 + 10.0)
		_cam.look_at(Vector3(0.0, 3.0, 10.0))


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _button(text: String, sub: String, primary: bool, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text if sub == "" else "%s   %s" % [text, sub]
	b.custom_minimum_size = Vector2(400.0, 76.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 32)
	if primary:
		Style.paint_button(b, Style.GOLD, Style.GOLD_DARK)
	else:
		Style.paint_button(b, Style.CREAM, Color("#b9ad92"), Style.INK)
	b.pressed.connect(on_press)
	return b


func _build_title() -> void:
	_clear(_menu)
	_side_panel.visible = false
	var last := SaveScript.latest()
	if last >= 0:
		_menu.add_child(_button("이어하기", "", true, func() -> void: _go_host(last)))
	_menu.add_child(_button("새로 시작", "", last < 0, _show_slots))
	_menu.add_child(_button("친구 배 타기", "", false, _show_friends))
	_menu.add_child(_button("종료", "", false, func() -> void: main.get_tree().quit()))


## One save slot as a row of tags: money, boat, dex, play time.
func _slot_info(i: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Style.title("%d" % (i + 1), 40, Style.INK_SOFT))
	var s := SaveScript.summary(i)
	if s.is_empty():
		var e := Style.title("비어 있음", 24, Style.INK_SOFT)
		e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(e)
		return row
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var boat: String = "배 없음" if s["boat"] == "" else Data.BOATS.get(s["boat"], {}).get("name", s["boat"])
	col.add_child(Style.title(boat, 24, Style.INK))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 12)
	var mins: int = int(s["play_secs"]) / 60
	tags.add_child(Style.chip("coin", _commas(s["money"]), Style.GOLD_DARK, 17))
	tags.add_child(Style.chip("dex", "%d" % s["species"], Style.INK, 17))
	tags.add_child(Style.chip("", "%d:%02d" % [mins / 60, mins % 60], Style.INK_SOFT, 17))
	col.add_child(tags)
	return row


func _show_slots() -> void:
	_confirm = -1
	_fill_slots()


func _fill_slots() -> void:
	_clear(_side)
	_side_panel.visible = true
	_side.add_child(Style.header("항해 일지", "dex", "", Style.SEA))
	for i in SaveScript.SLOTS:
		var slot_panel := PanelContainer.new()
		slot_panel.add_theme_stylebox_override("panel", Style.slot(Style.SLOT, Style.OUTLINE, 10.0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		slot_panel.add_child(row)
		row.add_child(_slot_info(i))
		if SaveScript.exists(i):
			var cont := Button.new()
			cont.text = "이어하기"
			cont.custom_minimum_size = Vector2(130, 52)
			cont.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cont.pressed.connect(func() -> void: _go_host(i))
			row.add_child(cont)
			var wipe := Button.new()
			wipe.text = "정말?" if _confirm == i else "삭제"
			wipe.custom_minimum_size = Vector2(96, 52)
			wipe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			Style.paint_button(wipe, Style.CORAL, Style.CORAL_DARK)
			wipe.pressed.connect(func() -> void:
				if _confirm != i:
					_confirm = i
					_fill_slots()
					return
				SaveScript.remove(i)
				_go_host(i))
			row.add_child(wipe)
		else:
			var start := Button.new()
			start.text = "시작"
			start.custom_minimum_size = Vector2(130, 52)
			start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			Style.paint_button(start, Style.GOLD, Style.GOLD_DARK)
			start.pressed.connect(func() -> void: _go_host(i))
			row.add_child(start)
		_side.add_child(slot_panel)


func _show_friends() -> void:
	_clear(_side)
	_side_panel.visible = true
	_side.add_child(Style.header("친구 배 타기", "boat", "", Style.SEA))
	var steam: Node = main.steam
	if steam and steam.available:
		var list: Array = steam.friend_lobbies()
		if list.is_empty():
			_side.add_child(Style.label("배를 띄운 친구가 없다", 19, Style.INK_SOFT, 700))
		for f in list:
			_side.add_child(_button("%s의 배" % f["name"], "", true, func() -> void: _go_join_steam(f["lobby"])))
		_side.add_child(_button("새로고침", "", false, _show_friends))
	else:
		_side.add_child(Style.label("스팀 꺼짐 (개발용 직접 접속)", 18, Style.INK_SOFT, 800))
		var addr := LineEdit.new()
		addr.text = "127.0.0.1"
		addr.custom_minimum_size = Vector2(0, 52)
		addr.add_theme_font_size_override("font_size", 22)
		_side.add_child(addr)
		_side.add_child(_button("접속", "", true, func() -> void: _go_join_local(addr.text.strip_edges())))


func _go_host(slot: int) -> void:
	close()
	main.begin_host(slot)


func _go_join_steam(lobby: int) -> void:
	close()
	main.begin_join_steam(lobby)


func _go_join_local(addr: String) -> void:
	close()
	main.begin_join_local(addr)


# --- Pause (Esc in game) ----------------------------------------------------------

func open_pause() -> void:
	pause_open = true
	_root.visible = true
	_note.text = ""
	main.player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear(_menu)
	_side_panel.visible = false
	var net: Node = main.net
	var who: Array = net.peers.values().map(func(p): return p["name"])
	_note.text = "  ".join(who)
	_logo.text = "일시정지"
	_menu.add_child(_button("계속하기", "", true, close))
	var steam: Node = main.steam
	if net.is_host() and steam and steam.available:
		_menu.add_child(_button("친구 초대", "", false, func() -> void: steam.invite_dialog()))
	if net.is_host() and main.slot >= 0:
		_menu.add_child(_button("저장", "", false, func() -> void:
			_note.text = "저장 완료" if main.save_now() else "저장 실패"))
	_menu.add_child(_button("타이틀로", "", false,
		func() -> void: main.quit_to_title()))


func _input(event: InputEvent) -> void:
	if pause_open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _commas(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
