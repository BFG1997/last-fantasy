class_name RLDraw
extends RefCounted
## Reusable canvas drawing helpers (work on any CanvasItem: the game world, HUD controls, portraits).

static var _cache := {}

static func col(h: String) -> Color:
	if not _cache.has("c" + h):
		_cache["c" + h] = Color(h)
	return _cache["c" + h]

static func alpha(h: String, a: float) -> Color:
	var c := col(h)
	c.a = a
	return c

static func circle(c: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	c.draw_circle(p, maxf(r, 0.0), color)

## Ellipse drawn as a polygon so it never disturbs the current draw transform.
static func ellipse(c: CanvasItem, p: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, color)

static func line(c: CanvasItem, a: Vector2, b: Vector2, color: Color, w: float) -> void:
	c.draw_line(a, b, color, w, true)

static func poly(c: CanvasItem, pts: Array, color: Color) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(p)
	c.draw_polygon(arr, PackedColorArray([color]))

static func rrect(c: CanvasItem, rect: Rect2, radius: float, bg: Color, border_w: float = 0.0, border: Color = Color(0, 0, 0, 0)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(radius))
	if border_w > 0.0:
		sb.set_border_width_all(int(border_w))
		sb.border_color = border
	c.draw_style_box(sb, rect)

static func glow_tex() -> Texture2D:
	if _cache.has("glow"):
		return _cache["glow"]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	_cache["glow"] = t
	return t

static func glow(c: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	if color.a <= 0.0:
		return
	c.draw_texture_rect(glow_tex(), Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, color)

static func text(c: CanvasItem, p: Vector2, s: String, color: Color, size: int = 14, centered: bool = false, outline: int = 0) -> void:
	var font := ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	var pos := p + Vector2(0, size * 0.35) if centered else p
	if outline > 0:
		c.draw_string_outline(font, pos, s, align, -1, size, outline, Color(0, 0, 0, 0.85))
	c.draw_string(font, pos, s, align, -1, size, color)

# ------------------------------------------------------------------ weapon icons
static func weapon_icon(c: CanvasItem, arch: String, color: String, s: float = 1.0, accent: String = "", origin: Vector2 = Vector2.ZERO, rot: float = 0.0) -> void:
	var metal := col("#dfe4ec")
	var dark := col("#9aa3b2")
	var wood := col("#8a5a2b")
	var ac := col(accent) if accent != "" else col(color)
	c.draw_set_transform(origin, rot, Vector2(s, s))
	match arch:
		"sword":
			line(c, Vector2(-14, 0), Vector2(-8, 0), wood, 4)
			line(c, Vector2(-8, -6), Vector2(-8, 6), col("#d9a441"), 3)
			poly(c, [Vector2(-6, -4), Vector2(20, -2.5), Vector2(26, 0), Vector2(20, 2.5), Vector2(-6, 4)], metal)
			poly(c, [Vector2(-4, -0.8), Vector2(23, 0), Vector2(-4, 0.8)], dark)
		"spear":
			line(c, Vector2(-18, 0), Vector2(14, 0), wood, 3)
			poly(c, [Vector2(12, -5), Vector2(26, 0), Vector2(12, 5)], metal)
			circle(c, Vector2(10, 0), 2.5, ac)
		"whip":
			line(c, Vector2(-14, 4), Vector2(-8, 0), wood, 4)
			c.draw_polyline(_bez(Vector2(-8, 0), Vector2(0, -14), Vector2(14, -10), Vector2(24, 2)), col("#b5402a"), 3, true)
			circle(c, Vector2(24, 2), 3, ac)
		"staff":
			line(c, Vector2(-16, 8), Vector2(10, -8), wood, 3)
			circle(c, Vector2(13, -10), 5, ac)
			circle(c, Vector2(12, -11), 2, Color(1, 1, 1, 0.75))
		"crossbow":
			line(c, Vector2(-14, 0), Vector2(18, 0), wood, 4)
			c.draw_arc(Vector2(-2, 0), 12, -1.2, 1.2, 12, metal, 3, true)
			line(c, Vector2(4.4, -11.2), Vector2(4.4, 11.2), dark, 1.5)
		"shotgun":
			poly(c, [Vector2(-18, -3), Vector2(-6, -4), Vector2(-6, 4), Vector2(-18, 7)], wood)
			c.draw_rect(Rect2(-6, -3.5, 26, 3), dark)
			c.draw_rect(Rect2(-6, 0.5, 26, 3), dark)
			c.draw_rect(Rect2(14, -3.5, 6, 7), ac)
		"daggers":
			for o in [-6, 6]:
				line(c, Vector2(-14, o), Vector2(-8, o), wood, 3)
				poly(c, [Vector2(-8, o - 3), Vector2(12, o), Vector2(-8, o + 3)], metal)
		"boomerang":
			var pts := PackedVector2Array([Vector2(-14, 10), Vector2(0, -4), Vector2(14, 10)])
			c.draw_polyline(pts, wood, 6, true)
			c.draw_polyline(pts, ac, 2, true)
		"orbit":
			c.draw_arc(Vector2.ZERO, 14, 0, TAU, 32, ac, 2, true)
			for k in 3:
				circle(c, Vector2.from_angle(k * TAU / 3.0) * 14.0, 4, metal)
		"nova":
			c.draw_arc(Vector2.ZERO, 12, 0, TAU, 32, ac, 4, true)
			circle(c, Vector2.ZERO, 3, Color.WHITE)
		"lightning":
			poly(c, [Vector2(6, -16), Vector2(-6, 2), Vector2(0, 2), Vector2(-6, 16), Vector2(8, -2), Vector2(2, -2)], ac)
		"bomb":
			line(c, Vector2(4, -6), Vector2(10, -14), wood, 2)
			circle(c, Vector2(11, -15), 3, ac)
			circle(c, Vector2(-2, 3), 12, col("#3a3f4a"))
			circle(c, Vector2(-6, -1), 4, Color(1, 1, 1, 0.22))
		"beam":
			c.draw_rect(Rect2(-16, -4, 22, 8), dark)
			c.draw_rect(Rect2(6, -3, 6, 6), ac)
			circle(c, Vector2(16, 0), 5, Color(ac, 0.5))
			circle(c, Vector2(24, 0), 3, Color(ac, 0.5))
		"axe":
			line(c, Vector2(-16, 10), Vector2(14, -12), wood, 4)
			poly(c, [Vector2(6, -18), Vector2(22, -14), Vector2(26, -2), Vector2(12, -4)], metal)
			poly(c, [Vector2(6, -18), Vector2(12, -4), Vector2(4, -6)], dark)
		"scythe":
			line(c, Vector2(-14, 16), Vector2(10, -14), wood, 4)
			c.draw_arc(Vector2(-2, -10), 16, -0.3, 1.6, 14, metal, 4, true)
			circle(c, Vector2(-2, -10), 2, ac)
		"hammer":
			line(c, Vector2(-6, 16), Vector2(6, -8), wood, 4)
			c.draw_rect(Rect2(-2, -20, 20, 14), metal)
			c.draw_rect(Rect2(-2, -20, 20, 4), ac)
		"hook":
			line(c, Vector2(-18, 0), Vector2(12, 0), col("#6b7a8c"), 3)
			c.draw_arc(Vector2(14, 4), 7, -1.5, 1.6, 12, metal, 3, true)
			circle(c, Vector2(-16, 0), 3, ac)
		"chakram":
			c.draw_arc(Vector2.ZERO, 14, 0, TAU, 32, ac, 5, true)
			c.draw_arc(Vector2.ZERO, 8, 0, TAU, 24, metal, 2, true)
			for k in 4:
				var a := k * TAU / 4.0
				poly(c, [Vector2.from_angle(a) * 13.0, Vector2.from_angle(a + 0.35) * 13.0, Vector2.from_angle(a + 0.17) * 20.0], metal)
		"frost":
			line(c, Vector2(-16, 10), Vector2(6, -8), wood, 3)
			for k in 3:
				var fa := k * TAU / 3.0 - PI / 2.0
				line(c, Vector2(10, -10), Vector2(10, -10) + Vector2.from_angle(fa) * 9.0, ac, 3)
			circle(c, Vector2(10, -10), 3, Color.WHITE)
		"flamer":
			c.draw_rect(Rect2(-16, -4, 24, 8), dark)
			c.draw_rect(Rect2(-16, -4, 8, 8), col("#6b4a2a"))
			circle(c, Vector2(12, 0), 5, col("#ff8a2a"))
			circle(c, Vector2(18, 0), 4, col("#ffd54a"))
		"flask":
			poly(c, [Vector2(-4, -16), Vector2(4, -16), Vector2(3, -6), Vector2(12, 8), Vector2(-12, 8), Vector2(-3, -6)], Color(1, 1, 1, 0.35))
			circle(c, Vector2(0, 4), 7, ac)
		"stars":
			for so in [-7, 7]:
				var spts := PackedVector2Array()
				for k in 8:
					spts.append(Vector2(so, 0) + Vector2.from_angle(k * TAU / 8.0) * (9.0 if k % 2 == 0 else 3.5))
				poly(c, spts, metal if so > 0 else dark)
		"orbs":
			circle(c, Vector2(-8, -6), 7, ac)
			circle(c, Vector2(8, 6), 7, ac)
			circle(c, Vector2(-10, -8), 2.5, Color(1, 1, 1, 0.7))
		"shards":
			poly(c, [Vector2(-16, 10), Vector2(-6, -4), Vector2(0, 2), Vector2(10, -16), Vector2(16, -6), Vector2(2, 10)], ac)
			poly(c, [Vector2(-6, -4), Vector2(0, 2), Vector2(2, 10), Vector2(-8, 6)], Color(1, 1, 1, 0.3))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		var q0 := p0.lerp(p1, t)
		var q1 := p1.lerp(p2, t)
		var q2 := p2.lerp(p3, t)
		var r0 := q0.lerp(q1, t)
		var r1 := q1.lerp(q2, t)
		pts.append(r0.lerp(r1, t))
	return pts

# ------------------------------------------------------------------ player sprite
static func player_sprite(c: CanvasItem, cls: String, aim: float, walk: float, t: float, origin: Vector2 = Vector2.ZERO) -> void:
	var ax := cos(aim)
	var ay := sin(aim)
	var px := -ay
	var py := ax
	var bob := sin(walk) * 1.2
	var wood := col("#8a5a2b")
	var T := func(p: Vector2, rot: float) -> void:
		c.draw_set_transform(origin + p, rot, Vector2.ONE)
	T.call(Vector2(0, bob), 0.0)
	if cls == "knight":
		ellipse(c, Vector2(0, 2), 16, 14, col("#27406f"))
		circle(c, Vector2.ZERO, 13, col("#7d8798"))
		circle(c, Vector2(-2, -3), 9, col("#a7b1c2"))
		T.call(Vector2(px * 16, py * 16) + Vector2(0, bob), aim)
		rrect(c, Rect2(-5, -9, 11, 18), 4, col("#4e5f7d"), 1.5, col("#d9a441"))
		circle(c, Vector2(0.5, 0), 2.5, col("#d9a441"))
		T.call(Vector2(0, bob), 0.0)
		circle(c, Vector2.ZERO, 9, col("#e3e8f0"))
		T.call(Vector2(0, bob), aim)
		c.draw_rect(Rect2(2, -1.6, 8, 3.2), col("#1a1c25"))
		T.call(Vector2(0, bob), 0.0)
		circle(c, Vector2(-ax * 7, -ay * 7), 3, col("#d84a4a"))
	elif cls == "mage":
		ellipse(c, Vector2(0, 3), 15, 13, col("#4a2a8f"))
		circle(c, Vector2.ZERO, 12, col("#7a4fd0"))
		circle(c, Vector2(ax * 3, ay * 3), 5, col("#f1d6b8"))
		circle(c, Vector2(ax * 5 + px * 2, ay * 5 + py * 2), 1.2, col("#1a1a2a"))
		circle(c, Vector2(ax * 5 - px * 2, ay * 5 - py * 2), 1.2, col("#1a1a2a"))
		ellipse(c, Vector2(-ax * 2, -ay * 2 - 3), 12, 9, col("#2f1a66"))
		circle(c, Vector2(-ax * 3, -ay * 3 - 6), 6, col("#5b34b3"))
		circle(c, Vector2(-ax * 3, -ay * 3 - 6), 1.8, col("#ffd54a"))
		T.call(Vector2(px * 13, py * 13) + Vector2(0, bob), aim)
		line(c, Vector2(4, 0), Vector2(28, 0), wood, 3)
		circle(c, Vector2(30, 0), 4, col("#7cc4ff"))
		circle(c, Vector2(29, -1), 1.5, Color(1, 1, 1, 0.8))
	else:
		ellipse(c, Vector2(0, 3), 15, 13, col("#7a1f1a"))
		circle(c, Vector2.ZERO, 13, col("#c0392b"))
		circle(c, Vector2(-2, -3), 9, col("#e0563f"))
		for sgn in [-1.0, 1.0]:
			T.call(Vector2(0, bob), aim)
			poly(c, [Vector2(-4, sgn * 8), Vector2(-16, sgn * 14), Vector2(-9, sgn * 4)], col("#f0d9a8"))
		T.call(Vector2(0, bob), 0.0)
		circle(c, Vector2(ax * 5 + px * 3.5, ay * 5 + py * 3.5), 2.2, col("#ffe14a"))
		circle(c, Vector2(ax * 5 - px * 3.5, ay * 5 - py * 3.5), 2.2, col("#ffe14a"))
		circle(c, Vector2(ax * 6 + px * 3.5, ay * 6 + py * 3.5), 1, col("#1a1a2a"))
		circle(c, Vector2(ax * 6 - px * 3.5, ay * 6 - py * 3.5), 1, col("#1a1a2a"))
		var wag := sin(t * 6.0) * 5.0
		var tail := PackedVector2Array([Vector2(-ax * 10, -ay * 10), Vector2(-ax * 20 + px * (10 + wag), -ay * 20 + py * (10 + wag)), Vector2(-ax * 26 + px * (14 + wag), -ay * 26 + py * (14 + wag))])
		c.draw_polyline(tail, col("#a3261e"), 3, true)
		circle(c, tail[2], 3.5, col("#a3261e"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func player_held_weapon(c: CanvasItem, w: Dictionary, aim: float, origin: Vector2) -> void:
	var skip := ["staff", "orbit", "nova", "scythe", "flamer"]
	if w.arch in skip:
		return
	var px := -sin(aim)
	var py := cos(aim)
	weapon_icon(c, w.arch, w.color, 0.85, RLData.RARITIES[w.rarity].color, origin + Vector2(px * 14, py * 14), aim)
