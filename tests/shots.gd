extends SceneTree
## Screenshot tour for visual inspection (needs a display / virtual framebuffer, not --headless):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/shots.gd
## PNG files are written to the folder given by the RL_SHOTS environment variable.

var main
var step := 0
var wait := 0
var out := "/tmp/godot-shots"

func _initialize() -> void:
	out = OS.get_environment("RL_SHOTS")
	if out == "":
		out = "/tmp/godot-shots"
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	wait = 40

func _process(_delta: float) -> bool:
	wait -= 1
	if wait > 0:
		return false
	var game = main.game
	var hud = main.hud
	match step:
		0:
			shot("menu")
			main.start_game("knight")
			game.test_mode = true
			next(50)
		1:
			shot("start")
			game.enter_room(game.dungeon.rooms.filter(func(r): return r.type == "combat")[0], "")
			next(80)
		2:
			var e0 = game.room.enemies[0]
			game.test_aim = e0.pos
			game.test_down = true
			next(14)
		3:
			shot("combat")
			game.test_down = false
			var p = game.player
			game.room.items.append({"kind": "weapon", "pos": p.pos + Vector2(70, 10), "w": RLData.make_weapon("lightning", 4), "t": 0.0})
			game.room.items.append({"kind": "weapon", "pos": p.pos + Vector2(-90, 40), "w": RLData.make_weapon("staff", 2), "t": 0.0})
			game.room.items.append({"kind": "heart", "pos": p.pos + Vector2(-40, -60), "t": 0.0})
			p.weapons[1] = RLData.make_weapon("shotgun", 3)
			game.hud_dirty = true
			next(30)
		4:
			shot("tooltip")
			game.enter_room(game.dungeon.boss_room, "")
			game.test_aim = game.player.pos + Vector2(0, -200)
			game.test_down = true
			next(170)
		5:
			shot("boss_king")
			game.test_down = false
			main.pause_game()
			next(12)
		6:
			shot("pause")
			main.resume_game()
			game._win_dungeon()
			next(12)
		7:
			shot("win")
			main.next_run()
			next(40)
		8:
			shot("caverns_start")
			game.enter_room(game.dungeon.rooms.filter(func(r): return r.type == "combat" and r.depth >= 2)[0], "")
			var e1 = game.room.enemies[0]
			game.test_aim = e1.pos
			game.test_down = true
			next(120)
		9:
			shot("caverns_combat")
			game.test_down = false
			game.enter_room(game.dungeon.boss_room, "")
			game.test_aim = game.player.pos + Vector2(0, -200)
			game.test_down = true
			next(260)
		10:
			shot("boss_queen")
			game.test_down = false
			main.start_game("demon")
			game.test_mode = true
			game.enter_room(game.dungeon.rooms.filter(func(r): return r.type == "treasure")[0], "")
			game.test_move = Vector2.RIGHT
			game.test_aim = game.player.pos + Vector2(200, 60)
			game.test_down = true
			game.use_ability()
			next(9)
		11:
			shot("demon")
			game.test_move = Vector2.ZERO
			game.test_down = false
			main.start_game("mage")
			game.test_mode = true
			var r = game.dungeon.rooms.filter(func(r2): return r2.type == "combat")[0]
			game.enter_room(r, "")
			game.use_ability()
			game.test_aim = game.player.pos + Vector2(160, -40)
			game.test_down = true
			next(10)
		12:
			shot("mage")
			game.test_down = false
			game._die()
			next(100)
		13:
			shot("dead")
			print("SHOTS DONE")
			quit(0)
	return false

func next(n: int) -> void:
	wait = n
	step += 1

func shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(out + "/" + name + ".png")
	print("saved ", name, " ", img.get_size())
