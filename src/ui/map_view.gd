extends Control
## Hand-drawn sea chart: watercolour zones on parchment, inked coasts, illustrated
## landmarks, a dotted trail behind the boat, and parchment fog over waters not yet
## sailed. North (open sea, -Z) is up. Serves the corner minimap and the full chart.

const Data := preload("res://src/data.gd")
const Style := preload("res://src/ui/style.gd")

const INK := Color("#2b2118")
const INK_LIGHT := Color(0.17, 0.13, 0.09, 0.35)
const SEA_WASH := Color(0.36, 0.62, 0.78, 0.30)
const COAST_WASH := Color(0.40, 0.74, 0.84, 0.30)
const SAND := Color("#e9cf95")
const GRASS := Color("#9cc37a")
const TOWN := Color("#d9c5a0")
const ROCK := Color("#9a958c")
const TRAIL := Color(0.78, 0.2, 0.15, 0.9)
const COMPASS_POINTS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

## Which landmarks get a picture on the chart: kind -> [icon, metres across].
const ICONS: Dictionary = {
	"wreck": ["wreck", 90.0], "ghost_ship": ["ghost_ship", 110.0], "lighthouse_islet": ["lighthouse", 110.0],
	"tentacle": ["tentacle", 80.0], "palm_islet": ["palm_islet", 70.0],
}

var center := Vector2(0.0, -150.0)   # world x, z under the middle of the control
var mpp := 2.0                       # metres per pixel
var boat: Node3D
var player: Node3D
var game: Node
var follow := false                  # keep the player in the middle
var labels := true
var round_frame := false             # minimap: circular, with a brass ring
var hover_zone := ""

var _fog_tex: ImageTexture
var _fog_version := -1
var _fog: ColorRect
var _fog_mat: ShaderMaterial
var _top: Control
var _t := 0.0

## Unsailed waters: parchment again, with a ragged, slightly darker cloud edge.
const FOG_SHADER := """
shader_type canvas_item;
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform sampler2D mask : filter_linear;
uniform vec2 rect_pos;
uniform vec2 rect_size;
uniform vec2 ctrl_size;
uniform float coast_y = 1e6;
uniform float paper_px = 512.0;
uniform bool mark_chart_edge = false;
void fragment() {
	vec2 px = UV * ctrl_size;
	vec4 p = texture(paper, px / paper_px);
	vec2 m = (px - rect_pos) / rect_size;
	float unseen = 1.0;
	if (m.x >= 0.0 && m.y >= 0.0 && m.x <= 1.0 && m.y <= 1.0) {
		vec2 wob = (p.rg - 0.5) * 0.012;
		unseen = texture(mask, m + wob).a;
	}
	if (px.y > coast_y) {
		unseen = 0.0;   // the mainland is always charted
	}
	float a = smoothstep(0.25, 0.6, unseen);
	float rim = smoothstep(0.25, 0.45, unseen) * (1.0 - smoothstep(0.45, 0.75, unseen));
	COLOR = vec4(p.rgb * (1.0 - rim * 0.35), a);
	if (mark_chart_edge && (any(lessThan(m, vec2(0.0))) || any(greaterThan(m, vec2(1.0))))) {
		COLOR = vec4(p.rgb * 0.62, 1.0);
	}
}
"""


func _ready() -> void:
	clip_contents = true
	_fog = ColorRect.new()
	_fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FOG_SHADER
	_fog_mat.shader = sh
	_fog_mat.set_shader_parameter("mark_chart_edge", not round_frame)
	_fog.material = _fog_mat
	add_child(_fog)
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_top)
	add_child(_top)


func w2s(x: float, z: float) -> Vector2:
	return size * 0.5 + (Vector2(x, z) - center) / mpp


func s2w(p: Vector2) -> Vector2:
	return center + (p - size * 0.5) * mpp


func _process(dt: float) -> void:
	_t += dt
	if follow and player:
		var p := player.global_position
		center = Vector2(p.x, p.z)
	queue_redraw()
	_top.queue_redraw()
	_update_fog()
	_fog.visible = _fog_tex != null
	if _fog_tex:
		var fa := w2s(game.MAP_MIN.x, game.MAP_MIN.y)
		var fb := w2s(game.MAP_MAX.x, game.MAP_MAX.y)
		_fog_mat.set_shader_parameter("mask", _fog_tex)
		_fog_mat.set_shader_parameter("paper", Style.icon("parchment"))
		_fog_mat.set_shader_parameter("rect_pos", fa)
		_fog_mat.set_shader_parameter("rect_size", fb - fa)
		_fog_mat.set_shader_parameter("ctrl_size", size)
		_fog_mat.set_shader_parameter("coast_y", w2s(0.0, 40.0).y)


func _rect(r: Array, c: Color, outline := true) -> void:
	var a := w2s(r[0], r[1])
	var b := w2s(r[2], r[3])
	draw_rect(Rect2(a, b - a), c)
	if outline:
		draw_rect(Rect2(a, b - a), INK, false, 1.5)


func _text(at: Vector2, text: String, fs: int, color := INK, weight := 900, ci: CanvasItem = null) -> void:
	var c: CanvasItem = ci if ci else self
	var font := Style.font(weight)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2(w * 0.5, -fs * 0.35)
	c.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(1.0, 0.97, 0.88, 0.9))
	c.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _icon(name: String, at: Vector2, px: float, rot := 0.0, ci: CanvasItem = null) -> void:
	var c: CanvasItem = ci if ci else self
	var tex := Style.icon(name)
	if tex == null:
		return
	if rot == 0.0:
		c.draw_texture_rect(tex, Rect2(at - Vector2(px, px) * 0.5, Vector2(px, px)), false)
	else:
		c.draw_set_transform(at, rot, Vector2.ONE)
		c.draw_texture_rect(tex, Rect2(-Vector2(px, px) * 0.5, Vector2(px, px)), false)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _dashed_circle(c: Vector2, r: float, color: Color, width := 2.0) -> void:
	var n := clampi(int(r / 6.0), 16, 120)
	for i in n:
		if i % 2 == 1:
			continue
		draw_arc(c, r, TAU * i / n, TAU * (i + 1) / n, 4, color, width, true)


## Concentric hatching around land, the way old charts mark the shallows.
func _shore_lines(c: Vector2, r: float) -> void:
	for k in 3:
		draw_arc(c, r + (4.0 + k * 5.0), 0.0, TAU, 48, Color(INK, 0.22 - k * 0.06), 1.2, true)


func _update_fog() -> void:
	if game == null or game.explored_version == _fog_version:
		return
	_fog_version = game.explored_version
	var img := Image.create(game.map_w, game.map_h, false, Image.FORMAT_RGBA8)
	for y in game.map_h:
		for x in game.map_w:
			var seen: bool = game.explored[y * game.map_w + x] == 1
			img.set_pixel(x, y, Color(0.93, 0.87, 0.72, 0.0 if seen else 0.97))
	if _fog_tex == null:
		_fog_tex = ImageTexture.create_from_image(img)
	else:
		_fog_tex.update(img)


func _draw() -> void:
	var paper := Style.icon("parchment")
	if paper:
		draw_texture_rect(paper, Rect2(Vector2.ZERO, size), true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Style.PAPER)
	# Sea washes: open sea, home waters, then each zone in its own colour.
	draw_rect(Rect2(Vector2.ZERO, size), SEA_WASH)
	draw_circle(w2s(0.0, 0.0), Data.COAST_R / mpp, COAST_WASH)
	for z in Data.RING_ZONES:
		var zc: Vector2 = Data.ZONES[z]["center"]
		var zr: float = Data.ZONES[z]["radius"]
		var col: Color = Data.ZONES[z]["color"]
		var hot: bool = z == hover_zone
		draw_circle(w2s(zc.x, zc.y), zr / mpp, Color(col, 0.55 if hot else 0.42))
		_dashed_circle(w2s(zc.x, zc.y), zr / mpp, Color(INK, 0.75 if hot else 0.45), 2.5 if hot else 1.6)
	_rect([-62.0, -57.0, 62.0, 10.0], Color(Data.ZONES["harbor"]["color"], 0.5), false)

	# Land, inked: the mainland coast runs along the south edge of the chart.
	var coast_y := w2s(0.0, 40.0).y
	draw_rect(Rect2(0.0, coast_y, size.x, maxf(0.0, size.y - coast_y)), GRASS)
	draw_rect(Rect2(0.0, coast_y, size.x, 18.0 / mpp + 2.0), SAND)
	for k in 3:
		draw_line(Vector2(0.0, coast_y - 3.0 - k * 4.0), Vector2(size.x, coast_y - 3.0 - k * 4.0), Color(INK, 0.22 - k * 0.06), 1.2)
	draw_line(Vector2(0.0, coast_y), Vector2(size.x, coast_y), INK, 1.5)
	_rect(Data.LAND_RECTS[1], TOWN)
	_rect([-200.0, 120.0, 200.0, 310.0], GRASS)
	_rect(Data.LAND_RECTS[0], SAND)
	_rect(Data.LAND_RECTS[2], Color("#b98a5a"))
	_rect(Data.LAND_RECTS[3], ROCK)
	_rect(Data.LAND_RECTS[4], ROCK)
	var isl := w2s(Data.ISLAND.x, Data.ISLAND.y)
	_shore_lines(isl, (Data.ISLAND_LAND_R + 12.0) / mpp)
	draw_circle(isl, (Data.ISLAND_LAND_R + 12.0) / mpp, SAND)
	draw_circle(isl, Data.ISLAND_LAND_R / mpp, GRASS)
	draw_arc(isl, (Data.ISLAND_LAND_R + 12.0) / mpp, 0.0, TAU, 48, INK, 1.5, true)

	# Landmarks: small things as inked shapes, the notable ones as pictures.
	var big := clampf(90.0 / mpp, 26.0, 96.0)
	for z in Data.RING_ZONES:
		for f in Data.features(z):
			var p := w2s(f["pos"].x, f["pos"].y)
			if p.x < -100 or p.y < -100 or p.x > size.x + 100 or p.y > size.y + 100:
				continue
			var r: float = maxf(f["r"] / mpp, 1.5)
			match f["kind"]:
				"floe":
					draw_circle(p, r, Color(1, 1, 1, 0.9))
					draw_arc(p, r, 0.0, TAU, 10, INK_LIGHT, 1.0)
				"iceberg", "sea_stack", "spire", "rock_islet":
					var col := ROCK
					if f["kind"] == "iceberg":
						col = Color(1, 1, 1)
					elif f["kind"] == "spire":
						col = Color("#3a2c4a")
					_shore_lines(p, r)
					draw_circle(p, r, col)
					draw_arc(p, r, 0.0, TAU, 14, INK, 1.2, true)
				"coral":
					if mpp < 3.5:
						draw_circle(p, r * 1.2, Color(1.0, 0.5, 0.6, 0.75))
				"floating_island":
					draw_circle(p + Vector2(3, 4), r, Color(0, 0, 0, 0.12))
				"upfall":
					draw_circle(p, maxf(r, 2.0), Color(1, 1, 1, 0.9))
			if ICONS.has(f["kind"]):
				var spec: Array = ICONS[f["kind"]]
				_icon(spec[0], p, clampf(spec[1] / mpp, 22.0, 80.0))
	# One picture per zone where the shapes alone don't say enough.
	for z in ["coral", "storm", "ice", "beyond", "trench"]:
		var zc: Vector2 = Data.ZONES[z]["center"]
		_icon(Data.ZONES[z]["icon"], w2s(zc.x, zc.y) + Vector2(0, -big * 0.75), big)
	_icon("harbor", w2s(0.0, 80.0), clampf(70.0 / mpp, 26.0, 90.0))

	# The boat's wake, dotted like a treasure map route.
	if game and game.trail.size() > 1:
		for i in range(1, game.trail.size()):
			if i % 2 == 0:
				continue
			draw_line(w2s(game.trail[i - 1].x, game.trail[i - 1].y), w2s(game.trail[i].x, game.trail[i].y), TRAIL, 2.5, true)



## Drawn above the fog: names of known waters, the boat, chart furniture.
func _draw_top() -> void:
	var ci: CanvasItem = _top
	if not round_frame and game:
		var corner := w2s(game.MAP_MIN.x, game.MAP_MIN.y)
		var end := w2s(game.MAP_MAX.x, game.MAP_MAX.y)
		ci.draw_rect(Rect2(corner, end - corner), Style.INK, false, 2.5, true)
	if labels:
		for z in Data.ZONE_ORDER:
			if z == "harbor":
				continue
			var at: Vector2 = Data.ZONES[z]["label_at"]
			var known: bool = game == null or game.seen(at)
			var fs := 16 if mpp > 6.0 else (22 if mpp > 3.0 else 26)
			if known:
				_text(w2s(at.x, at.y), Data.ZONES[z]["name"], fs, INK, 900, ci)
		var harbor_label := w2s(0.0, 140.0)
		harbor_label.y = maxf(harbor_label.y, w2s(0.0, 0.0).y + 22.0)
		_text(harbor_label, "갈매기항", 20, INK, 900, ci)
		if game and game.discoveries.has("bottle"):
			for feature in Data.features("coral"):
				if feature["kind"] == "wreck":
					var mark := w2s(feature["pos"].x, feature["pos"].y)
					_text(mark, "×", 28, Style.CORAL_DARK, 900, ci)
					_text(mark + Vector2(0, 22), "유리병 속 난파선", 15, INK, 700, ci)
		if mpp < 0.9:
			for p in Data.PLACES:
				_text(w2s(p[1], p[2]), p[0], 15, INK, 700, ci)

	# You are here.
	if boat and boat.has_boat():
		var bp := w2s(boat.global_position.x, boat.global_position.z)
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		ci.draw_circle(bp, 14.0 + pulse * 6.0, Color(1.0, 0.85, 0.3, 0.25 * (1.0 - pulse)))
		_icon("boat", bp, 34.0 if round_frame else 40.0, -boat.yaw, ci)
	if player and not player.aboard:
		var pp := w2s(player.global_position.x, player.global_position.z)
		var fv: Vector3 = player.facing()
		var dir := Vector2(fv.x, fv.z).normalized()
		var side := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([pp + dir * 11.0, pp - dir * 6.0 + side * 7.0, pp - dir * 6.0 - side * 7.0])
		ci.draw_colored_polygon(tri, Style.CORAL)
		tri.append(tri[0])
		ci.draw_polyline(tri, INK, 1.5, true)

	if round_frame:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		ci.draw_arc(c, r - 5.0, 0.0, TAU, 64, Style.GOLD, 8.0, true)
		ci.draw_arc(c, r - 1.0, 0.0, TAU, 64, INK, 2.5, true)
		ci.draw_arc(c, r - 9.5, 0.0, TAU, 64, INK, 1.5, true)
		for i in COMPASS_POINTS.size():
			var direction := Vector2.UP.rotated(i * TAU / COMPASS_POINTS.size())
			var cardinal := i % 2 == 0
			_text(c + direction * (r - 22.0), COMPASS_POINTS[i], 18 if cardinal else 15,
				Style.CORAL_DARK if i == 0 else Style.INK, 900, ci)
	else:
		# Chart furniture: compass rose, scale bar, double ink border.
		var rose := clampf(size.y * 0.2, 90.0, 150.0)
		var rc := Vector2(rose * 0.6 + 16.0, size.y - rose * 0.6 - 16.0)
		_icon("compass_rose", rc, rose, 0.0, ci)
		_text(rc + Vector2(0, -rose * 0.6 - 6.0), "N", 20, Style.CORAL, 900, ci)
		var metres := 500.0 if mpp > 1.5 else (100.0 if mpp > 0.4 else 50.0)
		var bar := metres / mpp
		var sx := size.x - bar - 30.0
		var sy := size.y - 30.0
		ci.draw_rect(Rect2(sx, sy, bar, 8.0), Style.PAPER)
		ci.draw_rect(Rect2(sx, sy, bar * 0.5, 8.0), INK)
		ci.draw_rect(Rect2(sx, sy, bar, 8.0), INK, false, 1.5)
		_text(Vector2(sx + bar * 0.5, sy - 14.0), "%dm" % int(metres), 15, INK, 800, ci)
		ci.draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), INK, false, 2.0)
		ci.draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color(INK, 0.5), false, 1.0)
