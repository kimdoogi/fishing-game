extends CanvasLayer
## Everything drawn over the 3D view during play: the wallet, the round minimap,
## key prompts, the zone title card, the cast gauge, the fight panel, the helm
## panel and the catch card.

const Data := preload("res://src/data.gd")
const Style := preload("res://src/ui/style.gd")
const MapView := preload("res://src/ui/map_view.gd")
const FishingScript := preload("res://src/fishing/fishing.gd")
const BoatScript := preload("res://src/boat/boat.gd")

const GREEN := Color("#3dcf92")
const AMBER := Color("#f5b82e")
const RED := Color("#ea5a43")
const GOLD_LIT := Color("#ffd24a")
const INK := Color("#1b2a3d")
const CREAM := Color("#fff6df")

var game: Node
var player: Node3D
var boat: Node3D
var fishing: Node3D
var thumbs: Node
var hint_text := ""
var message_text := ""
var peek_open := false

var _money: Label
var _full_label: Label
var _full_bar: ProgressBar
var _full_fill: StyleBoxFlat
var _snack_label: Label
var _buff_row: HBoxContainer
var _buff_key := "~"
var _vignette: ColorRect
var _feed: VBoxContainer
var _hold: Label
var _prompt: HBoxContainer
var _prompt_text := "~"
var _toast: PanelContainer
var _toast_label: Label
var _place: Label
var _status: Label
var _mini: Control
var _bite: Label
var _overlay: Control
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_t := 0.0
var _zone := ""
var _card: PanelContainer
var _card_pic: TextureRect
var _card_badge: Label
var _card_title: Label
var _card_stars: HBoxContainer
var _card_price: Label
var _card_desc: Label
var _t := 0.0
var _hold_panel: PanelContainer
var _hold_list: VBoxContainer
var _hold_title: Label
var _hold_total: Label
var _hold_key := "~"


func _ready() -> void:
	_overlay = Overlay.new()
	_overlay.hud = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_build_wallet()
	_build_minimap()
	_build_prompt()
	_build_banner()
	_build_card()
	_build_keys()
	_build_hold_panel()


func _build_wallet() -> void:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", Style.glass(10.0))
	pill.position = Vector2(22.0, 20.0)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	pill.add_child(row)
	row.add_child(Style.icon_rect("coin", 40.0))
	_money = Style.hud_label("0", 28, Style.GOLD, 900)
	row.add_child(_money)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14.0, 0.0)
	row.add_child(gap)
	row.add_child(Style.icon_rect("cooler", 40.0))
	_hold = Style.hud_label("0/8", 26, Color.WHITE, 900)
	row.add_child(_hold)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(14.0, 0.0)
	row.add_child(gap2)
	# Fullness: a rice bowl and a bar that turns red as hunger sets in.
	row.add_child(Style.icon_rect("rice", 38.0))
	var fcol := VBoxContainer.new()
	fcol.add_theme_constant_override("separation", 0)
	fcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(fcol)
	_full_label = Style.hud_label("포만감", 14, Color(1, 1, 1, 0.85), 800)
	fcol.add_child(_full_label)
	_full_bar = ProgressBar.new()
	_full_bar.show_percentage = false
	_full_bar.custom_minimum_size = Vector2(110.0, 12.0)
	_full_bar.add_theme_stylebox_override("background", Style.box(Color(1, 1, 1, 0.18), Color.TRANSPARENT, 0, 6, 0.0))
	_full_fill = Style.box(Style.GOLD, Color.TRANSPARENT, 0, 6, 0.0)
	_full_bar.add_theme_stylebox_override("fill", _full_fill)
	fcol.add_child(_full_bar)
	row.add_child(Style.icon_rect("kimbap", 34.0))
	_snack_label = Style.hud_label("1", 22, Color.WHITE, 900)
	row.add_child(_snack_label)
	# Active buffs under the wallet.
	_buff_row = HBoxContainer.new()
	_buff_row.position = Vector2(24.0, 84.0)
	_buff_row.add_theme_constant_override("separation", 6)
	_buff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_buff_row)
	# Hunger vignette.
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.22, 0.72, length(d * vec2(1.0, 0.8)));
	COLOR = vec4(0.12, 0.02, 0.0, v * strength);
}"""
	vm.shader = sh
	_vignette.material = vm
	add_child(_vignette)
	move_child(_vignette, 0)


func _build_minimap() -> void:
	# A circular window: the panel's round shape masks the chart drawn inside it.
	var mask := Panel.new()
	mask.add_theme_stylebox_override("panel", Style.box(Color.WHITE, Color.TRANSPARENT, 0, 120, 0.0))
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mask.offset_left = -262.0
	mask.offset_right = -22.0
	mask.offset_top = 18.0
	mask.offset_bottom = 258.0
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mask)
	_mini = MapView.new()
	_mini.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mini.mpp = 1.7
	_mini.follow = true
	_mini.labels = false
	_mini.round_frame = true
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(_mini)
	_place = _corner_label(22, 262.0, 292.0, Color.WHITE, 900)
	_status = _corner_label(17, 292.0, 316.0, Color(1, 1, 1, 0.85), 700)


func _corner_label(fs: int, top: float, bottom: float, color: Color, weight: int) -> Label:
	var l := Style.hud_label("", fs, color, weight)
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.offset_left = -262.0
	l.offset_right = -22.0
	l.offset_top = top
	l.offset_bottom = bottom
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l


func _build_prompt() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	holder.offset_left = -700.0
	holder.offset_right = 700.0
	holder.offset_top = -96.0
	holder.offset_bottom = -40.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_prompt = HBoxContainer.new()
	_prompt.add_theme_constant_override("separation", 10)
	_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_child(_prompt)

	var top := CenterContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -700.0
	top.offset_right = 700.0
	top.offset_top = 170.0
	top.offset_bottom = 220.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", Style.glass(12.0))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_toast)
	_toast_label = Style.hud_label("", 24, CREAM, 800)
	_toast.add_child(_toast_label)

	_bite = Style.hud_label("!", 130, AMBER, 900)
	_bite.set_anchors_preset(Control.PRESET_CENTER)
	_bite.offset_left = -100.0
	_bite.offset_right = 100.0
	_bite.offset_top = -320.0
	_bite.offset_bottom = -130.0
	_bite.pivot_offset = Vector2(100.0, 95.0)
	_bite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_bite)


func _build_banner() -> void:
	_banner = VBoxContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -600.0
	_banner.offset_right = 600.0
	_banner.offset_top = 78.0
	_banner.offset_bottom = 170.0
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner_title = Style.hud_label("", 60, CREAM, 900)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_title)
	_banner_sub = Style.hud_label("", 22, Color(1, 1, 1, 0.9), 700)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_sub)
	_banner.modulate.a = 0.0


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Style.paper(20.0))
	_card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_card.offset_left = -440.0
	_card.offset_right = -40.0
	_card.offset_top = -120.0
	_card.offset_bottom = 330.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_card.add_child(col)
	_card_badge = Style.label("", 20, Style.CORAL, 900)
	col.add_child(_card_badge)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.box(Color("#cfe9f2"), Style.INK, 3, 14, 6.0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(frame)
	_card_pic = TextureRect.new()
	_card_pic.custom_minimum_size = Vector2(340.0, 170.0)
	_card_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_card_pic)
	_card_title = Style.label("", 36, Style.INK, 900)
	col.add_child(_card_title)
	_card_stars = HBoxContainer.new()
	_card_stars.add_theme_constant_override("separation", 2)
	col.add_child(_card_stars)
	_card_price = Style.label("", 22, Style.GOLD_DARK, 900)
	col.add_child(_card_price)
	_card_desc = Style.label("", 17, Style.INK_SOFT, 600)
	_card_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_desc.custom_minimum_size = Vector2(340.0, 0.0)
	col.add_child(_card_desc)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 8)
	keys.add_child(Style.keycap("E", 16))
	keys.add_child(Style.label("어창에 넣기   ", 17, Style.INK, 800))
	keys.add_child(Style.keycap("우클릭", 16))
	keys.add_child(Style.label("놓아주기", 17, Style.INK, 800))
	col.add_child(keys)
	_card.visible = false


func _build_keys() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	row.offset_left = 22.0
	row.offset_top = -52.0
	row.offset_bottom = -20.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for pair in [["M", "해도"], ["Tab", "도감"], ["Q", "낚싯대"]]:
		row.add_child(Style.keycap(pair[0], 16))
		row.add_child(Style.hud_label(pair[1] + "   ", 17, Color(1, 1, 1, 0.85), 700))


## The list beside the live-well while you lean over it.
func _build_hold_panel() -> void:
	_hold_panel = PanelContainer.new()
	_hold_panel.add_theme_stylebox_override("panel", Style.paper(18.0))
	_hold_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_hold_panel.offset_left = -470.0
	_hold_panel.offset_right = -36.0
	_hold_panel.offset_top = -300.0
	_hold_panel.offset_bottom = 300.0
	_hold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hold_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_hold_panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(Style.icon_rect("cooler", 48.0))
	_hold_title = Style.label("어창", 30, Style.INK, 900)
	head.add_child(_hold_title)
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400.0, 440.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(scroll)
	_hold_list = VBoxContainer.new()
	_hold_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_hold_list)
	_hold_total = Style.label("", 24, Style.GOLD_DARK, 900)
	col.add_child(_hold_total)
	_hold_panel.visible = false


func _fill_hold() -> void:
	var key := str(game.hold.size()) + "|" + str(game.hold_value())
	if key == _hold_key:
		return
	_hold_key = key
	for c in _hold_list.get_children():
		c.queue_free()
	_hold_title.text = "어창  %d / %d" % [game.hold.size(), game.hold_capacity()]
	if game.hold.is_empty():
		_hold_list.add_child(Style.label("텅 비었다. 물고기가 한 마리도 없다.", 19, Style.INK_SOFT, 700))
	for it in game.hold:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var pic := TextureRect.new()
		pic.texture = thumbs.texture(it["id"]) if thumbs else null
		pic.custom_minimum_size = Vector2(76.0, 38.0)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_variant_tint(pic, it.get("variant", "normal"))
		row.add_child(pic)
		var vname: String = Data.variant(it.get("variant", "normal"))[1]
		var nm := Style.label(("%s %s" % [vname, it["name"]]).strip_edges(), 19, Style.INK, 900)
		nm.custom_minimum_size = Vector2(170.0, 0.0)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nm)
		var cm := Style.label("%dcm" % int(it["cm"]), 17, Style.INK_SOFT, 800)
		cm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cm)
		var pr := Style.label(_commas(game.sale_price(it)) + "원", 18, Style.GOLD_DARK, 900)
		pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pr)
		_hold_list.add_child(row)
	_hold_total.text = "모두 팔면 약 %s원" % _commas(game.hold_value())


static func _variant_tint(r: CanvasItem, variant: String) -> void:
	if variant == "gold":
		r.modulate = Color(1.3, 1.05, 0.45)
	elif variant == "rainbow":
		r.modulate = Color(1.2, 0.85, 1.3)


func set_overlay_open(open: bool) -> void:
	visible = not open


## Shows "산호 여울" across the top for a few seconds when the zone changes.
func _zone_banner(zone: String) -> void:
	if zone == _zone:
		return
	var first := _zone == ""
	_zone = zone
	if first:
		return
	_banner_title.text = Data.ZONES[zone]["name"]
	_banner_sub.text = Data.ZONES[zone].get("desc", "")
	_banner_t = 4.0


## Crew news down the left side ("○○ 님이 참돔 60cm를 낚았다!"), newest at the bottom.
func feed(text: String) -> void:
	if _feed == null:
		_feed = VBoxContainer.new()
		_feed.position = Vector2(22.0, 300.0)
		_feed.add_theme_constant_override("separation", 6)
		_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_feed)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", Style.glass(8.0))
	pill.add_child(Style.hud_label(text, 18, Color.WHITE, 800))
	_feed.add_child(pill)
	while _feed.get_child_count() > 5:
		_feed.get_child(0).queue_free()
		_feed.remove_child(_feed.get_child(0))
	var tw := pill.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(pill, "modulate:a", 0.0, 0.8)
	tw.tween_callback(pill.queue_free)


## Close the eyes for a moment (bunk nap): fade to black and back.
func flash_black() -> void:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 1.0, 0.5)
	tw.tween_interval(0.6)
	tw.tween_property(r, "color:a", 0.0, 0.8)
	tw.tween_callback(r.queue_free)


func _update_hunger() -> void:
	var stage: int = game.hunger_stage()
	_full_bar.value = game.fullness
	_full_fill.bg_color = Style.GOLD if stage == 0 else (Color("#ff9a3c") if stage == 1 else RED)
	_full_label.text = "포만감 %d" % int(round(game.fullness)) if stage == 0 else game.HUNGER_NAMES[stage]
	_full_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85) if stage == 0 else Color("#ffb08a"))
	_snack_label.text = str(game.snacks.get("kimbap", 0))
	var want: float = [0.0, 0.0, 0.75, 0.95][stage]
	var pulse := 0.85 + 0.15 * sin(_t * 2.4)
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", want * pulse)
	var key := ",".join(game.buffs.keys())
	if key != _buff_key:
		_buff_key = key
		for c in _buff_row.get_children():
			c.queue_free()
		for b in game.buffs.keys():
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", Style.glass(6.0))
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 4)
			h.add_child(Style.icon_rect(Data.BUFFS[b]["icon"], 24.0))
			h.add_child(Style.hud_label(Data.BUFFS[b]["name"], 16, Style.MINT, 900))
			chip.add_child(h)
			_buff_row.add_child(chip)


func _process(dt: float) -> void:
	_t += dt
	_money.text = _commas(game.money)
	_update_hunger()
	_hold.text = "%d/%d" % [game.hold.size(), game.hold_capacity()]
	_hold.add_theme_color_override("font_color", RED if game.hold.size() >= game.hold_capacity() else Color.WHITE)
	if hint_text != _prompt_text:
		_prompt_text = hint_text
		Style.prompt_into(_prompt, hint_text, 22)
	_toast.visible = message_text != ""
	_toast_label.text = message_text
	_mini.boat = boat
	_mini.player = player
	_mini.game = game

	var zone: String = Data.zone_at(player.global_position)
	_place.text = Data.ZONES[zone]["name"]
	_zone_banner(zone)
	_banner_t = maxf(0.0, _banner_t - dt)
	_banner.modulate.a = clampf(minf(_banner_t, 4.0 - _banner_t) * 1.5, 0.0, 1.0)
	var st := ""
	if player.aboard and boat.rowing:
		st = "나룻배"
	elif player.aboard:
		if boat.engine == BoatScript.EngineState.STARTING:
			st = "시동 거는 중…"
		elif boat.running():
			st = "%s · %.1f노트" % [boat.gear_name(), boat.knots()]
		else:
			st = "엔진 꺼짐"
	if player.aboard and boat.has_boat():
		if boat.rowing:
			st += "  ·  체력 %.1f/%.0f분" % [game.stamina, game.stamina_max()]
		else:
			st += "  ·  연료 %.1f/%.0f분" % [game.fuel, game.fuel_max()]
	_status.text = st
	_hold_panel.visible = peek_open
	if peek_open:
		_fill_hold()
	else:
		_hold_key = "~"

	_bite.visible = fishing.state == FishingScript.State.BITE
	_bite.modulate.a = 0.6 + 0.4 * absf(sin(_t * 14.0))
	_bite.scale = Vector2.ONE * (1.0 + 0.1 * sin(_t * 14.0))

	var landed: bool = fishing.state == FishingScript.State.LANDED and not fishing.catch_info.is_empty()
	if landed and not _card.visible:
		_fill_card(fishing.catch_info)
	_card.visible = landed
	_overlay.queue_redraw()


func _fill_card(c: Dictionary) -> void:
	var vname: String = Data.variant(c.get("variant", "normal"))[1]
	var badge := "NEW! 도감 등록" if c["new"] else ("최고 기록 갱신!" if c["record"] else "낚았다!")
	if c.get("new_variant", false):
		badge = "%s 변종 첫 포획!" % vname
	if c.get("prize", 0) > 0:
		badge += "  도감 보상 +%s원" % _commas(c["prize"])
	_card_badge.text = badge
	_card_title.text = ("%s %s  %dcm" % [vname, c["name"], int(c["cm"])]).strip_edges()
	var f: Dictionary = Data.FISH[0]
	for x in Data.FISH:
		if x["name"] == c["name"]:
			f = x
	_card_pic.texture = thumbs.texture(f["id"]) if thumbs else null
	_card_pic.modulate = Color.WHITE
	_variant_tint(_card_pic, c.get("variant", "normal"))
	for s in _card_stars.get_children():
		s.queue_free()
	var stars := Data.stars(f)
	for i in 5:
		var star := Style.icon_rect("star", 26.0)
		if i >= stars:
			star.modulate = Color(0, 0, 0, 0.18)
		_card_stars.add_child(star)
	_card_price.text = "시장가 약 %s원" % _commas(c["price"])
	_card_desc.text = c["desc"]


static func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Custom-drawn gauges: crosshair and cast power, fight panel, helm panel.
class Overlay extends Control:
	var hud
	var _compass_back := Style.box(Style.GLASS, Color(Style.CREAM, 0.35), 1, 10, 0.0)

	func _text(at: Vector2, text: String, fs: int, color: Color, center := false, weight := 800) -> void:
		var font := Style.font(weight)
		var p := at
		if center:
			p.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.02, 0.05, 0.1, 0.85))
		draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	func _bar(r: Rect2, frac: float, col: Color) -> void:
		draw_style_box(Style.box(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.25), 2, int(r.size.y * 0.5), 0.0), r)
		if frac > 0.0:
			var w := maxf(r.size.y, r.size.x * clampf(frac, 0.0, 1.0))
			draw_style_box(Style.box(col, Color.TRANSPARENT, 0, int(r.size.y * 0.5), 0.0), Rect2(r.position, Vector2(w, r.size.y)))

	func _draw() -> void:
		var f = hud.fishing
		var c := size * 0.5
		var camera := get_viewport().get_camera_3d()
		if camera:
			var forward := -camera.global_transform.basis.z
			_draw_compass(fposmod(rad_to_deg(atan2(forward.x, -forward.z)), 360.0))
		# Crosshair: a small ring and dot.
		draw_circle(c, 2.5, Color(1, 1, 1, 0.9))
		draw_arc(c, 7.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 1.5, true)
		if f.state == FishingScript.State.CHARGING:
			var col: Color = GREEN if f.cast_ok else RED
			draw_arc(c, 34.0, 0.0, TAU, 64, Color(0, 0, 0, 0.35), 9.0, true)
			draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU * f.charge, 64, col, 7.0, true)
			_text(c + Vector2(0, 66.0), "%dm" % int(f.cast_dist), 22, col, true, 900)
		if f.state == FishingScript.State.FIGHT:
			_draw_fight(f)
		if hud.player.at_helm:
			_draw_helm(hud.boat)

	func _draw_compass(bearing: float) -> void:
		var middle := size.x * 0.5
		var half_width := minf(size.x * 0.2, 300.0)
		var pixels_per_degree := (half_width - 22.0) / 60.0
		draw_style_box(_compass_back, Rect2(middle - half_width, 12, half_width * 2.0, 39))
		# Use continuous angles for placement, wrapped angles for the printed scale.
		for tick in range(ceili((bearing - 60.0) / 5.0), floori((bearing + 60.0) / 5.0) + 1):
			var degrees := posmod(tick * 5, 360)
			var x := middle + (tick * 5.0 - bearing) * pixels_per_degree
			var major := degrees % 15 == 0
			draw_line(Vector2(x, 48.0), Vector2(x, 39.0 if major else 44.0), CREAM, 2.0 if major else 1.0)
			if major:
				var is_point := degrees % 45 == 0
				var label := str(MapView.COMPASS_POINTS[floori(degrees / 45.0)]) if is_point else str(degrees)
				_text(Vector2(x, 34.0), label, 19 if is_point else 15, AMBER if degrees == 0 else CREAM, true)
		draw_colored_polygon(PackedVector2Array([Vector2(middle, 45), Vector2(middle - 5, 53), Vector2(middle + 5, 53)]), AMBER)
		var nearest := posmod(roundi(bearing / 45.0), 8)
		_text(Vector2(middle, 74.0), "%s  %03d°" % [MapView.COMPASS_POINTS[nearest], posmod(roundi(bearing), 360)], 20, CREAM, true, 900)

	func _draw_fight(f) -> void:
		var w := 600.0
		var r := Rect2(Vector2((size.x - w) * 0.5, 96.0), Vector2(w, 168.0))
		draw_style_box(Style.glass(0.0), r)
		var x0 := r.position.x + 28.0
		var bw := w - 56.0
		var y := r.position.y + 40.0
		var tired: bool = f.stamina <= 0.0
		_text(Vector2(r.position.x + w * 0.5, y), "걸렸다! — %s" % f.heft, 26, Color.WHITE, true, 900)
		_text(Vector2(r.position.x + w - 70.0, y), "%dm" % int(f.dist), 20, Color(1, 1, 1, 0.75), false, 800)
		# Tension, with the safe band marked.
		y += 18.0
		var tr := Rect2(x0, y, bw, 26.0)
		draw_style_box(Style.box(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.25), 2, 13, 0.0), tr)
		var g0 := x0 + bw * FishingScript.GREEN_LO
		var g1 := x0 + bw * FishingScript.GREEN_HI
		draw_style_box(Style.box(Color(GREEN, 0.45), Color.TRANSPARENT, 0, 8, 0.0), Rect2(g0, y + 4.0, g1 - g0, 18.0))
		draw_style_box(Style.box(Color(RED, 0.55), Color.TRANSPARENT, 0, 8, 0.0), Rect2(x0 + bw * 0.92, y + 4.0, bw * 0.08 - 4.0, 18.0))
		var tc: Color = GREEN
		if f.tension > FishingScript.GREEN_HI:
			tc = RED if f.tension > 0.92 else AMBER
		elif f.tension < FishingScript.GREEN_LO:
			tc = Color(0.65, 0.8, 0.95)
		var tx := x0 + bw * clampf(f.tension, 0.0, 1.0)
		var wobble := (sin(Time.get_ticks_msec() * 0.06) * 3.0) if f.tension > 0.88 else 0.0
		draw_style_box(Style.box(tc, Color.WHITE, 3, 6, 0.0), Rect2(tx - 7.0 + wobble, y - 7.0, 14.0, 40.0))
		_text(Vector2(x0, y - 10.0), "장력", 16, Color(1, 1, 1, 0.8), false, 800)
		# The fish's strength.
		y += 44.0
		_bar(Rect2(x0 + 34.0, y, bw - 34.0, 14.0), f.stamina, Color("#ff9a3c"))
		var fish_icon := Style.icon("fish_school")
		if fish_icon:
			draw_texture_rect(fish_icon, Rect2(x0 - 4.0, y - 10.0, 34.0, 34.0), false)
		# Short status line under the bars.
		y += 46.0
		var line: String = "지쳤다! 끌어올려라" if tired else ("%s쪽으로 달린다!" % ("오른" if f.pull_dir > 0 else "왼"))
		if f.tension > 0.88:
			line = "줄이 끊어진다!"
		_text(Vector2(r.position.x + w * 0.5, y), line, 22, RED if f.tension > 0.88 else (GREEN if tired else (AMBER if f.dashing else Color.WHITE)), true, 900)
		_draw_rhythm(f, tired)
		# Big chevrons on the side the fish is running to.
		if not tired:
			var side := 1.0 if f.pull_dir > 0 else -1.0
			var a := (0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.008))) if f.dashing else 0.5
			for k in 3:
				var ax := size.x * 0.5 + side * (300.0 + k * 34.0)
				var ay := size.y * 0.5
				var s := 30.0
				var pts := PackedVector2Array([Vector2(ax + side * s, ay), Vector2(ax - side * s * 0.2, ay - s), Vector2(ax - side * s * 0.2, ay + s)])
				draw_colored_polygon(pts, Color(AMBER, a * (1.0 - k * 0.25)))

	## One keycap: cream cap with an ink rim and a darker base; lit caps glow gold.
	func _key(r: Rect2, letter: String, lit: bool, hot: float, fs := 40, tint := Color.TRANSPARENT) -> void:
		var top := Color("#fff6df")
		if lit:
			top = GOLD_LIT
		if tint.a > 0.0:
			top = tint
		var lift := 6.0 * (1.0 - hot)
		draw_style_box(Style.box(Color("#1b2a3d"), Color.TRANSPARENT, 0, 12, 0.0), Rect2(r.position + Vector2(0, 6), r.size))
		var cap := Rect2(r.position + Vector2(0, 6.0 - lift), r.size)
		draw_style_box(Style.box(top, Color("#1b2a3d"), 4, 12, 0.0), cap)
		_text(cap.get_center() + Vector2(0, fs * 0.36), letter, fs, Color("#1b2a3d"), true, 900)

	## The rhythm lane under the crosshair: AAAAA / DDDDD to mash against the run,
	## and S held to reel ("꾸욱"); one big S when the fish is spent.
	func _draw_rhythm(f, tired: bool) -> void:
		var t := Time.get_ticks_msec() * 0.001
		var cx := size.x * 0.5
		var cy := size.y * 0.5 + 150.0
		if f.tension > 0.88:
			# Let go before the line snaps.
			draw_style_box(Style.glass(0.0), Rect2(cx - 190.0, cy - 64.0, 380.0, 180.0))
			var blink := 0.6 + 0.4 * absf(sin(t * 12.0))
			_key(Rect2(cx - 48.0, cy - 40.0, 96.0, 84.0), "S", false, 0.0, 52, Color(RED, blink))
			_text(Vector2(cx, cy + 86.0), "떼!  줄이 끊어진다", 30, RED, true, 900)
			return
		if tired:
			draw_style_box(Style.glass(0.0), Rect2(cx - 200.0, cy - 110.0, 400.0, 250.0))
			var size_k := 1.0 + 0.06 * sin(t * 8.0)
			var kw := 120.0 * size_k
			_key(Rect2(cx - kw * 0.5, cy - 50.0, kw, 100.0), "S", f.reeling, 1.0 if f.reeling else 0.0, 64)
			_text(Vector2(cx, cy + 96.0), "꾸~욱!  끌어올려라", 32, GREEN, true, 900)
			# How far it still is: a ring around the cap fills as it comes in.
			var frac: float = clampf(1.0 - f.dist / maxf(f.cast_dist, 8.0), 0.0, 1.0)
			draw_arc(Vector2(cx, cy + 3.0), 92.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 48, GREEN, 8.0, true)
			return
		# Five caps of the key to mash; they light up as you tap and refill.
		var letter: String = "A" if f.pull_dir > 0 else "D"
		var n := 5
		var kw2 := 74.0
		var gap := 14.0
		var total := n * kw2 + (n - 1) * gap
		var x := cx - total * 0.5
		draw_style_box(Style.glass(0.0), Rect2(x - 30.0, cy - 96.0, total + 190.0, 196.0))
		var lit: int = f.combo % n
		var full: bool = f.combo > 0 and lit == 0
		var shake: float = (sin(t * 40.0) * 3.0) if f.dashing else 0.0
		for i in n:
			var on: bool = full or i < lit
			var hot: float = 1.0 if (on and f.tap_t < 0.12 and i == (lit - 1 if lit > 0 else n - 1)) else 0.0
			var tint: Color = Color(RED, 0.9) if f.miss_t > 0.0 else Color.TRANSPARENT
			_key(Rect2(x + i * (kw2 + gap) + shake, cy - 34.0, kw2, 72.0), letter, on, hot, 40, tint)
		var arrow := "◀ " if letter == "A" else ""
		var arrow2 := " ▶" if letter == "D" else ""
		var hype: String = ("  ×%d" % f.combo) if f.combo >= 5 else ""
		_text(Vector2(cx, cy - 54.0), "%s%s 연타!%s%s" % [arrow, letter, hype, arrow2], 30, AMBER if f.dashing else Color.WHITE, true, 900)
		# Reel hint to the side: S held = 꾸욱.
		var sx := cx + total * 0.5 + 60.0
		_key(Rect2(sx, cy - 30.0, 64.0, 60.0), "S", f.reeling, 1.0 if f.reeling else 0.0, 34)
		_text(Vector2(sx + 32.0, cy + 62.0), "꾸욱 = 감기", 18, Color(1, 1, 1, 0.85), true, 800)

	func _draw_oars(b) -> void:
		var g = hud.game
		var r := Rect2(Vector2(size.x - 420.0, size.y - 220.0), Vector2(390.0, 182.0))
		draw_style_box(Style.glass(0.0), r)
		var x := r.position.x + 22.0
		var y := r.position.y + 42.0
		_text(Vector2(x, y), "노 젓는 중", 24, Color.WHITE, false, 900)
		_text(Vector2(x + 200.0, y), "%.1f 노트" % absf(b.knots()), 22, Color(1, 1, 1, 0.85), false, 800)
		y += 22.0
		var frac: float = g.stamina / maxf(g.stamina_max(), 0.01)
		_bar(Rect2(x, y, r.size.x - 44.0, 16.0), frac, GREEN if frac > 0.3 else (AMBER if frac > 0.1 else RED))
		y += 40.0
		_text(Vector2(x, y), "체력 %.1f / %.0f분  (쉬면 회복)" % [g.stamina, g.stamina_max()], 18, Color(1, 1, 1, 0.85), false, 700)
		y += 36.0
		_text(Vector2(x, y), "W/S 노 젓기 (누르고 있기)   A/D 방향   E 놓기", 16, Color(1, 1, 1, 0.75), false, 700)

	func _draw_helm(b) -> void:
		if b.rowing:
			_draw_oars(b)
			return
		var g = hud.game
		var r := Rect2(Vector2(size.x - 420.0, size.y - 300.0), Vector2(390.0, 262.0))
		draw_style_box(Style.glass(0.0), r)
		var ff: float = g.fuel / maxf(g.fuel_max(), 0.01)
		_bar(Rect2(r.position.x + 22.0, r.end.y - 26.0, r.size.x - 120.0, 12.0), ff, GREEN if ff > 0.3 else (AMBER if ff > 0.12 else RED))
		_text(Vector2(r.end.x - 92.0, r.end.y - 14.0), "%.1f분" % g.fuel, 16, Color(1, 1, 1, 0.85), false, 800)
		var x := r.position.x + 22.0
		var y := r.position.y + 42.0
		var helm_icon := Style.icon("helm")
		if helm_icon:
			draw_texture_rect(helm_icon, Rect2(x - 4.0, y - 32.0, 40.0, 40.0), false)
		var lamp: Color = RED
		var eng := "엔진 꺼짐"
		if b.engine == BoatScript.EngineState.STARTING:
			lamp = AMBER
			eng = "부르릉… 시동 중"
		elif b.running():
			lamp = GREEN
			eng = "엔진 가동"
		_text(Vector2(x + 44.0, y), eng, 24, Color.WHITE, false, 900)
		draw_circle(Vector2(r.end.x - 34.0, y - 9.0), 11.0, lamp)
		draw_arc(Vector2(r.end.x - 34.0, y - 9.0), 11.0, 0.0, TAU, 24, Color(1, 1, 1, 0.6), 2.0, true)
		# Gear telegraph.
		y += 20.0
		var names: Array = BoatScript.GEAR_NAMES
		var cw := (r.size.x - 44.0) / names.size()
		var fnt := Style.font(900)
		for i in names.size():
			var cell := Rect2(x + i * cw, y, cw - 6.0, 40.0)
			var on: bool = (i - 1) == b.gear
			draw_style_box(Style.box(Style.GOLD if on else Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.2), 0 if on else 1, 9, 0.0), cell)
			var tw := fnt.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(fnt, cell.position + Vector2((cell.size.x - tw) * 0.5, 27.0), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
				INK if on else Color(1, 1, 1, 0.75))
		y += 84.0
		_text(Vector2(x, y), "%.1f" % b.knots(), 46, Color.WHITE, false, 900)
		_text(Vector2(x + 104.0, y), "노트", 20, Color(1, 1, 1, 0.7), false, 800)
		_text(Vector2(x + 190.0, y - 4.0), "방위 %03d°" % int(b.heading()), 24, Color(1, 1, 1, 0.9), false, 800)
		# Rudder.
		y += 18.0
		var rw := r.size.x - 44.0
		draw_style_box(Style.box(Color(0, 0, 0, 0.45), Color.TRANSPARENT, 0, 5, 0.0), Rect2(x, y, rw, 10.0))
		draw_rect(Rect2(x + rw * 0.5 - 1.0, y - 4.0, 2.0, 18.0), Color(1, 1, 1, 0.5))
		draw_style_box(Style.box(Style.GOLD, Color.TRANSPARENT, 0, 5, 0.0), Rect2(x + rw * (0.5 + 0.5 * b.rudder) - 7.0, y - 5.0, 14.0, 20.0))
		# Key help as keycap chips.
		y += 36.0
		var kx := x
		for k in [["R", "시동"], ["W/S", "기어"], ["A/D", "키"], ["E", "놓기"]]:
			var kw := fnt.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 14.0
			var kr := Rect2(kx, y - 17.0, kw, 25.0)
			var ks := Style.box(Style.CREAM, INK, 0, 5, 0.0)
			ks.border_width_bottom = 3
			draw_style_box(ks, kr)
			draw_string(fnt, kr.position + Vector2(7.0, 18.0), k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
			var lw := Style.font(700).get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			_text(Vector2(kx + kw + 5.0, y + 1.0), k[1], 15, Color(1, 1, 1, 0.85), false, 700)
			kx += kw + lw + 18.0
		if not b.running() and b.gear == 0 and absf(b.speed) < 0.2:
			_text(Vector2(r.position.x + r.size.x * 0.5, r.position.y - 16.0), "R을 눌러 시동부터 걸자", 22, AMBER, true, 900)
