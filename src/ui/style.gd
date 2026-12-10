extends RefCounted
## The game's one visual language for UI, drawn like painted signboards on a
## fishing harbour: chunky dark outlines, hard drop shadows (no soft glow),
## a heavy display face (검은고딕) for titles, numbers, buttons and keys, and
## Noto Sans only for small body text. Menus are cream boards with a coloured
## title plate; the in-play HUD is dark navy plates. Gold is money, coral is
## danger, mint is good news.

const INK := Color("#1b2a3d")
const INK_SOFT := Color("#56657a")
const OUTLINE := Color("#13213a")
const PAPER := Color("#f6ead0")
const PAPER_DARK := Color("#e6d3a8")
const SLOT := Color("#fffaf0")
const GOLD := Color("#f5b82e")
const GOLD_DARK := Color("#b9801a")
const CORAL := Color("#ea5a43")
const CORAL_DARK := Color("#a83a28")
const MINT := Color("#3dcf92")
const MINT_DARK := Color("#1f8d5f")
const SEA := Color("#2b8fd0")
const SEA_DARK := Color("#1b5f92")
const NAVY := Color("#1a3150")
const GLASS := Color(0.07, 0.12, 0.2, 0.88)
const CREAM := Color("#fff6df")

const FONT_PATH := "res://assets/fonts/NotoSansKR-VF.ttf"
const DISPLAY_PATH := "res://assets/fonts/BlackHanSans-Regular.ttf"
const ICON_DIR := "res://assets/ui/icons/"

static var _fonts: Dictionary = {}
static var _icons: Dictionary = {}
static var _theme: Theme
static var _display: Font


## weight: 500 body, 700 bold, 900 black. Body text only: headings and numbers
## use display().
static func font(weight := 700) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var base: Font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	_fonts[weight] = fv
	return fv


## The heavy signboard face for titles, numbers, buttons and keycaps.
static func display() -> Font:
	if _display:
		return _display
	if ResourceLoader.exists(DISPLAY_PATH):
		var fv := FontVariation.new()
		fv.base_font = load(DISPLAY_PATH)
		fv.fallbacks = [font(900)]
		_display = fv
	else:
		_display = font(900)
	return _display


static func icon(name: String) -> Texture2D:
	if _icons.has(name):
		return _icons[name]
	var path := ICON_DIR + name + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icons[name] = tex
	return tex


static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 8, pad := 16.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


## A hard, offset shadow under a box, like a sign standing off a wall.
static func drop(s: StyleBoxFlat, dy := 8.0, alpha := 0.45) -> StyleBoxFlat:
	s.shadow_color = Color(0.03, 0.06, 0.12, alpha)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0.0, dy)
	return s


## Cream signboard: thick dark rim, hard shadow.
static func paper(pad := 24.0) -> StyleBoxFlat:
	var s := drop(box(PAPER, OUTLINE, 5, 12, pad), 10.0)
	s.content_margin_top = pad + 14.0
	return s


## A row or card inside a menu board.
static func slot(bg := SLOT, rim := OUTLINE, pad := 10.0) -> StyleBoxFlat:
	return drop(box(bg, rim, 3, 10, pad), 4.0, 0.22)


## Dark navy plate for the HUD.
static func glass(pad := 14.0) -> StyleBoxFlat:
	var s := drop(box(GLASS, Color(0.02, 0.04, 0.08, 0.95), 3, 10, pad), 5.0, 0.35)
	return s


## Chunky toy button: dark rim and a thick darker bottom edge that squashes when pressed.
static func button_box(top: Color, edge: Color, pressed := false) -> StyleBoxFlat:
	var s := box(top, OUTLINE, 3, 10, 0.0)
	s.border_width_bottom = 4 if pressed else 9
	s.border_color = OUTLINE
	s.content_margin_left = 22.0
	s.content_margin_right = 22.0
	s.content_margin_top = 10.0 if not pressed else 15.0
	s.content_margin_bottom = 8.0 if not pressed else 3.0
	# A lighter lip along the top edge.
	s.expand_margin_top = 0.0
	s.shadow_color = Color(edge, 1.0)
	s.shadow_size = 0
	return s


## Paints a Button in one of the game's button colours.
static func paint_button(b: Button, top: Color, edge: Color, text := Color.WHITE) -> void:
	b.add_theme_stylebox_override("normal", button_box(top, edge))
	b.add_theme_stylebox_override("hover", button_box(top.lightened(0.14), edge))
	b.add_theme_stylebox_override("pressed", button_box(edge, edge.darkened(0.3), true))
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", text)
	b.add_theme_color_override("font_pressed_color", text)
	if text.get_luminance() < 0.5:
		b.add_theme_constant_override("outline_size", 0)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(700)
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", paper())
	t.set_stylebox("panel", "Panel", paper())

	t.set_stylebox("normal", "Button", button_box(SEA, SEA_DARK))
	t.set_stylebox("hover", "Button", button_box(SEA.lightened(0.12), SEA_DARK))
	t.set_stylebox("pressed", "Button", button_box(SEA_DARK, SEA_DARK.darkened(0.3), true))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	var off := button_box(Color("#cbbf9f"), Color("#a69c84"))
	off.border_color = Color(OUTLINE, 0.45)
	t.set_stylebox("disabled", "Button", off)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1, 0.9))
	t.set_color("font_disabled_color", "Button", Color("#f7f1e2"))
	t.set_color("font_outline_color", "Button", OUTLINE)
	t.set_constant("outline_size", "Button", 6)
	t.set_font("font", "Button", display())
	t.set_font_size("font_size", "Button", 24)

	# Drop-downs (fish picker) look like slots, not web selects.
	t.set_stylebox("normal", "OptionButton", slot(Color.WHITE, OUTLINE, 8.0))
	t.set_stylebox("hover", "OptionButton", slot(Color("#fff3cf"), OUTLINE, 8.0))
	t.set_stylebox("pressed", "OptionButton", slot(Color("#ffe9a8"), OUTLINE, 8.0))
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_color("font_color", "OptionButton", INK)
	t.set_color("font_hover_color", "OptionButton", INK)
	t.set_color("font_pressed_color", "OptionButton", INK)
	t.set_constant("outline_size", "OptionButton", 0)
	t.set_font("font", "OptionButton", font(800))
	var pop := box(SLOT, OUTLINE, 3, 8, 6.0)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_stylebox("hover", "PopupMenu", box(GOLD, Color.TRANSPARENT, 0, 6, 4.0))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_font("font", "PopupMenu", font(800))
	t.set_font_size("font_size", "PopupMenu", 18)

	t.set_stylebox("normal", "LineEdit", slot(Color.WHITE, OUTLINE, 10.0))
	t.set_stylebox("focus", "LineEdit", slot(Color.WHITE, SEA, 10.0))
	t.set_color("font_color", "LineEdit", INK)

	var track := box(Color(OUTLINE, 0.85), OUTLINE, 2, 6, 0.0)
	var fill := box(MINT, OUTLINE, 2, 6, 0.0)
	t.set_stylebox("background", "ProgressBar", track)
	t.set_stylebox("fill", "ProgressBar", fill)

	var bar := box(Color(0, 0, 0, 0.12), Color.TRANSPARENT, 0, 6, 0.0)
	var grab := box(INK_SOFT, Color.TRANSPARENT, 0, 6, 0.0)
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, bar)
		t.set_stylebox("grabber", sb, grab)
		t.set_stylebox("grabber_highlight", sb, box(INK, Color.TRANSPARENT, 0, 6, 0.0))
		t.set_stylebox("grabber_pressed", sb, box(INK, Color.TRANSPARENT, 0, 6, 0.0))
	t.set_stylebox("separator", "HSeparator", box(Color(INK, 0.18), Color.TRANSPARENT, 0, 2, 0.0))
	t.set_constant("separation", "HSeparator", 14)
	_theme = t
	return t


static func label(text: String, size := 20, color := INK, weight := 700) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A heading or number in the display face. `rim` > 0 adds a dark outline.
static func title(text: String, size := 30, color := INK, rim := 0) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", display())
	if rim > 0:
		l.add_theme_color_override("font_outline_color", OUTLINE)
		l.add_theme_constant_override("outline_size", rim)
	return l


## White text with a dark rim, for over the 3D view.
static func hud_label(text: String, size := 22, color := Color.WHITE, weight := 800) -> Label:
	var l := label(text, size, color, weight)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.1, 0.95))
	l.add_theme_constant_override("outline_size", maxi(6, size / 4))
	return l


## Display-face HUD number/heading.
static func hud_title(text: String, size := 26, color := Color.WHITE) -> Label:
	var l := hud_label(text, size, color)
	l.add_theme_font_override("font", display())
	return l


static func icon_rect(name: String, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name)
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A keyboard key drawn as a chunky cream keycap.
static func keycap(key: String, size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(CREAM, OUTLINE, 3, 7, 0.0)
	s.border_width_bottom = 6
	s.content_margin_left = 9.0
	s.content_margin_right = 9.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 1.0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(key, size, INK)
	l.add_theme_font_override("font", display())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Fills `row` from text like "[E] 배에 타기    [Q] 넣기": keys become keycaps.
static func prompt_into(row: HBoxContainer, text: String, size := 20) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	if text == "":
		return
	var re := RegEx.new()
	re.compile("\\[([^\\]]+)\\]")
	var pos := 0
	var first := true
	for m in re.search_all(text):
		var before := text.substr(pos, m.get_start() - pos).strip_edges()
		if before != "":
			row.add_child(hud_label(before, size))
		elif not first:
			pass
		if not first and before != "":
			pass
		if not first:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(14.0, 0.0)
			row.add_child(gap)
		row.add_child(keycap(m.get_string(1), size - 2))
		first = false
		pos = m.get_end()
	var rest := text.substr(pos).strip_edges()
	if rest != "":
		row.add_child(hud_label(rest, size))


## A small icon + value tag ("[coin] 3,000원") for stats in menus and cards.
static func chip(icon_name: String, text: String, color := INK, size := 18, bg := Color(1, 1, 1, 0.0)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(bg, Color.TRANSPARENT, 0, 8, 0.0)
	if bg.a > 0.0:
		s = box(bg, OUTLINE, 2, 8, 0.0)
	s.content_margin_left = 6.0 if bg.a > 0.0 else 0.0
	s.content_margin_right = 8.0 if bg.a > 0.0 else 0.0
	s.content_margin_top = 1.0
	s.content_margin_bottom = 1.0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	if icon_name != "" and icon(icon_name):
		h.add_child(icon_rect(icon_name, size * 1.4))
	var l := label(text, size, color)
	l.add_theme_font_override("font", display())
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return p


## A coloured title plate for menu boards: icon + name in the display face.
static func ribbon(text: String, icon_name := "", color := CORAL) -> PanelContainer:
	var p := PanelContainer.new()
	var s := drop(box(color, OUTLINE, 4, 10, 0.0), 5.0, 0.4)
	s.content_margin_left = 14.0
	s.content_margin_right = 22.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 6.0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if icon_name != "" and icon(icon_name):
		h.add_child(icon_rect(icon_name, 50.0))
	var l := title(text, 34, CREAM, 8)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return p


## Menu title row: a ribbon plate. `subtitle` is ignored: boards speak through
## their contents, not a line of explanation under the title.
static func header(title_text: String, icon_name := "", _subtitle := "", color := CORAL) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(ribbon(title_text, icon_name, color))
	return row


## Money as a gold coin tag.
static func money_tag(amount: String, size := 28) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon_rect("coin", size * 1.3))
	var l := title(amount, size, GOLD, 6)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


## Full-screen dimmer + centred board. Returns [root, content VBox].
static func modal(parent: CanvasLayer, min_size: Vector2) -> Array:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = theme()
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.1, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	return [root, col]


## Bottom row of keycaps for a board: [["E", "닫기"], ...].
static func key_row(pairs: Array, size := 16) -> HBoxContainer:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	for i in pairs.size():
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(12.0, 0.0)
			foot.add_child(gap)
		for k in str(pairs[i][0]).split("/"):
			foot.add_child(keycap(k, size))
		var l := label(pairs[i][1], size, INK_SOFT, 800)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(l)
	return foot


static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
