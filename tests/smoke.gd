extends SceneTree
## Headless smoke test. Run from the project folder:
##   godot --headless --path . --script res://tests/smoke.gd                  (logic checks + short bot runs)
##   RL_FULL=1 godot --headless --path . --script res://tests/smoke.gd        (also: full bot campaigns for all heroes)

var fails := 0
var checks := 0

var _started := false

## SceneTree script: nodes only become ready after the first frame starts, so the checks run from _process.
func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run_all()
		return true
	return false

func _run_all() -> void:
	print("TEST STARTED")
	randomize()
	var full := OS.get_environment("RL_FULL") != ""
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game: RLGame = main.game
	var hud = main.hud
	var arches: Array = RLData.ARCH.keys()

	# ---------- 1. weapon table ----------
	var names := {}
	for a in arches:
		for r in 5:
			var w: Dictionary = RLData.make_weapon(a, r)
			names[w.name] = true
			check(w.dmg > 0 and w.cd > 0, "weapon %s/%d stats" % [a, r])
			check(w.mods.size() == [0, 1, 1, 2, 3][r], "mods count %s/%d = %d" % [a, r, w.mods.size()])
			check(w.uid > 0, "weapon uid %s/%d" % [a, r])
	check(names.size() == arches.size() * 5, "weapon names unique: %d of %d" % [names.size(), arches.size() * 5])
	check(RLData.DUNGEONS.size() == 2, "two dungeons defined")

	# ---------- 2. every class fires every weapon ----------
	for cls in ["knight", "mage", "demon"]:
		main.start_game(cls)
		check(game.state == "play" and not game.room.is_empty() and not game.player.is_empty(), "%s: started" % cls)
		check(game.player.weapons[0].rarity == 0, "%s: starting weapon" % cls)
		check(game.player.pos == RLDungeon.room_center(game.dungeon.start), "%s: starts at room centre" % cls)
		var combat: Dictionary = game.dungeon.rooms.filter(func(r): return r.type == "combat")[0]
		game.enter_room(combat, "")
		game.test_mode = true
		var p: Dictionary = game.player
		var total := 0.0
		for a in arches:
			for r in 5:
				var w: Dictionary = RLData.make_weapon(a, r)
				p.weapons = [w, null]
				p.active = 0
				p.cd = 0.0
				var room2 := {"gx": combat.gx, "gy": combat.gy, "type": "combat", "depth": 3, "enemies": [], "chests": [], "items": [], "obstacles": [], "portal": null, "visited": true, "cleared": false, "spawned": false}
				game._spawn_enemies(room2, p.pos)
				for e in room2.enemies:
					e.spawn_t = 0.0
					var ang := randf_range(0.0, TAU)
					var dd := randf_range(60.0, 210.0)
					e.pos = p.pos + Vector2.from_angle(ang) * dd
					e.hp = 500.0
					e.max_hp = 500.0
				combat.enemies = room2.enemies
				var dummy: Dictionary = combat.enemies[0]
				var dd2: float = 60.0 if (w.type == "melee" or w.type == "thrust") else (130.0 if w.type == "lob" else (70.0 if w.type == "orbit" else 110.0))
				var md: float = 170.0 if w.type == "lob" else 200.0
				var d0: float = game.stats.dmg
				frames(game, hud, 120, func(i):
					var ang: float = i * 0.004
					game.test_aim = p.pos + Vector2.from_angle(ang) * md
					game.test_down = true
					dummy.pos = p.pos + Vector2.from_angle(ang) * dd2
					dummy.hp = 500.0
					dummy.k = Vector2.ZERO
					p.inv = 5.0
					p.hp = p.max_hp)
				var dealt: float = game.stats.dmg - d0
				total += dealt
				if dealt <= 0.0:
					check(false, "%s %s/%d (%s) dealt no damage" % [cls, a, r, w.name])
		check(total > 0.0, "%s: total damage" % cls)
		print("%s: all %d weapons fired, total dmg %d" % [cls, arches.size() * 5, int(total)])
		# ability + weapon pickup / swap
		p.ab_cd = 0.0
		game.use_ability()
		frames(game, hud, 30)
		check(p.ab_cd > 0.0, "%s: ability cooldown" % cls)
		var w2: Dictionary = RLData.make_weapon("nova", 3)
		combat.items.append({"kind": "weapon", "pos": p.pos + Vector2(5, 5), "w": w2, "t": 0.0})
		game.interact()
		check(p.weapons[1] == w2 and p.active == 1, "%s: pickup into empty slot" % cls)
		var w3: Dictionary = RLData.make_weapon("bomb", 2)
		combat.items.append({"kind": "weapon", "pos": p.pos + Vector2(5, 5), "w": w3, "t": 0.0})
		game.interact()
		check(p.weapons[1] == w3 and combat.items.any(func(it): return it.get("w", {}) == w2), "%s: swap drops old weapon" % cls)
		# orbit blades follow the active weapon without errors
		var w4: Dictionary = RLData.make_weapon("orbit", 2)
		p.weapons = [w4, null]
		p.active = 0
		frames(game, hud, 60, func(i): game.test_down = true)
		check(not p.orbit.is_empty() and p.orbit.w == w4, "%s: orbit blades created" % cls)

	# ---------- 3. doors, chests, both bosses, campaign flow, death ----------
	game.test_mode = true
	main.start_game("knight")
	var p: Dictionary = game.player
	var start: Dictionary = game.dungeon.start
	check(start.cleared, "start room cleared")
	var types: Array = game.dungeon.rooms.map(func(r): return r.type)
	check(types.count("treasure") >= 1, "has treasure room")
	check(types.count("boss") == 1, "has exactly one boss room")
	var next = game.dungeon.rooms.filter(func(r): return absi(r.gx - start.gx) + absi(r.gy - start.gy) == 1)[0]
	var mv := Vector2(signi(next.gx - start.gx), signi(next.gy - start.gy))
	game.test_move = mv
	var cnt := {"trans": false, "max": 0}
	game.test_down = false
	frames(game, hud, 320, func(i):
		if not game.trans.is_empty():
			cnt.trans = true)
	check(cnt.trans and game.room.gx == next.gx and game.room.gy == next.gy and game.trans.is_empty(), "transition through door")
	check(next.visited and next.enemies.size() > 0, "enemies spawned in next room")
	check(not next.cleared, "room with enemies not cleared")
	var before: Vector2 = RLDungeon.room_center(game.room)
	frames(game, hud, 60)
	check(game.room.gx == next.gx and game.room.gy == next.gy, "cannot leave uncleared room")
	game.test_move = Vector2.ZERO
	# chest
	var treas: Dictionary = game.dungeon.rooms.filter(func(r): return r.type == "treasure")[0]
	game.enter_room(treas, "")
	var ch: Dictionary = treas.chests[0]
	p.pos = Vector2(ch.x, ch.y + 20.0)
	game.interact()
	check(not ch.opened, "chest locked while guards alive")
	for e in treas.enemies:
		e.spawn_t = 0.0
		game.hit_enemy(e, 9999.0, {})
	frames(game, hud, 5)
	check(treas.cleared, "treasure room cleared after guards die")
	game.interact()
	check(ch.opened, "chest opens")
	check(treas.items.any(func(it): return it.kind == "weapon"), "chest dropped a weapon")
	frames(game, hud, 10)
	var dropped = treas.items.filter(func(it): return it.kind == "weapon")[0]
	p.pos = dropped.pos + Vector2(0, 5)
	game.interact()
	check(p.weapons[1] == dropped.w, "picked up chest weapon")

	var ended := {"count": 0, "won": false}
	game.ended.connect(func(w):
		ended.count += 1
		ended.won = w)
	for didx in 2:
		if didx == 1:
			main.next_run()
			check(game.dungeon_idx == 1 and game.state == "play" and game.depth == 2, "next dungeon starts")
			check(game.room.gx == game.dungeon.start.gx and game.room.gy == game.dungeon.start.gy, "player in the new start room")
		var boss_room: Dictionary = game.dungeon.boss_room
		check(boss_room.type == "boss", "dungeon %d has boss room" % didx)
		game.enter_room(boss_room, "")
		var boss = null
		for e in boss_room.enemies:
			if e.kind == "boss":
				boss = e
		check(boss != null and boss.type == RLData.dungeon(didx).boss_type, "boss %s spawned" % RLData.dungeon(didx).boss_type)
		var states := {}
		var bcnt := {"max": 0, "haz": 0}
		game.test_down = false
		frames(game, hud, 60 * 20, func(i):
			p.inv = 5.0
			p.hp = p.max_hp
			game.test_move = Vector2.ZERO
			bcnt.max = maxi(bcnt.max, game.projs.size())
			bcnt.haz = maxi(bcnt.haz, game.hazards.size())
			states[boss.state + ":" + boss.cast_kind] = true)
		check(bcnt.max > 10, "boss %d fires patterns (max %d)" % [didx, bcnt.max])
		if didx == 1:
			check(bcnt.haz > 0, "ice queen raises ice spikes")
		print("dungeon %d boss states: %s" % [didx, ", ".join(states.keys())])
		game.hit_enemy(boss, boss.max_hp * 0.6, {})
		frames(game, hud, 10)
		check(boss.phase == 2, "boss %d enters phase 2 (phase=%d hp=%.0f state=%s dead=%s)" % [didx, boss.phase, boss.hp, game.state, boss.dead])
		game.hit_enemy(boss, boss.max_hp * 0.4, {})
		frames(game, hud, 10)
		check(boss.dead and boss_room.cleared and boss_room.portal != null, "boss %d dies, portal appears" % didx)
		var drop = boss_room.items.filter(func(it): return it.kind == "weapon")[0]
		check(drop.w.rarity >= 2, "boss %d drops special+ weapon (got %d)" % [didx, drop.w.rarity])
		check(boss_room.items.filter(func(it): return it.kind == "heart").size() == 2, "boss drops hearts")
		p.pos = boss_room.portal.pos
		frames(game, hud, 5)
		check(game.state == "win", "entering portal wins dungeon %d" % didx)
		check(ended.count == didx + 1 and ended.won, "ended(true) emitted for dungeon %d" % didx)
		check(menu_visible(main, "end"), "end screen shown after dungeon %d" % didx)
	main.next_run()
	check(game.dungeon_idx == 0 and game.depth == 1 and game.state == "play", "new game after final victory")
	# death
	var r2: Dictionary = game.dungeon.rooms.filter(func(r): return r.type == "combat")[0]
	game.enter_room(r2, "")
	p = game.player
	var e0: Dictionary = r2.enemies[0]
	game.test_down = false
	p.hp = 1
	p.inv = 0.0
	for i in 600:
		if game.state != "play":
			break
		e0.pos = p.pos
		e0.spawn_t = 0.0
		game.step(1.0 / 60.0)
	check(game.state == "dying" or game.state == "dead", "death triggers (state %s)" % game.state)
	frames(game, hud, 90)
	check(game.state == "dead" and not ended.won and ended.count == 3, "death screen after dying animation")
	main.next_run()
	check(game.state == "play" and game.depth == 1, "retry after death")
	main.to_menu()
	check(game.state == "idle" and menu_visible(main, "menu"), "back to menu")

	# ---------- 4. random play (no errors, visits rooms) ----------
	for cls in ["knight", "mage", "demon"]:
		main.start_game(cls)
		var kills0: int = game.stats.kills
		var dirs := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]
		frames(game, hud, 60 * 120, func(i):
			if i % 45 == 0:
				if game.room.cleared:
					var nb: Array = game.dungeon.rooms.filter(func(r): return absi(r.gx - game.room.gx) + absi(r.gy - game.room.gy) == 1)
					var n: Dictionary = nb.pick_random()
					var c := RLDungeon.room_center(game.room)
					if n.gx != game.room.gx:
						game.test_move = Vector2(0, signf(c.y - game.player.pos.y)) if absf(game.player.pos.y - c.y) > 12.0 else Vector2(signf(n.gx - game.room.gx), 0)
					else:
						game.test_move = Vector2(signf(c.x - game.player.pos.x), 0) if absf(game.player.pos.x - c.x) > 12.0 else Vector2(0, signf(n.gy - game.room.gy))
				else:
					game.test_move = dirs.pick_random()
					if randf() < 0.5:
						game.test_move += dirs.pick_random()
			var ang: float = i * 0.05
			game.test_aim = game.player.pos + Vector2.from_angle(ang) * 220.0
			game.test_down = true
			if i % 150 == 0:
				game.use_ability()
			if i % 400 == 0:
				game.interact()
			if game.player.hp < game.player.max_hp * 0.5:
				game.player.hp = game.player.max_hp)
		print("%s: 120s random play -> kills %d, rooms %d/%d, scene %s" % [cls, game.stats.kills - kills0, game.dungeon.rooms.filter(func(r): return r.visited).size(), game.dungeon.rooms.size(), game.state])
		check(game.dungeon.rooms.filter(func(r): return r.visited).size() > 1, "%s: random play visited several rooms" % cls)

	# ---------- 5. bot campaigns ----------
	var heroes: Array = ["knight"] if not full else ["knight", "mage", "demon"]
	var runs: int = 2 if not full else 3
	for cls in heroes:
		var wins := 0
		for run in runs:
			var res := bot_campaign(main, game, cls, 1200)
			if res.won:
				wins += 1
			print("%s campaign %d: %s  time=%ds dungeons=%d kills=%d lost=%dhp found=%d weapons=%s" % [cls, run + 1, "WON" if res.won else ("died" if res.died else "timeout"), int(res.time), res.dungeons, res.kills, int(res.lost), res.found, res.weapons])
		print("%s: %d/%d campaigns won" % [cls, wins, runs])
		check(wins > 0, "%s bot wins at least one campaign" % cls)

	print("")
	print("checks: %d" % checks)
	if fails == 0:
		print("ALL CHECKS PASSED")
	else:
		print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", msg)

func menu_visible(main, which: String) -> bool:
	var menu = main.menu
	return menu.visible and menu.get(which + "_root").visible

func frames(game: RLGame, hud, n: int, each: Callable = Callable()) -> void:
	for i in n:
		if not each.is_null():
			each.call(i)
		game.step(1.0 / 60.0)
		hud.update(1.0 / 60.0)

func bfs_path(dungeon: Dictionary, from: Dictionary, to: Dictionary) -> Array:
	var q: Array = [from]
	var prev := {}
	prev[RLDungeon.key(from.gx, from.gy)] = null
	while not q.is_empty():
		var r: Dictionary = q.pop_front()
		if r.gx == to.gx and r.gy == to.gy:
			break
		for d in RLData.DIRS:
			var n = RLDungeon.neighbor(dungeon, r, d)
			if n != null and not prev.has(RLDungeon.key(n.gx, n.gy)):
				prev[RLDungeon.key(n.gx, n.gy)] = r
				q.append(n)
	var path: Array = []
	var cur = to
	while cur != null and not (cur.gx == from.gx and cur.gy == from.gy):
		path.push_front(cur)
		cur = prev.get(RLDungeon.key(cur.gx, cur.gy), null)
	return path

## Plays both dungeons with a simple "human-like" bot: aims at the nearest enemy, keeps weapon range, opens chests,
## takes better weapons, walks rooms via the map and enters the portal. Returns summary statistics.
func bot_campaign(main, game: RLGame, cls: String, max_seconds: int) -> Dictionary:
	main.start_game(cls)
	game.test_mode = true
	var res := {"won": false, "died": false, "time": 0.0, "dungeons": 1, "kills": 0, "lost": 0.0, "found": 0, "weapons": ""}
	var ended := {"count": 0, "won": false}
	game.ended.connect(func(w):
		ended.count += 1
		ended.won = w)
	var f := 0
	var max_frames: int = max_seconds * 60
	while f < max_frames:
		var p: Dictionary = game.player
		var last_hp: int = p.hp
		var stuck_t := 0
		var last_pos: Vector2 = p.pos
		var side_t := 0
		var side := 1.0
		var ended0: int = ended.count
		while f < max_frames and game.state == "play" and ended.count == ended0:
			f += 1
			var move := Vector2.ZERO
			if not game.trans.is_empty():
				game.step(1.0 / 60.0)
				continue
			var enemies: Array = game.room.enemies.filter(func(e): return not e.dead)
			if not enemies.is_empty():
				var t = null
				var bd := 1e9
				for e in enemies:
					if e.spawn_t > 0.0:
						continue
					var d: float = p.pos.distance_to(e.pos)
					if d < bd:
						bd = d
						t = e
				if t != null:
					game.test_aim = t.pos
					game.test_down = true
					var a: float = (t.pos - p.pos).angle()
					var w = p.weapons[p.active]
					var melee: bool = w.type in ["melee", "thrust", "orbit"]
					var reach: float = w.radius if w.type == "orbit" else (w.length if w.type == "thrust" else w.get("range", 80.0))
					var keep: float = (t.r + reach * 0.85) if melee else 230.0
					if bd > keep:
						move = Vector2.from_angle(a)
					elif bd < keep - 40.0:
						move = Vector2.from_angle(a + PI)
					for pr in game.projs:
						if pr.owner == "enemy" and p.pos.distance_to(pr.pos) < 90.0:
							move += Vector2(-sin(pr.v.angle()), cos(pr.v.angle())) * 1.5
					for h in game.hazards:
						if not h.get("done", false) and p.pos.distance_to(h.pos) < h.r + 10.0:
							move += (p.pos - h.pos).normalized() * 2.0
					if p.ab_cd <= 0.0 and bd < 110.0 and (melee or p.hp < p.max_hp * 0.6):
						game.use_ability()
				var other = p.weapons[1 - p.active]
				if other != null and other.rarity > p.weapons[p.active].rarity + 1:
					game.select_slot(1 - p.active)
			else:
				game.test_down = false
				var goal = null
				for it in game.room.items:
					if it.kind == "weapon" and (p.weapons[1] == null or it.w.rarity > p.weapons[p.active].rarity):
						goal = it
				for it in game.room.items:
					if goal == null and it.kind == "heart" and p.hp < p.max_hp * 0.7:
						goal = it
				for ch in game.room.chests:
					if goal == null and not ch.opened:
						goal = {"pos": Vector2(ch.x, ch.y), "chest": true}
				if game.room.portal != null:
					goal = game.room.portal
				if goal != null:
					var gp: Vector2 = goal.pos
					var d: float = p.pos.distance_to(gp)
					if d < 30.0 or (d < 50.0 and goal != game.room.portal):
						if goal != game.room.portal:
							game.interact()
					else:
						move = (gp - p.pos).normalized()
				else:
					var un: Array = game.dungeon.rooms.filter(func(r): return not r.visited and r.type != "boss")
					var target = null
					if not un.is_empty():
						var best_l := 1e9
						for r in un:
							var l: int = bfs_path(game.dungeon, game.room, r).size()
							if l < best_l:
								best_l = l
								target = r
					elif not game.dungeon.boss_room.visited:
						target = game.dungeon.boss_room
					if target != null:
						var path: Array = bfs_path(game.dungeon, game.room, target)
						if not path.is_empty():
							var nxt: Dictionary = path[0]
							var c := RLDungeon.room_center(game.room)
							if nxt.gx != game.room.gx:
								move = Vector2(0, signf(c.y - p.pos.y)) if absf(p.pos.y - c.y) > 12.0 else Vector2(signf(nxt.gx - game.room.gx), 0)
							else:
								move = Vector2(signf(c.x - p.pos.x), 0) if absf(p.pos.x - c.x) > 12.0 else Vector2(0, signf(nxt.gy - game.room.gy))
			if f % 60 == 0:
				if p.pos.distance_to(last_pos) < 8.0 and move != Vector2.ZERO:
					stuck_t += 1
				else:
					stuck_t = 0
				last_pos = p.pos
				if stuck_t >= 2:
					side_t = 90
					side = 1.0 if randf() < 0.5 else -1.0
					stuck_t = 0
			if side_t > 0:
				side_t -= 1
				var tx: float = move.x
				move = Vector2(-move.y * side, tx * side)
			game.test_move = move
			game.step(1.0 / 60.0)
			if OS.get_environment("RL_TRACE") != "" and f % 1800 == 0:
				var kinds := {}
				for e in game.room.enemies:
					if not e.dead:
						kinds[e.type] = kinds.get(e.type, 0) + 1
				print("    t=%ds room=%s@%d,%d cleared=%s enemies=%s p=%s hp=%d goal-move=%s" % [f / 60, game.room.type, game.room.gx, game.room.gy, game.room.cleared, kinds, p.pos, p.hp, move])
			if p.hp < last_hp:
				res.lost += last_hp - p.hp
			last_hp = p.hp
		if game.state == "win":
			if game.dungeon_idx < RLData.DUNGEONS.size() - 1:
				main.next_run()
				res.dungeons = 2
				continue
			res.won = true
			break
		elif game.state == "dying" or game.state == "dead":
			res.died = true
			break
		else:
			break
	res.time = game.stats.time
	res.kills = game.stats.kills
	res.found = game.stats.found
	var ws: Array = []
	for w in game.player.weapons:
		if w != null:
			ws.append("%s[%d]" % [w.name, w.rarity])
	res.weapons = " + ".join(ws)
	return res
