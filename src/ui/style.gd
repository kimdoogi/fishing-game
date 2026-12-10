extends RefCounted
## The game's one visual language for UI: navy ink on warm paper for menus and
## the chart, dark glass with cream edges for the in-play HUD, gold for money,
## coral for warnings, mint for good news. Every screen builds from here.

const INK := Color("#1b2a3d")
const INK_SOFT := Color("#4a5a6e")
const PAPER := Color("#f7eed6")
const PAPER_DARK := Color("#e7d8b1")
const GOLD := Color("#f5b82e")
const GOLD_DARK := Color("#b9801a")
const CORAL := Color("#ea5a43")
const CORAL_DARK := Color("#a83a28")
const MINT := Color("#3dcf92")
const SEA := Color("#2b8fd0")
const SEA_DARK := Color("#1b5f92")
const GLASS := Color(0.06, 0.10, 0.17, 0.80)
const CREAM := Color("#fff6df")

const FONT_PATH := "res://assets/fonts/NotoSansKR-VF.ttf"
const ICON_DIR := "res://assets/ui/icons/"

static var _fonts: Dictionary = {}
static var _icons: Dictionary = {}
static var _theme: Theme


## weight: 500 body, 700 bold, 900 black (titles, numbers).
static func font(weight := 700) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var base: Font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	_fonts[weight] = fv
	return fv


static func icon(name: String) -> Texture2D:
	if _icons.has(name):
		return _icons[name]
	var path := ICON_DIR + name + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icons[name] = tex
	return tex


static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 14, pad := 16.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


## Cream paper card with an ink rim and a soft drop shadow.
static func paper(pad := 24.0) -> StyleBoxFlat:
	var s := box(PAPER, INK, 4, 20, pad)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 8)
	return s


## Dark glass for the HUD.
static func glass(pad := 14.0) -> StyleBoxFlat:
	var s := box(GLASS, Color(1.0, 0.96, 0.87, 0.35), 2, 16, pad)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 8
	return s


## Chunky toy button: a thick darker bottom edge that squashes when pressed.
static func button_box(top: Color, edge: Color, pressed := false) -> StyleBoxFlat:
	var s := box(top, edge, 0, 14, 0.0)
	s.border_width_bottom = 2 if pressed else 7
	s.content_margin_left = 22.0
	s.content_margin_right = 22.0
	s.content_margin_top = 12.0 if not pressed else 17.0
	s.content_margin_bottom = 12.0 if not pressed else 7.0
	return s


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
	var off := button_box(Color("#c9c0aa"), Color("#a69c84"))
	t.set_stylebox("disabled", "Button", off)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1, 0.9))
	t.set_color("font_disabled_color", "Button", Color("#f4efe2"))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.35))
	t.set_constant("outline_size", "Button", 4)
	t.set_font("font", "Button", font(900))
	t.set_font_size("font_size", "Button", 21)

	var track := box(Color(0.0, 0.0, 0.0, 0.18), Color.TRANSPARENT, 0, 10, 0.0)
	var fill := box(MINT, Color.TRANSPARENT, 0, 10, 0.0)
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


## White text with a dark rim, for over the 3D view.
static func hud_label(text: String, size := 22, color := Color.WHITE, weight := 800) -> Label:
	var l := label(text, size, color, weight)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.1, 0.9))
	l.add_theme_constant_override("outline_size", maxi(6, size / 4))
	return l


static func icon_rect(name: String, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name)
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A keyboard key drawn as a little cream keycap.
static func keycap(key: String, size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(CREAM, INK, 0, 7, 0.0)
	s.border_width_bottom = 4
	s.content_margin_left = 9.0
	s.content_margin_right = 9.0
	s.content_margin_top = 1.0
	s.content_margin_bottom = 3.0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(label(key, size, INK, 900))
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
	for m in re.search_all(text):
		var before := text.substr(pos, m.get_start() - pos).strip_edges()
		if before != "":
			row.add_child(hud_label(before, size))
		row.add_child(keycap(m.get_string(1), size - 2))
		pos = m.get_end()
	var rest := text.substr(pos).strip_edges()
	if rest != "":
		row.add_child(hud_label(rest, size))


## A ribbon-style title bar for paper screens: icon, title, optional subtitle.
static func header(title: String, icon_name := "", subtitle := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	if icon_name != "" and icon(icon_name):
		row.add_child(icon_rect(icon_name, 56.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	col.add_child(label(title, 34, INK, 900))
	if subtitle != "":
		col.add_child(label(subtitle, 17, INK_SOFT, 600))
	row.add_child(col)
	return row


## Full-screen dimmer + centred paper panel. Returns [root, content VBox].
static func modal(parent: CanvasLayer, min_size: Vector2) -> Array:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = theme()
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.1, 0.6)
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
