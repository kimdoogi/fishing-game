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
var _orbit := 0.0


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Style.theme()
	add_child(_root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.06, 0.12, 0.35)
	_root.add_child(shade)

	var left := VBoxContainer.new()
	left.position = Vector2(90.0, 120.0)
	left.add_theme_constant_override("separation", 10)
	_root.add_child(left)
	var logo := Style.label("만선!", 120, Style.CREAM, 900)
	logo.add_theme_color_override("font_outline_color", Style.INK)
	logo.add_theme_constant_override("outline_size", 28)
	left.add_child(logo)
	var sub := Style.label("배 나온 아저씨들의 협동 낚시", 28, Style.GOLD, 900)
	sub.add_theme_color_override("font_outline_color", Style.INK)
	sub.add_theme_constant_override("outline_size", 12)
	left.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	left.add_child(gap)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	left.add_child(_menu)
	_note = Style.label("", 20, Style.CORAL, 800)
	_note.add_theme_color_override("font_outline_color", Style.INK)
	_note.add_theme_constant_override("outline_size", 8)
	left.add_child(_note)

	_side_panel = PanelContainer.new()
	_side_panel.add_theme_stylebox_override("panel", Style.paper(22.0))
	_side_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_side_panel.offset_left = -700.0
	_side_panel.offset_right = -90.0
	_side_panel.offset_top = -260.0
	_side_panel.offset_bottom = 260.0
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
	b.text = text if sub == "" else "%s\n%s" % [text, sub]
	b.custom_minimum_size = Vector2(420.0, 74.0 if sub == "" else 92.0)
	b.add_theme_font_size_override("font_size", 28 if sub == "" else 24)
	var top := Style.GOLD if primary else Color("#f0e6cc")
	var edge := Style.GOLD_DARK if primary else Color("#b9ad92")
	b.add_theme_stylebox_override("normal", Style.button_box(top, edge))
	b.add_theme_stylebox_override("hover", Style.button_box(top.lightened(0.12), edge))
	b.add_theme_stylebox_override("pressed", Style.button_box(edge, edge.darkened(0.3), true))
	b.add_theme_color_override("font_color", Style.INK)
	b.add_theme_color_override("font_hover_color", Style.INK)
	b.pressed.connect(on_press)
	return b


func _build_title() -> void:
	_clear(_menu)
	_side_panel.visible = false
	var last := SaveScript.latest()
	if last >= 0:
		_menu.add_child(_button("이어서 항해", _slot_line(last), true, func() -> void: _go_host(last)))
	_menu.add_child(_button("새 항해", "", last < 0, _show_slots))
	_menu.add_child(_button("친구 배 타기", "", false, _show_friends))
	_menu.add_child(_button("나가기", "", false, func() -> void: main.get_tree().quit()))


func _slot_line(i: int) -> String:
	var s := SaveScript.summary(i)
	if s.is_empty():
		return "빈 슬롯"
	var boat: String = "부두 낚시" if s["boat"] == "" else Data.BOATS.get(s["boat"], {}).get("name", s["boat"])
	var mins: int = int(s["play_secs"]) / 60
	return "슬롯 %d · %s원 · %s · 도감 %d종 · %d시간 %d분" % [i + 1, _commas(s["money"]), boat, s["species"], mins / 60, mins % 60]


func _show_slots() -> void:
	_confirm = -1
	_fill_slots()


func _fill_slots() -> void:
	_clear(_side)
	_side_panel.visible = true
	_side.add_child(Style.header("항해 일지", "dex", "방장 PC에 저장된다. 친구가 들어와도 일지는 내 것."))
	for i in SaveScript.SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := Style.label(_slot_line(i), 20, Style.INK, 800)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		if SaveScript.exists(i):
			var cont := Button.new()
			cont.text = "이어서"
			cont.custom_minimum_size = Vector2(110, 48)
			cont.pressed.connect(func() -> void: _go_host(i))
			row.add_child(cont)
			var wipe := Button.new()
			wipe.text = "정말 지울까?" if _confirm == i else "지우고 새로"
			wipe.custom_minimum_size = Vector2(150, 48)
			wipe.add_theme_stylebox_override("normal", Style.button_box(Style.CORAL, Style.CORAL_DARK))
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
			start.text = "여기서 시작"
			start.custom_minimum_size = Vector2(150, 48)
			start.add_theme_stylebox_override("normal", Style.button_box(Style.GOLD, Style.GOLD_DARK))
			start.pressed.connect(func() -> void: _go_host(i))
			row.add_child(start)
		_side.add_child(row)


func _show_friends() -> void:
	_clear(_side)
	_side_panel.visible = true
	_side.add_child(Style.header("친구 배 타기", "boat", "스팀 친구가 연 배에 올라탄다."))
	var steam: Node = main.steam
	if steam and steam.available:
		var list: Array = steam.friend_lobbies()
		if list.is_empty():
			_side.add_child(Style.label("지금 배를 띄운 친구가 없다. 친구가 \"새 항해\"를 시작하면 여기 뜬다.\n스팀 친구 목록에서 \"게임 참가\"를 눌러도 된다.", 19, Style.INK_SOFT, 700))
		for f in list:
			_side.add_child(_button("%s의 배" % f["name"], "", true, func() -> void: _go_join_steam(f["lobby"])))
		_side.add_child(_button("새로고침", "", false, _show_friends))
	else:
		_side.add_child(Style.label("스팀이 연결되지 않았다 (개발 모드). 같은 PC·같은 네트워크의 방장 주소로 접속한다.", 18, Style.INK_SOFT, 700))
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
	_note.text = "선원: " + ", ".join(who)
	_menu.add_child(_button("계속하기", "", true, close))
	var steam: Node = main.steam
	if net.is_host() and steam and steam.available:
		_menu.add_child(_button("친구 초대", "스팀 초대 창 (Shift+Tab)", false, func() -> void: steam.invite_dialog()))
	if net.is_host() and main.slot >= 0:
		_menu.add_child(_button("지금 저장", "슬롯 %d" % (main.slot + 1), false, func() -> void:
			_note.text = "저장했다!" if main.save_now() else "저장하지 못했다"))
	_menu.add_child(_button("메뉴로 나가기", "방장이 나가면 친구들도 항구로 돌아간다" if net.is_host() and net.player_count() > 1 else "", false,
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
