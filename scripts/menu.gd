class_name RLMenu
extends CanvasLayer
## Title screen with hero selection, pause screen and end-of-run screen (all built in code).

signal start_requested(cls: String)
signal resume_requested
signal menu_requested
signal next_requested

static var _serif: Font = null

var game: RLGame
var selected := "knight"
var cards := {}
var menu_root: Control
var pause_root: Control
var end_root: Control
var end_title: Label
var end_sub: Label
var end_stats: GridContainer
var btn_next: Button

static func serif_font() -> Font:
	if _serif == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "Noto Serif", "Liberation Serif"])
		_serif = f
	return _serif

func setup(g: RLGame) -> void:
	game = g
	layer = 20
	_build_menu()
	_build_pause()
	_build_end()
	show_menu()

func _dim(alpha: float) -> Control:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.035, 0.07, alpha)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	return bg

func _label(parent: Node, text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER, serif: bool = false, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if serif:
		l.add_theme_font_override("font", serif_font())
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.93, 0.9, 0.85) if not primary else RLDraw.col("#f3cf7a"))
	b.add_theme_color_override("font_hover_color", RLDraw.col("#f3cf7a"))
	b.add_theme_stylebox_override("normal", RLHud.style(RLDraw.col("#3a2a0c") if primary else RLDraw.col("#1d1928"), 10, RLDraw.col("#d9a441") if primary else RLDraw.col("#5a5268"), 2))
	b.add_theme_stylebox_override("hover", RLHud.style(RLDraw.col("#4a3610") if primary else RLDraw.col("#262130"), 10, RLDraw.col("#f3cf7a"), 2))
	b.add_theme_stylebox_override("pressed", RLHud.style(RLDraw.col("#2a1f08") if primary else RLDraw.col("#15121d"), 10, RLDraw.col("#d9a441"), 2))
	parent.add_child(b)
	return b

# ------------------------------------------------------------------ title screen
func _build_menu() -> void:
	menu_root = _dim(1.0)
	var bg2 := TextureRect.new()
	# soft radial vignette drawn with the shared glow texture, inverted (dark edges)
	bg2.texture = RLDraw.glow_tex()
	bg2.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg2.stretch_mode = TextureRect.STRETCH_SCALE
	bg2.modulate = Color(0.1, 0.09, 0.15, 1.0)
	bg2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(bg2)
	var box := VBoxContainer.new()
	box.position = Vector2(140, 22)
	box.size = Vector2(1000, 680)
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(box)
	_label(box, "ГЛУБИНЫ ПОДЗЕМЕЛЬЯ", 50, RLDraw.col("#f3cf7a"), HORIZONTAL_ALIGNMENT_CENTER, true, 6)
	_label(box, "2D-рогалик · Выберите героя", 16, RLDraw.col("#9a93a8"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	for cls in ["knight", "mage", "demon"]:
		row.add_child(_make_card(cls))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(btn_row)
	var start := _button(btn_row, "Спуститься в подземелье", true)
	start.custom_minimum_size = Vector2(320, 48)
	start.pressed.connect(func(): start_requested.emit(selected))
	_label(box, "WASD — движение · ЛКМ — атака · Пробел — способность · Q / 1 / 2 — смена оружия · E — сундуки и оружие · Esc — пауза · M — звук", 12, RLDraw.col("#8a8496"))
	_label(box, "Два подземелья: Забытые катакомбы (Костяной король) и Кристальные гроты (Ледяная королева). 24 типа оружия в пяти редкостях.", 12, RLDraw.col("#6f6a80"))

func _make_card(cls: String) -> Button:
	var c: Dictionary = RLData.CLASSES[cls]
	var b := Button.new()
	b.custom_minimum_size = Vector2(318, 418)
	b.focus_mode = Control.FOCUS_NONE
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_top = 12
	v.offset_right = -16
	v.offset_bottom = -12
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var port := RLHud.Portrait.new()
	port.cls = cls
	port.sprite.cls = cls
	port.custom_minimum_size = Vector2(96, 96)
	port.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(port)
	_label(v, c.name, 26, RLDraw.col("#f3cf7a"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_label(v, c.tag.to_upper(), 12, RLDraw.col("#f3cf7a"))
	var desc := _label(v, c.desc, 13, RLDraw.col("#cfc8bb"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 56)
	_label(v, "Здоровье: %d   ·   Скорость: %d   ·   Броня: %d%%" % [c.hp, c.speed, int(c.armor * 100.0)], 12, RLDraw.col("#9a93a8"))
	_label(v, "Оружие: " + RLData.NAMES[c.start_weapon[0]][0], 12, RLDraw.col("#b8b0a3"))
	var ab := _label(v, "Способность: " + c.ability_desc, 12, RLDraw.col("#b8b0a3"))
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pas := _label(v, "Пассивно: " + c.passive, 12, RLDraw.col("#b8b0a3"))
	pas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cards[cls] = b
	b.pressed.connect(func(): select(cls))
	return b

func select(cls: String) -> void:
	selected = cls
	for k in cards:
		var on: bool = k == cls
		var b: Button = cards[k]
		b.add_theme_stylebox_override("normal", RLHud.style(RLDraw.col("#12101c") if not on else RLDraw.col("#1c1730"), 14, RLDraw.col("#d9a441") if on else RLDraw.col("#3a3446"), 2))
		b.add_theme_stylebox_override("hover", RLHud.style(RLDraw.col("#1a1628"), 14, RLDraw.col("#7a6f90"), 2))
		b.add_theme_stylebox_override("pressed", RLHud.style(RLDraw.col("#0f0d18"), 14, RLDraw.col("#d9a441"), 2))

# ------------------------------------------------------------------ pause / end screens
func _build_pause() -> void:
	pause_root = _dim(0.78)
	var box := VBoxContainer.new()
	box.position = Vector2(RLData.VIEW_W * 0.5 - 300.0, 250)
	box.size = Vector2(600, 240)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_root.add_child(box)
	_label(box, "ПАУЗА", 44, RLDraw.col("#f3cf7a"), HORIZONTAL_ALIGNMENT_CENTER, true, 5)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var resume := _button(row, "Продолжить", true)
	resume.pressed.connect(func(): resume_requested.emit())
	var quit := _button(row, "В меню", false)
	quit.pressed.connect(func(): menu_requested.emit())
	_label(box, "WASD — движение · ЛКМ — атака · Пробел — способность · Q / 1 / 2 — оружие · E — взаимодействие · M — звук", 12, RLDraw.col("#8a8496"))
	pause_root.visible = false

func _build_end() -> void:
	end_root = _dim(0.86)
	var box := VBoxContainer.new()
	box.position = Vector2(RLData.VIEW_W * 0.5 - 300.0, 120)
	box.size = Vector2(600, 500)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_root.add_child(box)
	end_title = _label(box, "", 46, RLDraw.col("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER, true, 5)
	end_sub = _label(box, "", 15, RLDraw.col("#b8b0a3"))
	end_stats = GridContainer.new()
	end_stats.columns = 3
	end_stats.add_theme_constant_override("h_separation", 12)
	end_stats.add_theme_constant_override("v_separation", 12)
	end_stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	end_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(end_stats)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	btn_next = _button(row, "", true)
	btn_next.pressed.connect(func(): next_requested.emit())
	var quit := _button(row, "В меню", false)
	quit.pressed.connect(func(): menu_requested.emit())
	end_root.visible = false

func show_menu() -> void:
	menu_root.visible = true
	pause_root.visible = false
	end_root.visible = false
	visible = true
	select(selected)

func show_pause() -> void:
	menu_root.visible = false
	pause_root.visible = true
	end_root.visible = false
	visible = true

## Final victory (all dungeons cleared) or a defeat.
func show_end(won: bool, final: bool) -> void:
	menu_root.visible = false
	pause_root.visible = false
	end_root.visible = true
	visible = true
	var g := game
	var s: Dictionary = g.stats
	end_title.text = "Все подземелья пройдены!" if final else ("Подземелье пройдено!" if won else "Вы пали в бою")
	end_title.add_theme_color_override("font_color", RLDraw.col("#ffd166") if won else RLDraw.col("#ff6b6b"))
	var th := RLData.dungeon(g.dungeon_idx)
	if final:
		end_sub.text = "%s и %s повержены. Катакомбы и гроты очищены — отважный %s возвращается на поверхность." % [RLData.DUNGEONS[0].boss, RLData.DUNGEONS[1].boss, RLData.CLASSES[g.player.cls].name]
	elif won:
		end_sub.text = "%s %s. Дальше вас ждут %s." % [th.boss, th.boss_verb, RLData.dungeon(g.dungeon_idx + 1).name]
	else:
		end_sub.text = "%s, глубина %d · герой: %s" % [th.name, g.depth, RLData.CLASSES[g.player.cls].name]
	for c in end_stats.get_children():
		c.queue_free()
	var cells: Array = [[str(s.kills), "Убито врагов"], [str(roundi(s.dmg)), "Нанесено урона"], [_fmt_time(s.time), "Время в подземельях"],
		["%d / %d" % [g.dungeon.rooms.filter(func(r): return r.visited).size(), g.dungeon.rooms.size()], "Комнаты посещены"], [str(s.found), "Оружия найдено"], [str(s.boss_kills), "Боссов побеждено"]]
	for cell in cells:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", RLHud.style(Color(0.08, 0.07, 0.125, 0.9), 10, RLDraw.col("#3a3446"), 1))
		panel.custom_minimum_size = Vector2(170, 64)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(v)
		_label(v, cell[0], 26, RLDraw.col("#f3cf7a"))
		_label(v, cell[1], 12, RLDraw.col("#9a93a8"))
		end_stats.add_child(panel)
	btn_next.text = "Новая игра" if final else ("Дальше: %s" % RLData.dungeon(g.dungeon_idx + 1).name if won else "Попробовать снова")

func hide_all() -> void:
	visible = false

func _fmt_time(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]
