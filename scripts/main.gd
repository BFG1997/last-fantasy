extends Node
## Entry point: wires the game world, HUD, menus and audio together and routes keyboard input.

const ACTIONS := {"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D}

var game: RLGame
var hud: RLHud
var menu: RLMenu
var sfx_node: RLSfx

func _ready() -> void:
	randomize()
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = ACTIONS[a]
			InputMap.action_add_event(a, ev)
			var ev2 := InputEventKey.new()
			ev2.physical_keycode = {"move_up": KEY_UP, "move_down": KEY_DOWN, "move_left": KEY_LEFT, "move_right": KEY_RIGHT}[a]
			InputMap.action_add_event(a, ev2)
	sfx_node = RLSfx.new()
	add_child(sfx_node)
	game = RLGame.new()
	add_child(game)
	game.ended.connect(_on_ended)
	hud = RLHud.new()
	add_child(hud)
	hud.setup(game)
	hud.visible = false
	menu = RLMenu.new()
	add_child(menu)
	menu.setup(game)
	menu.start_requested.connect(start_game)
	menu.resume_requested.connect(resume_game)
	menu.menu_requested.connect(to_menu)
	menu.next_requested.connect(next_run)

func _process(_delta: float) -> void:
	while not game.audio_queue.is_empty():
		sfx_node.play(game.audio_queue.pop_front())
	hud.update(_delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game != null and game.state == "play":
		pause_game()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.physical_keycode)

func _handle_key(code: int) -> void:
	if game.state == "idle":
		if code == KEY_ENTER or code == KEY_SPACE:
			start_game(menu.selected)
		elif code == KEY_1:
			menu.select("knight")
		elif code == KEY_2:
			menu.select("mage")
		elif code == KEY_3:
			menu.select("demon")
		return
	if code == KEY_M:
		var m: bool = sfx_node.toggle_mute()
		game.toast_msg("Звук выключен" if m else "Звук включён", 1.5)
		return
	if code == KEY_ESCAPE or code == KEY_P:
		if game.state == "play":
			pause_game()
		elif game.state == "pause":
			resume_game()
		return
	if game.state != "play":
		return
	match code:
		KEY_SPACE:
			game.use_ability()
		KEY_Q:
			game.switch_weapon()
		KEY_1:
			game.select_slot(0)
		KEY_2:
			game.select_slot(1)
		KEY_E:
			game.interact()

# ------------------------------------------------------------------ flow
func start_game(cls: String) -> void:
	game.start_run(cls, 0, 1, false)
	hud.set_portrait(cls)
	hud.visible = true
	menu.hide_all()
	sfx_node.set_music(true)

func pause_game() -> void:
	if game.state != "play":
		return
	game.state = "pause"
	menu.show_pause()
	sfx_node.set_music(false)

func resume_game() -> void:
	if game.state != "pause":
		return
	game.state = "play"
	menu.hide_all()
	sfx_node.set_music(true)

func to_menu() -> void:
	game.state = "idle"
	game.visible = false
	hud.visible = false
	sfx_node.set_music(false)
	menu.show_menu()

func _on_ended(won: bool) -> void:
	var final: bool = won and game.dungeon_idx >= RLData.DUNGEONS.size() - 1
	if not won:
		hud.visible = false
	sfx_node.set_music(false)
	menu.show_end(won, final)

func next_run() -> void:
	if game.state == "win" and game.dungeon_idx < RLData.DUNGEONS.size() - 1:
		game.start_run(game.player.cls, game.dungeon_idx + 1, game.depth + 1, true)
		menu.hide_all()
		hud.visible = true
		sfx_node.set_music(true)
	else:
		start_game(game.player.cls)
