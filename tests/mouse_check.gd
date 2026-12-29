extends SceneTree
## Verifies real-mouse aiming (needs a display, not --headless):
##   DISPLAY=:99 godot --path . --rendering-driver opengl3 --script res://tests/mouse_check.gd
## Moves the OS mouse to known screen positions in rooms far from the origin and checks
## that the hero's aim points at the mouse.

var main
var phase := 0
var wait := 0
var fails := 0
var rooms: Array = []
var room_i := 0
var targets: Array = [Vector2(900, 360), Vector2(380, 200), Vector2(640, 650)]
var target_i := 0

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	wait = 20

func _process(_delta: float) -> bool:
	wait -= 1
	if wait > 0:
		return false
	var game = main.game
	match phase:
		0:
			main.start_game("knight")
			rooms = game.dungeon.rooms.filter(func(r): return r.gx != 0 or r.gy != 0)
			room_i = 0
			target_i = 0
			enter_next()
		1:
			if target_i >= targets.size():
				enter_next()
				return false
			Input.warp_mouse(targets[target_i])
			next(2, 5)
		2:
			var target: Vector2 = targets[target_i]
			var mw: Vector2 = game.mouse_world()
			var expected: Vector2 = target + game.cam
			var want: float = (expected - game.player.pos).angle()
			var err: float = absf(game.angle_diff(want, game.player.aim))
			var ok: bool = mw.distance_to(expected) < 3.0 and err < 0.05
			if not ok:
				fails += 1
			print("room@%d,%d mouse=%s world=%s expected=%s aim_err=%.3f %s" % [game.room.gx, game.room.gy, target, mw.round(), expected.round(), err, "OK" if ok else "FAIL"])
			target_i += 1
			phase = 1
			wait = 1
	return phase == 3  # quit() was requested: end the main loop

func enter_next() -> void:
	var game = main.game
	if room_i >= rooms.size():
		print("MOUSE CHECKS %s" % ("PASSED" if fails == 0 else "FAILED: %d" % fails))
		quit(1 if fails > 0 else 0)
		phase = 3
		return
	game.enter_room(rooms[room_i], "")
	for e in game.room.enemies:
		e.dead = true
	room_i += 1
	target_i = 0
	next(1, 5)

func next(ph: int, n: int) -> void:
	phase = ph
	wait = n
