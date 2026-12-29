class_name RLHud
extends CanvasLayer
## In-game interface built from Control nodes in code.

var game: RLGame
var hp_fill: ColorRect
var hp_text: Label
var ab_fill: ColorRect
var ab_text: Label
var dungeon_label: Label
var room_label: Label
var boss_panel: Panel
var boss_name: Label
var boss_fill: ColorRect
var slots: Array = []
var toast_panel: PanelContainer
var toast_label: Label
var banner_label: Label
var tooltip: PanelContainer
var tooltip_text: RichTextLabel
var hint_label: Label
var minimap: Minimap
var portrait: Portrait
var _tip_uid := -1
var _last_toast := ""

class SpriteNode extends Control:
	var cls := "knight"
	func _draw() -> void:
		RLDraw.player_sprite(self, cls, -PI / 2.0, 0.0, 0.0)

class Portrait extends Control:
	var cls := "knight"
	var sprite: SpriteNode
	func _init() -> void:
		sprite = SpriteNode.new()
		sprite.size = Vector2(28, 28)
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sprite)
	func _ready() -> void:
		_layout()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_layout()
	func _layout() -> void:
		var sc := size.x / 38.0
		sprite.scale = Vector2(sc, sc)
		sprite.position = size * 0.5
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, size.x * 0.5 - 3.0, RLDraw.col("#2a2240"))
		draw_circle(c, size.x * 0.5 - 3.0, RLDraw.col("#4a4358"), false, 2.0)

class IconBox extends Control:
	var arch := ""
	var color := "#ffffff"
	var accent := "#ffffff"
	var rot := -PI / 4.0
	func _draw() -> void:
		if arch == "":
			return
		RLDraw.weapon_icon(self, arch, color, 0.85, accent, size * 0.5, rot)

class Minimap extends Control:
	var game: RLGame
	func _draw() -> void:
		if game != null and not game.dungeon.is_empty():
			game.draw_minimap(self, Vector2(size.x, 0.0))

func setup(g: RLGame) -> void:
	game = g
	_build()

static func style(bg: Color, radius: float, border: Color = Color(0, 0, 0, 0), border_w: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(radius))
	if border_w > 0.0:
		sb.set_border_width_all(int(border_w))
		sb.border_color = border
	return sb

func _panel(rect: Rect2, bg: Color, radius: float, border: Color = Color(0, 0, 0, 0), border_w: float = 0.0) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", style(bg, radius, border, border_w))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p

func _label(parent: Node, rect: Rect2, text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _build() -> void:
	layer = 10
	# --- vitals (top-left)
	portrait = Portrait.new()
	portrait.position = Vector2(22, 12)
	portrait.size = Vector2(52, 52)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	var border := Panel.new()
	border.position = portrait.position
	border.size = portrait.size
	border.add_theme_stylebox_override("panel", style(Color(0, 0, 0, 0), 26, RLDraw.col("#d9a441"), 3))
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(border)
	_panel(Rect2(86, 14, 230, 18), RLDraw.col("#1a1722"), 9, RLDraw.col("#3a3446"), 2)
	hp_fill = ColorRect.new()
	hp_fill.position = Vector2(89, 17)
	hp_fill.size = Vector2(224, 12)
	hp_fill.color = RLDraw.col("#d63030")
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hp_fill)
	var hp_hi := ColorRect.new()
	hp_hi.position = Vector2(89, 17)
	hp_hi.size = Vector2(224, 5)
	hp_hi.color = Color(1, 1, 1, 0.22)
	hp_hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hp_hi)
	hp_text = _label(self, Rect2(86, 14, 230, 18), "", 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_panel(Rect2(86, 37, 230, 12), RLDraw.col("#1a1722"), 6, RLDraw.col("#3a3446"), 2)
	ab_fill = ColorRect.new()
	ab_fill.position = Vector2(89, 40)
	ab_fill.size = Vector2(224, 6)
	ab_fill.color = RLDraw.col("#2a7fd8")
	ab_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ab_fill)
	ab_text = _label(self, Rect2(86, 37, 230, 12), "", 9, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 2)
	# --- location (top-centre)
	dungeon_label = _label(self, Rect2(340, 8, 600, 18), "", 13, RLDraw.col("#f3cf7a"), HORIZONTAL_ALIGNMENT_CENTER, 3)
	room_label = _label(self, Rect2(340, 26, 600, 16), "", 12, RLDraw.col("#c9c2d4"), HORIZONTAL_ALIGNMENT_CENTER, 3)
	# --- minimap (top-right)
	minimap = Minimap.new()
	minimap.game = game
	minimap.position = Vector2(RLData.VIEW_W - 224.0, 16)
	minimap.size = Vector2(200, 220)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(minimap)
	# --- boss bar
	boss_panel = _panel(Rect2(RLData.VIEW_W * 0.5 - 270.0, 50, 540, 60), Color(0.03, 0.03, 0.055, 0.8), 10, RLDraw.col("#4a1f1f"), 1)
	boss_name = _label(boss_panel, Rect2(0, 4, 540, 20), "", 15, RLDraw.col("#ffb3b3"), HORIZONTAL_ALIGNMENT_CENTER, 3)
	var boss_bg := Panel.new()
	boss_bg.position = Vector2(13, 30)
	boss_bg.size = Vector2(514, 16)
	boss_bg.add_theme_stylebox_override("panel", style(RLDraw.col("#1a1012"), 7, RLDraw.col("#6b2a2a"), 2))
	boss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_child(boss_bg)
	boss_fill = ColorRect.new()
	boss_fill.position = Vector2(15, 32)
	boss_fill.size = Vector2(510, 12)
	boss_fill.color = RLDraw.col("#d63030")
	boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_child(boss_fill)
	# --- weapon slots (bottom-centre)
	for i in 2:
		var x := RLData.VIEW_W * 0.5 - 238.0 + i * 244.0
		var panel := _panel(Rect2(x, 648, 232, 58), Color(0.055, 0.047, 0.086, 0.92), 10, RLDraw.col("#3a3446"), 2)
		var icon := IconBox.new()
		icon.position = Vector2(7, 7)
		icon.size = Vector2(44, 44)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_bg := Panel.new()
		icon_bg.position = icon.position
		icon_bg.size = icon.size
		icon_bg.add_theme_stylebox_override("panel", style(RLDraw.col("#15121f"), 8))
		icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon_bg)
		panel.add_child(icon)
		var name_l := _label(panel, Rect2(62, 8, 160, 20), "", 14, Color.WHITE)
		var rar_l := _label(panel, Rect2(62, 30, 162, 16), "", 11, Color(0.8, 0.8, 0.8))
		_label(panel, Rect2(204, 2, 24, 14), str(i + 1), 10, RLDraw.col("#8a8496"), HORIZONTAL_ALIGNMENT_RIGHT)
		slots.append({"panel": panel, "icon": icon, "name": name_l, "rar": rar_l})
	# --- messages
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", style(Color(0.055, 0.047, 0.086, 0.92), 8, RLDraw.col("#4a4358"), 1))
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 15)
	toast_label.add_theme_color_override("font_color", Color(0.93, 0.9, 0.85))
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(toast_label)
	add_child(toast_panel)
	toast_panel.visible = false
	banner_label = _label(self, Rect2(0, 186, RLData.VIEW_W, 64), "", 44, RLDraw.col("#f3cf7a"), HORIZONTAL_ALIGNMENT_CENTER, 6)
	banner_label.add_theme_font_override("font", RLMenu.serif_font())
	banner_label.visible = false
	hint_label = _label(self, Rect2(0, 616, RLData.VIEW_W, 20), "", 13, Color(0.93, 0.9, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 4)
	hint_label.visible = false
	_label(self, Rect2(24, 674, 370, 40), "WASD — движение · ЛКМ — атака · Пробел — способность\nQ / 1 / 2 — оружие · E — взаимодействие · Esc — пауза · M — звук", 11, RLDraw.col("#8a8496"))
	# --- tooltip
	tooltip = PanelContainer.new()
	tooltip.add_theme_stylebox_override("panel", style(Color(0.04, 0.03, 0.06, 0.95), 8, RLDraw.col("#555555"), 2))
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text = RichTextLabel.new()
	tooltip_text.bbcode_enabled = true
	tooltip_text.fit_content = true
	tooltip_text.custom_minimum_size = Vector2(252, 0)
	tooltip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text.add_theme_font_size_override("normal_font_size", 13)
	tooltip_text.add_theme_font_size_override("bold_font_size", 15)
	tooltip.add_child(tooltip_text)
	add_child(tooltip)
	tooltip.visible = false

func set_portrait(cls: String) -> void:
	portrait.cls = cls
	portrait.sprite.cls = cls
	portrait.sprite.queue_redraw()
	portrait.queue_redraw()

func update(dt: float) -> void:
	minimap.queue_redraw()
	var p: Dictionary = game.player
	if p.is_empty():
		return
	var c: Dictionary = RLData.CLASSES[p.cls]
	hp_fill.size.x = 224.0 * clampf(float(p.hp) / float(p.max_hp), 0.0, 1.0)
	hp_text.text = "%d / %d" % [ceili(p.hp), p.max_hp]
	var k := 1.0 - clampf(p.ab_cd / float(c.ability_cd), 0.0, 1.0)
	ab_fill.size.x = 224.0 * k
	ab_fill.color = RLDraw.col("#5fd35f") if k >= 1.0 else RLDraw.col("#2a7fd8")
	ab_text.text = "%s · Пробел" % c.ability if k >= 1.0 else "%s · %.1f с" % [c.ability, p.ab_cd]
	if game.hud_dirty:
		game.hud_dirty = false
		_refresh_slots()
		if not game.room.is_empty():
			dungeon_label.text = "%s · %s" % [RLData.dungeon(game.dungeon_idx).name, "Глубина %d" % game.depth]
			var names := {"start": "Начальный зал", "combat": "Комната", "treasure": "Сокровищница", "boss": "Логово босса"}
			room_label.text = "%s · посещено %d из %d" % [names.get(game.room.type, ""), game.dungeon.rooms.filter(func(r): return r.visited).size(), game.dungeon.rooms.size()]
	# boss bar
	var boss = null
	if not game.room.is_empty() and game.state != "idle":
		for e in game.room.enemies:
			if e.kind == "boss" and not e.dead:
				boss = e
	boss_panel.visible = boss != null
	if boss != null:
		boss_name.text = "%s%s" % [RLData.dungeon(game.dungeon_idx).boss, " · Ярость" if boss.phase > 1 else ""]
		boss_fill.size.x = 510.0 * clampf(boss.hp / boss.max_hp, 0.0, 1.0)
	# toast / banner
	if not game.toast.is_empty():
		if game.toast.text != _last_toast:
			_last_toast = game.toast.text
			toast_label.text = game.toast.text
		toast_panel.visible = true
		toast_panel.position = Vector2(RLData.VIEW_W * 0.5 - toast_panel.size.x * 0.5, 112)
		toast_panel.modulate.a = minf(1.0, game.toast.t / 0.25)
	else:
		toast_panel.visible = false
		_last_toast = ""
	banner_label.visible = not game.banner.is_empty()
	if banner_label.visible:
		banner_label.text = game.banner.text
		banner_label.modulate.a = minf(1.0, game.banner.t / 0.4)
	# interact hint + tooltip
	var hint := ""
	var tip = null
	if game.state == "play" and game.trans.is_empty():
		var n: Dictionary = game.nearest_interact()
		if n.kind == "chest":
			hint = "[E] Открыть сундук" if game.room.cleared else "Сундук заперт — сначала убейте врагов"
		elif n.kind == "weapon":
			hint = "[E] Взять оружие"
			tip = n.obj
		else:
			var bd := 110.0
			for it in game.room.items:
				if it.kind != "weapon":
					continue
				var d: float = p.pos.distance_to(it.pos)
				if d < bd:
					bd = d
					tip = it
	hint_label.visible = hint != ""
	hint_label.text = hint
	tooltip.visible = tip != null
	if tip != null:
		var w: Dictionary = tip.w
		var rc := RLDraw.col(RLData.RARITIES[w.rarity].color)
		if w.uid != _tip_uid:
			_tip_uid = w.uid
			var hex: String = RLData.RARITIES[w.rarity].color
			var bb := "[b]%s[/b]\n[color=%s]%s оружие[/color]" % [w.name, hex, RLData.RARITIES[w.rarity].name]
			for line in RLData.weapon_stat_lines(w):
				bb += "\n" + line
			if not w.mods.is_empty():
				bb += "\n"
			for m in w.mods:
				bb += "\n[color=#9ad0ff]◆ %s[/color]" % RLData.MOD_DESC[m]
			bb += "\n[color=#8a8496]E — взять (заменит активное оружие, если оба слота заняты)[/color]"
			tooltip_text.text = bb
			tooltip.add_theme_stylebox_override("panel", style(Color(0.04, 0.03, 0.06, 0.95), 8, rc, 2))
		var sp: Vector2 = tip.pos - game.cam
		var tw := 280.0
		var th: float = tooltip.size.y
		var left: float = sp.x + 48.0 if sp.x + 48.0 + tw <= RLData.VIEW_W - 8.0 else sp.x - 48.0 - tw
		tooltip.position = Vector2(clampf(left, 8.0, RLData.VIEW_W - tw - 8.0), clampf(sp.y - 40.0, 8.0, RLData.VIEW_H - th - 8.0))

func _refresh_slots() -> void:
	var p: Dictionary = game.player
	for i in 2:
		var s: Dictionary = slots[i]
		var w = p.weapons[i]
		var active: bool = p.active == i and w != null
		s.panel.add_theme_stylebox_override("panel", style(Color(0.055, 0.047, 0.086, 1.0 if active else 0.6), 10, RLDraw.col("#d9a441") if active else RLDraw.col("#3a3446"), 2))
		s.panel.position.y = 644.0 if active else 648.0
		if w != null:
			s.icon.arch = w.arch
			s.icon.color = w.color
			s.icon.accent = RLData.RARITIES[w.rarity].color
			s.icon.queue_redraw()
			s.name.text = w.name
			s.name.add_theme_color_override("font_color", RLDraw.col(RLData.RARITIES[w.rarity].color))
			s.rar.text = RLData.RARITIES[w.rarity].name
		else:
			s.icon.arch = ""
			s.icon.queue_redraw()
			s.name.text = "Пусто"
			s.name.add_theme_color_override("font_color", RLDraw.col("#777777"))
			s.rar.text = "найдите оружие в сундуке"
