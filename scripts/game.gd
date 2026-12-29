class_name RLGame
extends Node2D
## The game world: simulation (fixed step) and rendering. All entities are Dictionaries.

signal ended(won: bool)

const STEP := 1.0 / 60.0

var state := "idle"  # idle | play | dying | dead | win
var dungeon_idx := 0
var depth := 1
var dungeon := {}
var room := {}
var player := {}
var projs: Array = []
var parts: Array = []
var texts: Array = []
var fx: Array = []
var slashes: Array = []
var fires: Array = []
var hazards: Array = []
var cam := Vector2.ZERO
var shake := 0.0
var time := 0.0
var trans := {}
var stats := {}
var toast := {}
var banner := {}
var die_t := 0.0
var hints_lock := 0
var hud_dirty := true
# test hooks (headless test / autoplay bot)
var test_mode := false
var test_aim := Vector2.ZERO
var test_down := false
var test_move := Vector2.ZERO
var _acc := 0.0
var _light: PointLight2D

func _ready() -> void:
	var cm := CanvasModulate.new()
	cm.color = Color(0.6, 0.58, 0.7)
	add_child(cm)
	_light = PointLight2D.new()
	_light.texture = RLDraw.glow_tex()
	_light.texture_scale = 13.0
	_light.energy = 1.0
	_light.color = Color(1.0, 0.95, 0.85)
	add_child(_light)
	visible = false

func _process(delta: float) -> void:
	if state == "play":
		_acc += minf(delta, 0.1)
		var n := 0
		while _acc >= STEP and n < 5:
			step(STEP)
			_acc -= STEP
			n += 1
	elif state == "dying":
		_acc += minf(delta, 0.1)
		while _acc >= STEP:
			step(STEP)
			_acc -= STEP
	else:
		_acc = 0.0
		time += delta
	if not player.is_empty():
		_light.position = player.pos
	var sh := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if shake > 0.0 else Vector2.ZERO
	position = (-cam + sh).round()
	queue_redraw()

# ------------------------------------------------------------------ run flow
func start_run(cls: String, didx: int, new_depth: int, keep_player: bool) -> void:
	dungeon_idx = didx
	depth = new_depth
	dungeon = RLDungeon.generate(didx, new_depth)
	if keep_player and not player.is_empty():
		player.hp = player.max_hp
		player.dead = false
		player.inv = 1.5
		player.k = Vector2.ZERO
	else:
		player = _make_player(cls)
		stats = {"kills": 0, "dmg": 0.0, "time": 0.0, "rooms": 0, "found": 0, "boss_kills": 0}
	_reset_combat()
	hints_lock = 0 if not keep_player else 2
	enter_room(dungeon.start, "")
	state = "play"
	visible = true
	hud_dirty = true
	toast_msg("Найдите сундуки с оружием и доберитесь до логова босса", 4.0)
	banner_msg(RLData.dungeon(didx).name, 2.4)

func _reset_combat() -> void:
	trans = {}
	projs = []
	parts = []
	texts = []
	fx = []
	slashes = []
	fires = []
	hazards = []
	shake = 0.0
	if not player.is_empty():
		player.burst = {}
		player.dash = {}
		player.orbit = {}

func _make_player(cls: String) -> Dictionary:
	var c: Dictionary = RLData.CLASSES[cls]
	return {"cls": cls, "pos": Vector2.ZERO, "r": 14.0, "hp": c.hp, "max_hp": c.hp, "speed": float(c.speed),
		"weapons": [RLData.make_weapon(c.start_weapon[0], c.start_weapon[1]), null], "active": 0, "cd": 0.0, "ab_cd": 0.0,
		"inv": 0.0, "aim": 0.0, "dash": {}, "burst": {}, "orbit": {}, "walk": 0.0, "k": Vector2.ZERO, "mv": Vector2.ZERO,
		"dead": false, "beam_sfx": 0, "hurt_flash": 0.0, "slow": 0.0}

func enter_room(r: Dictionary, dir: String) -> void:
	room = r
	var first: bool = not r.visited
	r.visited = true
	if first:
		stats.rooms += 1
	if dir == "":
		player.pos = RLDungeon.room_center(r)
	_spawn_enemies(r, player.pos)
	projs = []
	slashes = []
	fires = []
	hazards = []
	player.burst = {}
	player.dash = {}
	player.cd = 0.15
	player.inv = maxf(player.inv, 0.3)
	if r.type == "treasure" and first:
		banner_msg("Сокровищница", 1.8)
	if r.type == "boss" and first:
		banner_msg(RLData.dungeon(dungeon_idx).boss, 2.6)
		shake_cam(6.0)
		sfx("boss")
	if r.type == "combat" and not r.cleared and hints_lock < 2:
		hints_lock += 1
		toast_msg("Уничтожьте всех врагов, чтобы открыть двери", 3.0)
	hud_dirty = true

## Sound requests are queued here; Main drains the queue and plays them (keeps the game independent of the audio system).
var audio_queue: Array = []
func sfx(name: String) -> void:
	audio_queue.append(name)

func toast_msg(text: String, dur: float = 2.5) -> void:
	toast = {"text": text, "t": dur}

func banner_msg(text: String, dur: float = 2.0) -> void:
	banner = {"text": text, "t": dur}

func shake_cam(n: float) -> void:
	shake = maxf(shake, n)

# ------------------------------------------------------------------ input helpers
## Mouse position in world coordinates. The Game node itself is shifted by -cam every frame,
## so the local mouse position (screen position + camera offset) is what the world is drawn in.
func mouse_world() -> Vector2:
	return test_aim if test_mode else get_local_mouse_position()

func attack_pressed() -> bool:
	return test_down if test_mode else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func move_vec() -> Vector2:
	if test_mode:
		return test_move
	var v := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	return v.limit_length(1.0)

# ------------------------------------------------------------------ main step
func step(dt: float) -> void:
	time += dt
	shake = maxf(0.0, shake - dt * 25.0)
	if not toast.is_empty():
		toast.t -= dt
		if toast.t <= 0.0:
			toast = {}
	if not banner.is_empty():
		banner.t -= dt
		if banner.t <= 0.0:
			banner = {}
	if state == "dying":
		die_t -= dt
		_update_parts(dt)
		_update_fx(dt)
		_update_texts(dt)
		if die_t <= 0.0:
			state = "dead"
			ended.emit(false)
		return
	if state != "play":
		return
	stats.time += dt
	if not trans.is_empty():
		_update_transition(dt)
		_update_parts(dt)
		_update_fx(dt)
		_update_texts(dt)
		_update_camera()
		return
	_update_player(dt)
	_update_enemies(dt)
	_update_projectiles(dt)
	_update_items(dt)
	_update_fires(dt)
	_update_hazards(dt)
	_update_parts(dt)
	_update_fx(dt)
	_update_texts(dt)
	_check_room_state()
	_update_camera()

# ------------------------------------------------------------------ player
func _collide_room(ent: Dictionary, ghost: bool) -> void:
	var inner := RLDungeon.room_inner(room)
	ent.pos.x = clampf(ent.pos.x, inner.position.x + ent.r, inner.end.x - ent.r)
	ent.pos.y = clampf(ent.pos.y, inner.position.y + ent.r, inner.end.y - ent.r)
	if ghost:
		return
	for o in room.obstacles:
		var op := Vector2(o.x, o.y)
		var d: float = ent.pos.distance_to(op)
		var mn: float = ent.r + o.r
		if d < mn:
			var n: Vector2 = (ent.pos - op) / d if d > 0.0 else Vector2(1, 0)
			ent.pos = op + n * mn

func _update_player(dt: float) -> void:
	var p := player
	var c: Dictionary = RLData.CLASSES[p.cls]
	p.inv = maxf(0.0, p.inv - dt)
	p.cd = maxf(0.0, p.cd - dt)
	p.ab_cd = maxf(0.0, p.ab_cd - dt)
	p.hurt_flash = maxf(0.0, p.hurt_flash - dt)
	p.slow = maxf(0.0, p.slow - dt)
	var mv := move_vec()
	p.mv = mv
	p.aim = (mouse_world() - p.pos).angle()
	if not p.dash.is_empty():
		p.dash.t -= dt
		p.pos += Vector2(p.dash.vx, p.dash.vy) * dt
		_burst(p.pos, "#9fc5ff" if p.dash.kind == "shield" else "#ff7a3d", 1, 40.0, 0.3, 3.0)
		for e in room.enemies:
			if e.dead or e.spawn_t > 0.0 or p.dash.hit.has(e):
				continue
			if p.pos.distance_to(e.pos) < e.r + 28.0:
				p.dash.hit[e] = true
				if p.dash.kind == "shield":
					hit_enemy(e, 14.0, {"k": Vector2(p.dash.vx, p.dash.vy).normalized(), "kb": 2.5})
				else:
					hit_enemy(e, 10.0, {"burn": true, "k": Vector2(p.dash.vx, p.dash.vy).normalized(), "kb": 1.0})
		if p.dash.kind == "fire":
			p.dash.trail -= dt
			if p.dash.trail <= 0.0:
				p.dash.trail = 0.035
				fires.append({"pos": p.pos, "t": 2.2, "color": "#ff9a3d", "dmg": 6.0})
		if p.dash.t <= 0.0:
			p.dash = {}
	else:
		var sp: float = p.speed * (0.55 if p.slow > 0.0 else 1.0)
		p.pos += (mv * sp + p.k) * dt
		if mv.length() > 0.0:
			p.walk += dt * 12.0
	p.k *= maxf(0.0, 1.0 - 10.0 * dt)
	_collide_room(p, false)
	var w = p.weapons[p.active]
	if w != null:
		if w.type == "orbit":
			if p.orbit.is_empty() or p.orbit.w.uid != w.uid:
				p.orbit = {"w": w, "a": 0.0, "spin": 0.0}
			p.orbit.spin = maxf(0.0, p.orbit.spin - dt)
			p.orbit.a += dt * (3.2 + (9.0 if p.orbit.spin > 0.0 else 0.0))
			var rad: float = w.radius + (24.0 if p.orbit.spin > 0.0 else 0.0)
			for i in int(w.blades):
				var a: float = p.orbit.a + i * TAU / w.blades
				var bp: Vector2 = p.pos + Vector2.from_angle(a) * rad
				for e in room.enemies:
					if e.dead or e.spawn_t > 0.0 or e.orbit_cd > 0.0:
						continue
					if bp.distance_to(e.pos) < 15.0 + e.r:
						e.orbit_cd = 0.4
						hit_enemy(e, w.dmg, _mod_opts(w, Vector2.from_angle(a + PI / 2.0), 1.0))
		else:
			p.orbit = {}
		if attack_pressed() and p.cd <= 0.0 and p.burst.is_empty():
			p.cd = w.cd * c.cd_mult
			_fire_weapon(w)
	if not p.burst.is_empty():
		p.burst.timer -= dt
		if p.burst.timer <= 0.0:
			var bw: Dictionary = p.burst.w
			var a: float = p.aim
			_spawn_proj(bw, p.pos + Vector2.from_angle(a) * 16.0, a + randf_range(-0.06, 0.06))
			sfx("shoot")
			p.burst.left -= 1
			p.burst.timer = 0.075
			if p.burst.left <= 0:
				p.burst = {}
	_check_doors()

func use_ability() -> void:
	var p := player
	if p.is_empty() or p.ab_cd > 0.0 or not p.dash.is_empty() or not trans.is_empty() or state != "play":
		return
	var c: Dictionary = RLData.CLASSES[p.cls]
	p.ab_cd = c.ability_cd
	sfx("ability")
	var d: Vector2 = p.mv
	if d.length() <= 0.0:
		d = Vector2.from_angle(p.aim)
	d = d.normalized()
	if p.cls == "knight":
		p.dash = {"t": 0.2, "vx": d.x * 820.0, "vy": d.y * 820.0, "kind": "shield", "hit": {}}
		p.inv = maxf(p.inv, 0.35)
	elif p.cls == "demon":
		p.dash = {"t": 0.22, "vx": d.x * 900.0, "vy": d.y * 900.0, "kind": "fire", "hit": {}, "trail": 0.0}
		p.inv = maxf(p.inv, 0.35)
	else:
		var r := 240.0
		sfx("freeze")
		shake_cam(3.0)
		fx.append({"kind": "ring", "pos": p.pos, "r0": 20.0, "r1": r, "t": 0.0, "dur": 0.5, "color": "#8fd3ff", "w": 8.0})
		_burst(p.pos, "#cfefff", 30, 260.0, 0.6, 3.0)
		for e in room.enemies:
			if e.dead or e.spawn_t > 0.0:
				continue
			if p.pos.distance_to(e.pos) < r + e.r:
				hit_enemy(e, 22.0, {"k": (e.pos - p.pos).normalized(), "kb": 1.5, "freeze": true})
				if not e.dead and e.kind != "boss":
					e.freeze = maxf(e.freeze, 2.6)
		for pr in projs:
			if pr.owner == "enemy" and p.pos.distance_to(pr.pos) < r:
				pr.dead = true
				_burst(pr.pos, "#8fd3ff", 4, 80.0, 0.3, 2.0)

func damage_player(dmg: float, src: Dictionary = {}) -> void:
	var p := player
	if p.inv > 0.0 or p.dead or state != "play":
		return
	var c: Dictionary = RLData.CLASSES[p.cls]
	var d := maxi(1, roundi(dmg * (1.0 - c.armor)))
	p.hp -= d
	p.inv = 0.75
	p.hurt_flash = 0.4
	shake_cam(5.0)
	add_text(p.pos + Vector2(0, -26), "-%d" % d, "#ff6b6b")
	_burst(p.pos, "#ff4d4d", 10, 140.0, 0.4, 3.0)
	sfx("hurt")
	if not src.is_empty():
		p.k = (p.pos - src.pos).normalized() * 240.0
		if src.get("slow_hit", false):
			p.slow = 1.6
	if p.hp <= 0:
		p.hp = 0
		_die()
	hud_dirty = true

func _die() -> void:
	var p := player
	p.dead = true
	state = "dying"
	die_t = 1.2
	shake_cam(10.0)
	sfx("lose")
	_burst(p.pos, "#ff4d4d", 30, 220.0, 0.9, 4.0)
	_burst(p.pos, RLData.CLASSES[p.cls].color, 20, 160.0, 0.9, 3.0)

func switch_weapon() -> void:
	var p := player
	var other: int = 1 - p.active
	if p.weapons[other] == null:
		toast_msg("Второй слот пуст — найдите оружие в сундуке", 2.0)
		return
	select_slot(other)

func select_slot(i: int) -> void:
	var p := player
	if p.weapons[i] == null:
		return
	if p.active != i:
		p.active = i
		p.cd = maxf(p.cd, 0.2)
		sfx("switch")
		hud_dirty = true

# ------------------------------------------------------------------ weapons
func _mod_opts(w: Dictionary, k: Vector2, kb: float) -> Dictionary:
	return {"k": k, "kb": kb, "burn": "burn" in w.mods, "freeze": "freeze" in w.mods, "chain": "chain" in w.mods, "lifesteal": "lifesteal" in w.mods}

func nearest_enemy(pos: Vector2, max_d: float) -> Variant:
	var best = null
	var bd := max_d
	for e in room.enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		var d: float = pos.distance_to(e.pos)
		if d < bd:
			bd = d
			best = e
	return best

func _fire_weapon(w: Dictionary) -> void:
	var p := player
	var a: float = p.aim
	var dir := Vector2.from_angle(a)
	match w.type:
		"melee":
			_melee_arc(w, a)
			if "double" in w.mods:
				_melee_arc(w, a + PI)
			sfx("melee")
		"thrust":
			_thrust(w, a)
			if "double" in w.mods:
				_thrust(w, a + PI)
			sfx("melee")
		"proj":
			var n: int = int(w.get("count", 1))
			var step: float = (w.spread / (n - 1)) if n > 1 else 0.0
			for i in n:
				var ang: float = a + (i - (n - 1) * 0.5) * step
				if w.get("random", false):
					ang = a + randf_range(-w.spread * 0.5, w.spread * 0.5)
				var off := Vector2.ZERO
				if w.get("side", false):
					off = dir.orthogonal() * (14.0 if i == 0 else -14.0)
				_spawn_proj(w, p.pos + dir * 16.0 + off, ang)
			sfx("shoot")
		"burst":
			p.burst = {"left": int(w.burst) - 1, "timer": 0.075, "w": w}
			_spawn_proj(w, p.pos + dir * 16.0, a + randf_range(-0.05, 0.05))
			sfx("shoot")
		"nova":
			for i in int(w.count):
				_spawn_proj(w, p.pos, i * TAU / w.count)
			sfx("shoot")
		"chain":
			_chain_attack(w)
		"lob":
			_throw_bomb(w, Vector2.ZERO)
			if w.get("double", false):
				_throw_bomb(w, dir.orthogonal() * 60.0)
			sfx("shoot")
		"beam":
			_beam_attack(w)
		"orbit":
			p.orbit.spin = 0.6
			sfx("melee")

func _spawn_proj(w: Dictionary, pos: Vector2, a: float) -> void:
	var pr := {"owner": "player", "pos": pos, "v": Vector2.from_angle(a) * w.speed, "r": w.pr, "dmg": w.dmg, "life": w.life, "t": 0.0,
		"color": w.color, "kind": w.kind, "pierce": int(w.get("pierce", 0)), "bounce": int(w.get("bounce", 0)), "homing": "homing" in w.mods,
		"explosive": "explosive" in w.mods, "w": w, "hit": {}, "dead": false, "z": 0.0, "trail": [], "accel": w.get("accel", false)}
	if w.has("boom_time"):
		pr.boom = {"phase": "out", "t": 0.0, "out": w.boom_time}
	projs.append(pr)

func _melee_arc(w: Dictionary, a: float) -> void:
	var p := player
	slashes.append({"pos": p.pos, "angle": a, "t": 0.0, "dur": 0.18, "range": w.range, "arc": w.arc, "color": w.color})
	for e in room.enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		var d: float = p.pos.distance_to(e.pos)
		if d > w.range + e.r:
			continue
		var diff: float = absf(angle_diff((e.pos - p.pos).angle(), a))
		if diff > w.arc * 0.5 + asin(minf(1.0, e.r / maxf(1.0, d))):
			continue
		hit_enemy(e, w.dmg, _mod_opts(w, Vector2.from_angle(a), w.get("kb", 1.2)))
		if w.get("shock", false) and not e.dead:
			_explode(e.pos, 70.0, w.dmg * 0.5, {}, true)

func _thrust(w: Dictionary, a: float) -> void:
	var p := player
	slashes.append({"kind": "thrust", "pos": p.pos, "angle": a, "t": 0.0, "dur": 0.16, "length": w.length, "width": w.width, "color": w.color})
	var dir := Vector2.from_angle(a)
	for e in room.enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		var t: float = clampf((e.pos - p.pos).dot(dir), 0.0, w.length)
		if (p.pos + dir * t).distance_to(e.pos) < w.width * 0.5 + e.r:
			var o := _mod_opts(w, dir, 1.4)
			if w.get("pull", false):
				o.k = -dir
				o.kb = 3.2
			hit_enemy(e, w.dmg, o)

func angle_diff(a: float, b: float) -> float:
	var d := a - b
	while d > PI:
		d -= TAU
	while d < -PI:
		d += TAU
	return d

func _chain_attack(w: Dictionary) -> void:
	var p := player
	var es: Array = room.enemies.filter(func(e): return not e.dead and e.spawn_t <= 0.0)
	var cur: Vector2 = p.pos
	var used := {}
	var n := 0
	var dmg: float = w.dmg
	var left: int = int(w.jumps)
	var first = null
	var best := 1e9
	for e in es:
		var d: float = p.pos.distance_to(e.pos)
		if d > w.range:
			continue
		var diff: float = absf(angle_diff((e.pos - p.pos).angle(), p.aim))
		if diff < 1.1 and d + diff * 120.0 < best:
			best = d + diff * 120.0
			first = e
	if first == null:
		best = 1e9
		for e in es:
			var d: float = p.pos.distance_to(e.pos)
			if d < best:
				best = d
				first = e
	while first != null and left > 0:
		used[first] = true
		n += 1
		fx.append({"kind": "bolt", "pts": _bolt_pts(cur, first.pos), "t": 0.0, "dur": 0.2, "color": w.color})
		hit_enemy(first, dmg, {"kb": 0.0, "no_chain": true, "burn": "burn" in w.mods, "freeze": "freeze" in w.mods, "lifesteal": "lifesteal" in w.mods})
		cur = first.pos
		dmg *= 0.8
		left -= 1
		var nx = null
		var nd := 230.0
		for e in es:
			if used.has(e) or e.dead:
				continue
			var d: float = cur.distance_to(e.pos)
			if d < nd:
				nd = d
				nx = e
		first = nx
	if n == 0:
		var dir := Vector2.from_angle(p.aim)
		fx.append({"kind": "bolt", "pts": _bolt_pts(p.pos + dir * 20.0, p.pos + dir * 130.0), "t": 0.0, "dur": 0.12, "color": w.color})
	sfx("lightning")

func _bolt_pts(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var n := 7
	var d := b - a
	var L: float = maxf(d.length(), 1.0)
	var perp := Vector2(-d.y, d.x) / L
	for i in range(1, n):
		var t := float(i) / n
		var j := randf_range(-9.0, 9.0)
		pts.append(a + d * t + perp * j)
	pts.append(b)
	return pts

func _throw_bomb(w: Dictionary, off: Vector2) -> void:
	var p := player
	var inner := RLDungeon.room_inner(room)
	var m := mouse_world()
	var d: float = p.pos.distance_to(m)
	var target := m
	if d > w.range:
		target = p.pos + (m - p.pos) / d * w.range
	if d < 40.0:
		target = p.pos + Vector2.from_angle(p.aim) * 130.0
	target.x = clampf(target.x + off.x, inner.position.x + 20.0, inner.end.x - 20.0)
	target.y = clampf(target.y + off.y, inner.position.y + 20.0, inner.end.y - 20.0)
	projs.append({"owner": "player", "kind": "bomb", "pos": p.pos, "sx": p.pos, "tx": target, "t": 0.0, "dur": maxf(0.4, p.pos.distance_to(target) / 420.0),
		"r": 10.0, "z": 0.0, "life": 6.0, "dmg": w.dmg, "radius": w.radius, "w": w, "trail": [], "dead": false, "hit": {}})

func _raycast(pos: Vector2, dir: Vector2, max_len: float) -> float:
	var inner := RLDungeon.room_inner(room)
	var L := max_len
	if dir.x > 0.000001:
		L = minf(L, (inner.end.x - pos.x) / dir.x)
	if dir.x < -0.000001:
		L = minf(L, (inner.position.x - pos.x) / dir.x)
	if dir.y > 0.000001:
		L = minf(L, (inner.end.y - pos.y) / dir.y)
	if dir.y < -0.000001:
		L = minf(L, (inner.position.y - pos.y) / dir.y)
	for o in room.obstacles:
		var op := Vector2(o.x, o.y) - pos
		var t: float = op.dot(dir)
		if t < 0.0 or t > L:
			continue
		var q: float = o.r * o.r - (op - dir * t).length_squared()
		if q > 0.0:
			L = minf(L, t - sqrt(q))
	return maxf(0.0, L)

func _beam_attack(w: Dictionary) -> void:
	var p := player
	var dir := Vector2.from_angle(p.aim)
	var L := _raycast(p.pos, dir, w.length)
	var end: Vector2 = p.pos + dir * L
	fx.append({"kind": "beam", "a": p.pos + dir * 18.0, "b": end, "t": 0.0, "dur": 0.12, "color": w.color, "w": w.width})
	for e in room.enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		var t: float = clampf((e.pos - p.pos).dot(dir), 0.0, L)
		if (p.pos + dir * t).distance_to(e.pos) < w.width * 0.5 + e.r:
			hit_enemy(e, w.dmg, _mod_opts(w, dir, 0.25))
	if randf() < 0.7:
		_burst(end, w.color, 1, 70.0, 0.25, 2.0)
	p.beam_sfx += 1
	if p.beam_sfx % 4 == 1:
		sfx("shoot")

## Explosive area damage; `quiet` suppresses the screen shake (used for the hammer's shockwave).
func _explode(pos: Vector2, radius: float, dmg: float, w: Dictionary, quiet: bool = false) -> void:
	fx.append({"kind": "ring", "pos": pos, "r0": 12.0, "r1": radius, "t": 0.0, "dur": 0.35, "color": "#ffb347", "w": 6.0})
	fx.append({"kind": "flash", "pos": pos, "r": radius, "t": 0.0, "dur": 0.2})
	_burst(pos, "#ff9a3d", 18, 230.0, 0.5, 4.0)
	_burst(pos, "#5a4a3a", 10, 120.0, 0.8, 3.0)
	if not quiet:
		shake_cam(4.0)
	sfx("explode")
	for e in room.enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		if pos.distance_to(e.pos) < radius + e.r:
			hit_enemy(e, dmg, {"k": (e.pos - pos).normalized(), "kb": 2.0, "burn": not w.is_empty() and ("burn" in w.mods), "freeze": not w.is_empty() and ("freeze" in w.mods), "no_chain": true})

func _spawn_enemy_proj(pos: Vector2, a: float, speed: float, dmg: float, color: String, kind: String, slow_hit: bool = false) -> void:
	var r := 4.0 if kind == "arrow" else (7.0 if kind == "orb" else 6.0)
	projs.append({"owner": "enemy", "pos": pos, "v": Vector2.from_angle(a) * speed, "r": r, "dmg": dmg, "color": color, "kind": kind,
		"life": 3.5, "t": 0.0, "trail": [], "dead": false, "z": 0.0, "slow_hit": slow_hit})

# ------------------------------------------------------------------ enemies
func _make_enemy(type: String, pos: Vector2, room_depth: int) -> Dictionary:
	var d: Dictionary = RLData.ENEMIES[type]
	var ds := depth - 1
	var hp_mul: float = (1.0 + 0.25 * ds) * ((1.0 + 0.4 * ds) if d.kind == "boss" else (1.0 + 0.06 * room_depth))
	var hp: float = d.hp * hp_mul
	var e := {"type": type, "pos": pos, "r": float(d.r), "hp": hp, "max_hp": hp, "dmg": roundi(d.dmg * (1.0 + 0.1 * ds)), "color": d.color,
		"flash": 0.0, "freeze": 0.0, "slow": 0.0, "burn": 0.0, "burn_tick": 0.0, "burn_dmg": 0.0, "k": Vector2.ZERO, "timer": randf_range(0.6, 1.6),
		"state": "walk", "spawn_t": 0.8, "dead": false, "orbit_cd": 0.0, "fire_cd": 0.0, "phase": randf_range(0.0, 6.0), "fly": d.get("fly", false),
		"ghost": d.get("ghost", false), "hop_t": 0.0, "hop_v": Vector2.ZERO, "v": Vector2.ZERO, "kind": d.kind, "slow_hit": d.get("slow", false),
		"speed": float(d.speed), "volley_a": 0.0, "delayed": 0.0, "cx": 0.0, "cy": 0.0}
	if d.kind == "boss":
		e.merge({"state": "idle", "phase": 1, "atk_t": 1.6, "atk_idx": 0, "cast_t": 0.0, "cast_kind": "", "shots_done": 0, "emit_t": 0.0, "spiral_a": 0.0, "charge_a": 0.0, "timer": 0.0})
	return e

func _spawn_enemies(r: Dictionary, entry: Vector2) -> void:
	if not r.enemies.is_empty() or r.get("spawned", false):
		return
	r.spawned = true
	if r.type == "start":
		return
	var center := RLDungeon.room_center(r)
	var th := RLData.dungeon(dungeon_idx)
	if r.type == "boss":
		var b := _make_enemy(th.boss_type, center + Vector2(0, -30), r.depth)
		b.spawn_t = 1.3
		r.enemies.append(b)
		return
	var count: int = 2 if r.type == "treasure" else mini(11, 3 + mini(4, int(r.depth * 0.9)) + randi_range(0, 1) + int((depth - 1) * 1.2))
	var pool: Array = th.guards if r.type == "treasure" else RLData.pool_for(dungeon_idx, r.depth)
	for i in count:
		var pos := RLDungeon.random_free_pos(dungeon, r, entry, 240.0, 170.0)
		r.enemies.append(_make_enemy(pool.pick_random(), pos, r.depth))

func _update_enemies(dt: float) -> void:
	var p := player
	var es: Array = room.enemies
	for e in es.duplicate():
		if e.dead:
			continue
		if e.spawn_t > 0.0:
			e.spawn_t -= dt
			continue
		e.flash = maxf(0.0, e.flash - dt)
		e.orbit_cd = maxf(0.0, e.orbit_cd - dt)
		e.fire_cd = maxf(0.0, e.fire_cd - dt)
		e.freeze = maxf(0.0, e.freeze - dt)
		e.slow = maxf(0.0, e.slow - dt)
		if e.burn > 0.0:
			e.burn -= dt
			e.burn_tick -= dt
			if e.burn_tick <= 0.0:
				e.burn_tick = 0.5
				hit_enemy(e, e.burn_dmg, {"dot": true})
				if e.dead:
					continue
			if randf() < dt * 12.0:
				_burst(e.pos + Vector2(randf_range(-8, 8), randf_range(-8, 8)), "#ff9a3d", 1, 40.0, 0.4, 2.5)
		var slow_mul: float = (0.35 if e.freeze > 0.0 else 1.0) * (0.6 if e.slow > 0.0 else 1.0)
		var to_p: float = (p.pos - e.pos).angle()
		var d_p: float = e.pos.distance_to(p.pos)
		var v := Vector2.ZERO
		var sp: float = (230.0 if e.kind == "slime" else e.speed) * slow_mul
		match e.kind:
			"slime":
				e.timer -= dt
				if e.timer <= 0.0:
					e.timer = randf_range(1.0, 1.7)
					e.hop_v = Vector2.from_angle(to_p) * sp * 1.4
					e.hop_t = 0.45
				if e.hop_t > 0.0:
					e.hop_t -= dt
					v = e.hop_v * maxf(0.0, e.hop_t / 0.45)
			"bat", "wisp":
				e.phase += dt * 7.0
				var a: float = to_p + sin(e.phase) * 0.9
				v = Vector2.from_angle(a) * sp
				if e.kind == "wisp":
					e.timer -= dt
					if e.timer <= 0.0 and d_p < 520.0:
						e.timer = randf_range(2.6, 3.6)
						_spawn_enemy_proj(e.pos, to_p, 220.0, e.dmg, "#c8f4ff", "orb", true)
						sfx("shoot")
			"ghost":
				v = Vector2.from_angle(to_p) * sp
				e.phase += dt * 3.0
			"skeleton":
				if d_p > 340.0:
					v = Vector2.from_angle(to_p) * sp
				elif d_p < 210.0:
					v = Vector2.from_angle(to_p + PI) * sp
				else:
					e.phase += dt
					var s: float = 1.0 if sin(e.phase * 0.9) > 0.0 else -1.0
					v = Vector2.from_angle(to_p + PI * 0.5 * s) * sp * 0.6
				e.timer -= dt
				if e.timer <= 0.0 and d_p < 600.0:
					e.timer = randf_range(1.8, 2.5)
					_spawn_enemy_proj(e.pos, to_p, 330.0, e.dmg, "#f0e6c0", "arrow")
					sfx("shoot")
			"cultist":
				e.timer -= dt
				if e.delayed > 0.0:
					e.delayed -= dt
					if e.delayed <= 0.0:
						var a: float = (p.pos - e.pos).angle()
						for k in range(-1, 2):
							_spawn_enemy_proj(e.pos, a + k * 0.26, 260.0, e.dmg, "#e377ff" if not e.slow_hit else "#8fd8ff", "orb", e.slow_hit)
						sfx("shoot")
				if e.timer <= 0.0:
					e.timer = randf_range(2.6, 3.4)
					_burst(e.pos, e.color, 10, 90.0, 0.4, 3.0)
					e.pos = RLDungeon.random_free_pos(dungeon, room, p.pos, 260.0, 120.0)
					_burst(e.pos, "#e377ff" if not e.slow_hit else "#8fd8ff", 12, 110.0, 0.4, 3.0)
					e.delayed = 0.4
			"golem":
				if e.state == "charge":
					e.timer -= dt
					v = Vector2(e.cx, e.cy)
					if randf() < dt * 20.0:
						_burst(e.pos + Vector2(0, 10), "#6e5a44", 1, 60.0, 0.4, 3.0)
					if e.timer <= 0.0:
						e.state = "walk"
				elif e.state == "telegraph":
					e.timer -= dt
					if e.timer <= 0.0:
						e.state = "charge"
						e.timer = 0.55
						sfx("melee")
				else:
					v = Vector2.from_angle(to_p) * sp
					e.timer -= dt
					if e.timer <= 0.0 and d_p < 430.0:
						e.state = "telegraph"
						e.timer = 0.7
						e.cx = cos(to_p) * 520.0
						e.cy = sin(to_p) * 520.0
			"crystal":
				e.timer -= dt
				if e.timer <= 0.0 and d_p < 640.0:
					e.timer = randf_range(2.2, 2.8)
					e.volley_a += 0.45
					for k in 4:
						_spawn_enemy_proj(e.pos, e.volley_a + k * TAU / 4.0, 175.0, e.dmg, "#7fe3ff", "orb", true)
					sfx("shoot")
			"boss":
				_update_boss(e, dt, d_p, to_p)
				v = e.v
		v += e.k
		e.k *= maxf(0.0, 1.0 - 9.0 * dt)
		e.pos += v * dt
		for o in es:
			if is_same(o, e) or o.dead or o.spawn_t > 0.0:
				continue
			var d: float = e.pos.distance_to(o.pos)
			var mn: float = e.r + o.r
			if d < mn and d > 0.0:
				e.pos += (e.pos - o.pos) / d * (mn - d) * 0.5
		_collide_room(e, e.ghost or e.kind == "boss")
		var d2: float = e.pos.distance_to(p.pos)
		if d2 < e.r + p.r + 2.0 and p.inv <= 0.0:
			damage_player(24.0 if e.kind == "boss" and e.state == "charge" else float(e.dmg), e)
	room.enemies = es.filter(func(e): return not e.dead)

func _boss_interval(ph: int) -> float:
	return 1.6 if ph == 1 else (1.2 if ph == 2 else 0.9)

func _boss_lists(e: Dictionary) -> Dictionary:
	if e.type == "boss_queen":
		return {"1": ["fan", "spikes", "summon"], "2": ["fan", "blizzard", "spikes", "slide", "summon"], "3": ["blizzard", "slide", "fan", "spikes", "slide"]}
	return {"1": ["radial", "aimed", "summon"], "2": ["radial", "spiral", "aimed", "charge", "summon"], "3": ["spiral", "charge", "aimed", "radial", "charge", "summon"]}

func _boss_choose(e: Dictionary) -> void:
	var list: Array = _boss_lists(e)[str(e.phase)]
	var kind: String = list[e.atk_idx % list.size()]
	e.atk_idx += 1
	e.cast_kind = kind
	e.cast_t = 0.0
	e.shots_done = 0
	e.emit_t = 0.0
	e.spiral_a = randf_range(0.0, TAU)
	if kind == "charge" or kind == "slide":
		e.state = "telegraph"
		e.timer = 0.65 if kind == "charge" else 0.55
		e.charge_a = (player.pos - e.pos).angle()
	else:
		e.state = "cast"
		var durations := {"radial": 1.3, "spiral": 2.2, "aimed": 1.0, "summon": 0.9, "fan": 1.2, "blizzard": 2.4, "spikes": 1.3}
		e.timer = durations.get(kind, 1.0)

func _update_boss(e: Dictionary, dt: float, d_p: float, to_p: float) -> void:
	e.v = Vector2.ZERO
	e.atk_t -= dt
	var ph := 3 if e.hp < e.max_hp * 0.2 else (2 if e.hp < e.max_hp * 0.5 else 1)
	if ph != e.phase:
		e.phase = ph
		e.state = "idle"
		e.atk_t = 0.6
		shake_cam(10.0)
		sfx("boss")
		_burst(e.pos, "#ff6b5e" if e.type == "boss_king" else "#9fe8ff", 30, 260.0, 0.7, 4.0)
		toast_msg("Босс в ярости!" if ph == 3 else "Босс впадает в ярость!")
	var p := player
	var slow: float = 0.6 if (e.freeze > 0.0 or e.slow > 0.0) else 1.0
	var pc: String = RLData.dungeon(dungeon_idx).boss_projectile
	if e.state == "idle":
		if d_p > 200.0:
			e.v = Vector2.from_angle(to_p) * e.speed * slow
		if e.atk_t <= 0.0:
			_boss_choose(e)
	elif e.state == "telegraph":
		e.timer -= dt
		if e.timer <= 0.0:
			e.state = "charge"
			e.timer = 0.65 if e.cast_kind == "charge" else 0.55
			e.v = Vector2.from_angle(e.charge_a) * (560.0 if e.cast_kind == "charge" else 640.0)
			sfx("melee")
	elif e.state == "charge":
		var speed: float = 560.0 if e.cast_kind == "charge" else 640.0
		e.v = Vector2.from_angle(e.charge_a) * speed
		e.timer -= dt
		var inner := RLDungeon.room_inner(room)
		var hit_wall: bool = e.pos.x - e.r <= inner.position.x + 1.0 or e.pos.x + e.r >= inner.end.x - 1.0 or e.pos.y - e.r <= inner.position.y + 1.0 or e.pos.y + e.r >= inner.end.y - 1.0
		if e.timer <= 0.0 or hit_wall:
			e.state = "idle"
			e.atk_t = _boss_interval(e.phase)
			if hit_wall:
				shake_cam(7.0)
				sfx("door")
				_burst(e.pos, "#8a8496", 14, 160.0, 0.5, 3.0)
	elif e.state == "cast":
		e.cast_t += dt
		e.timer -= dt
		var k: String = e.cast_kind
		var spd: float = 230.0 + e.phase * 15.0
		var times: Array = []
		match k:
			"radial":
				times = [0.15, 0.75]
				while e.shots_done < times.size() and e.cast_t >= times[e.shots_done]:
					var n := 16
					var off: float = e.shots_done * 0.2
					for i in n:
						_spawn_enemy_proj(e.pos, off + i * TAU / n, spd, 12.0, pc, "orb")
					e.shots_done += 1
					sfx("shoot")
			"spiral":
				e.emit_t -= dt
				if e.emit_t <= 0.0:
					e.emit_t = 0.09
					e.spiral_a += 0.42
					for a in 3:
						_spawn_enemy_proj(e.pos, e.spiral_a + a * TAU / 3.0, 200.0, 11.0, "#ff8c5e" if e.type == "boss_king" else "#9fe8ff", "fire", e.slow_hit)
			"aimed":
				times = [0.1, 0.4, 0.7]
				while e.shots_done < times.size() and e.cast_t >= times[e.shots_done]:
					var a: float = (p.pos - e.pos).angle()
					var n: int = 5 if e.phase >= 2 else 3
					for i in n:
						_spawn_enemy_proj(e.pos, a + (i - (n - 1) * 0.5) * 0.22, 320.0, 12.0, "#ffd34d", "orb")
					e.shots_done += 1
					sfx("shoot")
			"summon":
				if e.shots_done == 0 and e.cast_t >= 0.4:
					e.shots_done = 1
					var alive: int = room.enemies.filter(func(x): return not x.dead and x.kind != "boss").size()
					var n: int = mini(3, 6 - alive)
					for i in n:
						var pos := RLDungeon.random_free_pos(dungeon, room, p.pos, 200.0, 120.0)
						var m := _make_enemy(RLData.dungeon(dungeon_idx).summons.pick_random(), pos, room.depth)
						m.spawn_t = 0.6
						room.enemies.append(m)
						fx.append({"kind": "spawn", "pos": pos, "r": m.r + 6.0, "t": 0.0, "dur": 0.6})
			"fan":
				times = [0.1, 0.45, 0.8]
				while e.shots_done < times.size() and e.cast_t >= times[e.shots_done]:
					var a: float = (p.pos - e.pos).angle() + (e.shots_done - 1) * 0.3
					for i in 7:
						_spawn_enemy_proj(e.pos, a + (i - 3) * 0.17, 300.0, 12.0, pc, "shard", true)
					e.shots_done += 1
					sfx("shoot")
			"blizzard":
				e.emit_t -= dt
				if e.emit_t <= 0.0:
					e.emit_t = 0.1
					e.spiral_a += 0.5
					for a in 2:
						_spawn_enemy_proj(e.pos, e.spiral_a + a * PI, 170.0, 10.0, pc, "orb", true)
			"spikes":
				if e.shots_done == 0 and e.cast_t >= 0.2:
					e.shots_done = 1
					for off in [Vector2.ZERO, Vector2(90, 0), Vector2(-90, 0)]:
						hazards.append({"pos": p.pos + off, "r": 62.0, "t": 0.0, "dur": 1.0, "dmg": 14.0, "kind": "spike", "color": "#9fe8ff"})
		if e.timer <= 0.0:
			e.state = "idle"
			e.atk_t = _boss_interval(e.phase)

func hit_enemy(e: Dictionary, dmg: float, o: Dictionary = {}) -> void:
	if e.is_empty() or e.dead or e.spawn_t > 0.0:
		return
	var p := player
	e.hp -= dmg
	e.flash = 0.1
	stats.dmg += dmg
	add_text(e.pos + Vector2(randf_range(-6, 6), -e.r - 6.0), str(roundi(dmg)), "#ff9a3d" if o.get("dot", false) else "#ffffff", o.get("dot", false))
	if e.kind != "boss":
		var k: Vector2 = o.get("k", Vector2.ZERO)
		var kb: float = o.get("kb", 1.0)
		e.k += k * kb * 150.0
	if o.get("burn", false):
		e.burn = 3.0
		e.burn_dmg = maxf(e.burn_dmg, maxf(1.0, dmg * 0.1))
	if o.get("freeze", false):
		if e.kind == "boss":
			e.slow = maxf(e.slow, 1.2)
		else:
			e.freeze = maxf(e.freeze, 1.6)
	if o.get("lifesteal", false) and p.hp < p.max_hp:
		p.hp = mini(p.hp, p.max_hp - 1) + 1
	if o.get("chain", false) and not o.get("no_chain", false):
		_chain_from(e, dmg * 0.6, o)
	if e.hp <= 0.0:
		kill_enemy(e)
	elif not o.get("dot", false):
		_burst(e.pos, e.color, 4, 110.0, 0.35, 2.5)
		sfx("hit")

func _chain_from(e: Dictionary, dmg: float, o: Dictionary) -> void:
	var es: Array = room.enemies.filter(func(x): return not x.dead and x.spawn_t <= 0.0 and x != e)
	if es.is_empty():
		return
	var best = null
	var bd := 200.0
	for x in es:
		var d: float = e.pos.distance_to(x.pos)
		if d < bd:
			bd = d
			best = x
	if best == null:
		return
	fx.append({"kind": "bolt", "pts": _bolt_pts(e.pos, best.pos), "t": 0.0, "dur": 0.18, "color": "#ffe95c"})
	hit_enemy(best, dmg, {"kb": 0.0, "no_chain": true, "burn": o.get("burn", false), "freeze": o.get("freeze", false)})
	sfx("lightning")

func kill_enemy(e: Dictionary) -> void:
	if e.dead:
		return
	e.dead = true
	e.hp = 0.0
	stats.kills += 1
	_burst(e.pos, e.color, 16, 170.0, 0.6, 3.5)
	_burst(e.pos, "#ffffff", 6, 80.0, 0.3, 2.0)
	sfx("kill")
	var p := player
	if p.cls == "demon" and p.hp < p.max_hp:
		p.hp = mini(p.max_hp, p.hp + 3)
		add_text(p.pos + Vector2(0, -26), "+3", "#7cfc9a")
	if randf() < 0.08 and e.kind != "boss":
		room.items.append({"kind": "heart", "pos": e.pos, "t": 0.0})
	if e.kind == "boss":
		_boss_defeated(e)

func _boss_defeated(b: Dictionary) -> void:
	shake_cam(12.0)
	sfx("win")
	_burst(b.pos, "#efe8d6", 40, 300.0, 1.0, 4.0)
	_burst(b.pos, "#ff4d6d" if b.type == "boss_king" else "#5fe0ff", 20, 200.0, 0.8, 3.0)
	room.cleared = true
	room.enemies = []
	hazards = []
	var rar: int = RLData.roll_rarity("boss")
	var w := RLData.make_weapon(RLData.ARCH.keys().pick_random(), rar)
	room.items.append({"kind": "weapon", "pos": b.pos + Vector2(-70, 40), "w": w, "t": 0.0})
	room.items.append({"kind": "heart", "pos": b.pos + Vector2(60, 40), "t": 0.0})
	room.items.append({"kind": "heart", "pos": b.pos + Vector2(120, 40), "t": 0.0})
	room.portal = {"pos": RLDungeon.room_center(room) + Vector2(0, -40)}
	banner_msg("Победа!", 2.2)
	toast_msg("Босс повержен! Заберите трофей и войдите в портал", 4.5)
	stats.boss_kills += 1
	hud_dirty = true

# ------------------------------------------------------------------ projectiles
func _update_projectiles(dt: float) -> void:
	var p := player
	var inner := RLDungeon.room_inner(room)
	var obs: Array = room.obstacles
	for pr in projs:
		if pr.dead:
			continue
		pr.t += dt
		pr.life -= dt
		if pr.kind == "bomb":
			var k: float = minf(1.0, pr.t / pr.dur)
			pr.pos = pr.sx.lerp(pr.tx, k)
			pr.z = sin(PI * k) * 80.0
			if k >= 1.0:
				pr.dead = true
				_explode(pr.tx, pr.radius, pr.dmg, pr.w)
				if pr.w.get("pool", false):
					fires.append({"pos": pr.tx, "t": 3.5, "color": "#9adf6a", "dmg": 8.0, "r": 70.0})
			continue
		if pr.has("boom"):
			if pr.boom.phase == "out":
				pr.boom.t += dt
				if pr.boom.t >= pr.boom.out:
					pr.boom.phase = "back"
					pr.hit.clear()
			else:
				var s: float = pr.v.length()
				var a: float = (p.pos - pr.pos).angle()
				var kk: float = minf(1.0, 10.0 * dt)
				pr.v = pr.v.lerp(Vector2.from_angle(a) * s * 1.15, kk)
				if pr.pos.distance_to(p.pos) < 26.0:
					pr.dead = true
		if pr.get("accel", false):
			var sp: float = minf(720.0, pr.v.length() + 320.0 * dt)
			pr.v = pr.v.normalized() * sp
		if pr.get("homing", false):
			var en = nearest_enemy(pr.pos, 340.0)
			if en != null:
				var sp: float = pr.v.length()
				var cur: float = pr.v.angle()
				var na: float = cur + clampf(angle_diff((en.pos - pr.pos).angle(), cur), -5.0 * dt, 5.0 * dt)
				pr.v = Vector2.from_angle(na) * sp
		pr.pos += pr.v * dt
		pr.trail.append(pr.pos)
		if pr.trail.size() > 6:
			pr.trail.pop_front()
		var dead := false
		if pr.pos.x - pr.r < inner.position.x:
			pr.pos.x = inner.position.x + pr.r
			dead = _bounce_or(pr, "x", 1.0)
		if pr.pos.x + pr.r > inner.end.x:
			pr.pos.x = inner.end.x - pr.r
			dead = _bounce_or(pr, "x", -1.0) or dead
		if pr.pos.y - pr.r < inner.position.y:
			pr.pos.y = inner.position.y + pr.r
			dead = _bounce_or(pr, "y", 1.0) or dead
		if pr.pos.y + pr.r > inner.end.y:
			pr.pos.y = inner.end.y - pr.r
			dead = _bounce_or(pr, "y", -1.0) or dead
		if not dead and not pr.has("boom"):
			for o in obs:
				var op := Vector2(o.x, o.y)
				if pr.pos.distance_to(op) < pr.r + o.r:
					if pr.get("bounce", 0) > 0:
						pr.bounce -= 1
						var n: Vector2 = (pr.pos - op).normalized()
						pr.v = pr.v.bounce(n)
						pr.pos = op + n * (o.r + pr.r + 1.0)
					else:
						dead = true
					break
		if pr.life <= 0.0:
			dead = true
		if dead:
			pr.dead = true
			if pr.get("explosive", false):
				_explode(pr.pos, 70.0, pr.dmg * 0.5, pr.w)
			continue
		if pr.owner == "player":
			for e in room.enemies:
				if e.dead or e.spawn_t > 0.0 or pr.hit.has(e):
					continue
				if pr.pos.distance_to(e.pos) < pr.r + e.r:
					pr.hit[e] = true
					var m: Array = pr.w.mods
					hit_enemy(e, pr.dmg, {"k": (e.pos - pr.pos).normalized(), "kb": 1.0, "burn": "burn" in m, "freeze": "freeze" in m, "chain": "chain" in m, "lifesteal": "lifesteal" in m})
					_on_proj_hit(pr, e)
					if pr.get("explosive", false):
						pr.dead = true
						_explode(pr.pos, 70.0, pr.dmg * 0.5, pr.w)
						break
					if pr.pierce > 0:
						pr.pierce -= 1
					else:
						pr.dead = true
						break
		else:
			var d: float = pr.pos.distance_to(p.pos)
			if not p.dash.is_empty() and p.dash.kind == "shield" and d < pr.r + p.r + 8.0:
				pr.dead = true
				_burst(pr.pos, "#9fc5ff", 5, 100.0, 0.3, 2.0)
			elif d < pr.r + p.r:
				pr.dead = true
				if p.inv <= 0.0:
					damage_player(pr.dmg, pr)
	projs = projs.filter(func(x): return not x.dead)

## Weapon effects that trigger when a projectile connects (fragments, shatter).
func _on_proj_hit(pr: Dictionary, e: Dictionary) -> void:
	var w: Dictionary = pr.w
	if w.get("shatter", false) or w.get("shards", false):
		var n: int = 8 if w.get("shatter", false) else 6
		RLData._uid += 1
		var frag := {"uid": RLData._uid, "arch": w.arch, "type": "proj", "rarity": w.rarity, "name": w.name, "mods": w.mods, "color": w.color, "dmg": 5.0, "cd": 1.0,
			"speed": 260.0, "count": 1, "spread": 0.0, "pierce": 0, "pr": 4.0, "life": 0.3, "kind": "shard"}
		for i in n:
			var a: float = i * TAU / n + randf_range(-0.2, 0.2)
			var fr := {"owner": "player", "pos": e.pos, "v": Vector2.from_angle(a) * frag.speed, "r": frag.pr, "dmg": frag.dmg, "life": frag.life, "t": 0.0,
				"color": "#dff8ff", "kind": "shard", "pierce": 0, "bounce": 0, "homing": false, "explosive": false, "w": frag, "hit": {e: true}, "dead": false, "z": 0.0, "trail": []}
			projs.append(fr)

func _bounce_or(pr: Dictionary, axis: String, sign: float) -> bool:
	if pr.get("bounce", 0) > 0:
		pr.bounce -= 1
		if axis == "x":
			pr.v.x = sign * absf(pr.v.x)
		else:
			pr.v.y = sign * absf(pr.v.y)
		_burst(pr.pos, pr.color, 3, 60.0, 0.25, 2.0)
		return false
	return true

# ------------------------------------------------------------------ ground effects / hazards / fx
func _burst(pos: Vector2, color: String, n: int, speed: float, life: float, r: float) -> void:
	for i in n:
		if parts.size() >= 500:
			return
		var a := randf_range(0.0, TAU)
		var s := randf_range(speed * 0.3, speed)
		parts.append({"pos": pos, "v": Vector2.from_angle(a) * s, "t": 0.0, "life": randf_range(life * 0.6, life), "r": randf_range(r * 0.6, r), "color": color})

func add_text(pos: Vector2, txt: String, color: String, small: bool = false) -> void:
	if texts.size() > 60:
		texts.pop_front()
	texts.append({"pos": pos, "txt": txt, "color": color, "t": 0.0, "life": 0.6 if small else 0.8, "small": small})

func _update_parts(dt: float) -> void:
	for q in parts:
		q.t += dt
		q.pos += q.v * dt
		q.v *= 1.0 - 3.0 * dt
	parts = parts.filter(func(q): return q.t < q.life)

func _update_texts(dt: float) -> void:
	for t in texts:
		t.t += dt
		t.pos.y -= 36.0 * dt
	texts = texts.filter(func(t): return t.t < t.life)

func _update_fx(dt: float) -> void:
	for f in fx:
		f.t += dt
	for s in slashes:
		s.t += dt
	fx = fx.filter(func(f): return f.t < f.dur)
	slashes = slashes.filter(func(s): return s.t < s.dur)

func _update_fires(dt: float) -> void:
	for f in fires:
		f.t -= dt
		var fr: float = f.get("r", 24.0)
		for e in room.enemies:
			if e.dead or e.spawn_t > 0.0 or e.fire_cd > 0.0:
				continue
			if f.pos.distance_to(e.pos) < fr + e.r:
				e.fire_cd = 0.3
				hit_enemy(e, f.dmg, {"dot": true})
	fires = fires.filter(func(f): return f.t > 0.0)

func _update_hazards(dt: float) -> void:
	for h in hazards:
		h.t += dt
		if not h.get("done", false) and h.t >= h.dur:
			h.done = true
			fx.append({"kind": "ring", "pos": h.pos, "r0": 10.0, "r1": h.r, "t": 0.0, "dur": 0.3, "color": h.color, "w": 5.0})
			_burst(h.pos, h.color, 16, 180.0, 0.5, 3.0)
			sfx("explode")
			if player.pos.distance_to(h.pos) < h.r + player.r * 0.5:
				damage_player(h.dmg, h)
	hazards = hazards.filter(func(h): return h.t < h.dur + 0.25)

# ------------------------------------------------------------------ items / chests / doors
func open_chest(ch: Dictionary) -> void:
	ch.opened = true
	sfx("chest")
	_burst(Vector2(ch.x, ch.y) - Vector2(0, 10), "#ffd54a", 22, 150.0, 0.7, 3.0)
	fx.append({"kind": "ring", "pos": Vector2(ch.x, ch.y), "r0": 10.0, "r1": 90.0, "t": 0.0, "dur": 0.5, "color": "#ffd54a", "w": 4.0})
	var boost: int = (depth - 1) * 2 + (2 if room.type == "treasure" else 0) + dungeon_idx * 2
	var rar: int = RLData.roll_rarity("chest", boost)
	var w := RLData.make_weapon(RLData.ARCH.keys().pick_random(), rar)
	room.items.append({"kind": "weapon", "pos": Vector2(ch.x, ch.y + 54.0), "w": w, "t": 0.0})
	if randf() < 0.4:
		room.items.append({"kind": "heart", "pos": Vector2(ch.x - 56.0, ch.y + 52.0), "t": 0.0})
	toast_msg("Сундук открыт! Внутри %s оружие" % RLData.RARITIES[rar].name.to_lower() if rar >= 3 else "Сундук открыт", 2.5)

func pickup_weapon(it: Dictionary) -> void:
	var p := player
	var name: String = it.w.name
	var empty := -1
	for i in 2:
		if p.weapons[i] == null:
			empty = i
			break
	if empty >= 0:
		p.weapons[empty] = it.w
		p.active = empty
		room.items.erase(it)
		toast_msg("Подобрано: %s" % name, 2.5)
	else:
		var old: Dictionary = p.weapons[p.active]
		p.weapons[p.active] = it.w
		it.w = old
		toast_msg("Подобрано: %s  ·  выброшено: %s" % [name, old.name], 3.0)
	stats.found += 1
	sfx("pickup")
	hud_dirty = true
	p.cd = maxf(p.cd, 0.25)

func nearest_interact() -> Dictionary:
	var p := player
	var best = null
	var bd := 1e9
	var kind := ""
	for it in room.items:
		if it.kind != "weapon":
			continue
		var d: float = p.pos.distance_to(it.pos)
		if d < 60.0 and d < bd:
			bd = d
			best = it
			kind = "weapon"
	for ch in room.chests:
		if ch.opened:
			continue
		var d: float = p.pos.distance_to(Vector2(ch.x, ch.y))
		if d < 66.0 and d < bd:
			bd = d
			best = ch
			kind = "chest"
	return {"obj": best, "kind": kind}

func interact() -> void:
	if not trans.is_empty() or state != "play":
		return
	var n := nearest_interact()
	if n.obj == null:
		return
	if n.kind == "chest":
		if not room.cleared:
			toast_msg("Сначала уничтожите всех врагов", 2.0)
			return
		open_chest(n.obj)
	else:
		pickup_weapon(n.obj)

func _update_items(dt: float) -> void:
	var p := player
	for it in room.items:
		it.t += dt
		if it.kind == "heart":
			var d: float = it.pos.distance_to(p.pos)
			if d < 100.0 and p.hp < p.max_hp:
				it.pos += (p.pos - it.pos).normalized() * ((100.0 - d) * 7.0 + 60.0) * dt
			if d < 22.0 and p.hp < p.max_hp:
				it.dead = true
				p.hp = mini(p.max_hp, p.hp + 20)
				add_text(p.pos + Vector2(0, -26), "+20", "#ff7a8a")
				sfx("heart")
	room.items = room.items.filter(func(i): return not i.get("dead", false))
	if room.portal != null and p.pos.distance_to(room.portal.pos) < 44.0:
		_win_dungeon()

func _win_dungeon() -> void:
	if state != "play":
		return
	state = "win"
	sfx("win")
	ended.emit(true)

func _check_room_state() -> void:
	if not room.cleared and room.enemies.is_empty():
		room.cleared = true
		if room.type != "start":
			sfx("door")
			toast_msg("Комната зачищена — сундук можно открыть" if room.type == "treasure" else "Комната зачищена — двери открыты", 2.0)
		hud_dirty = true

func _check_doors() -> void:
	var p := player
	if not room.cleared:
		return
	var inner := RLDungeon.room_inner(room)
	var c := RLDungeon.room_center(room)
	var lat := 36.0
	for d in RLData.DIRS:
		var n = RLDungeon.neighbor(dungeon, room, d)
		if n == null:
			continue
		if d.id == "up" and p.mv.y < 0.0 and p.pos.y <= inner.position.y + p.r + 1.0 and absf(p.pos.x - c.x) < lat:
			_start_transition(d, n)
			return
		if d.id == "down" and p.mv.y > 0.0 and p.pos.y >= inner.end.y - p.r - 1.0 and absf(p.pos.x - c.x) < lat:
			_start_transition(d, n)
			return
		if d.id == "left" and p.mv.x < 0.0 and p.pos.x <= inner.position.x + p.r + 1.0 and absf(p.pos.y - c.y) < lat:
			_start_transition(d, n)
			return
		if d.id == "right" and p.mv.x > 0.0 and p.pos.x >= inner.end.x - p.r - 1.0 and absf(p.pos.y - c.y) < lat:
			_start_transition(d, n)
			return

func _start_transition(d: Dictionary, next: Dictionary) -> void:
	var p := player
	var inner := RLDungeon.room_inner(next)
	var target: Vector2 = inner.position + inner.size * 0.5
	if d.id == "up":
		target = Vector2(target.x, inner.end.y - p.r - 16.0)
	elif d.id == "down":
		target = Vector2(target.x, inner.position.y + p.r + 16.0)
	elif d.id == "left":
		target = Vector2(inner.end.x - p.r - 16.0, target.y)
	else:
		target = Vector2(inner.position.x + p.r + 16.0, target.y)
	var cur := RLDungeon.room_center(room)
	if d.v.x != 0:
		p.pos.y = cur.y
	else:
		p.pos.x = cur.x
	_spawn_enemies(next, target)
	trans = {"from": room, "to": next, "dir": d.id, "t": 0.0, "dur": 0.5, "sx": p.pos.x, "sy": p.pos.y, "tx": target.x, "ty": target.y}
	projs = []
	slashes = []
	fires = []
	hazards = []
	p.burst = {}
	p.dash = {}
	sfx("door")

func _update_transition(dt: float) -> void:
	trans.t += dt
	var k: float = ease_in_out(minf(1.0, trans.t / trans.dur))
	player.pos = Vector2(lerpf(trans.sx, trans.tx, k), lerpf(trans.sy, trans.ty, k))
	if trans.t >= trans.dur:
		var to: Dictionary = trans.to
		var dir: String = trans.dir
		trans = {}
		enter_room(to, dir)

func ease_in_out(t: float) -> float:
	return 2.0 * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0

func _update_camera() -> void:
	var c: Vector2
	if not trans.is_empty():
		var k: float = ease_in_out(minf(1.0, trans.t / trans.dur))
		c = RLDungeon.room_center(trans.from).lerp(RLDungeon.room_center(trans.to), k)
	else:
		c = RLDungeon.room_center(room)
	cam = c - Vector2(RLData.ROOM_CX, RLData.ROOM_CY)

# ------------------------------------------------------------------ rendering
func _draw() -> void:
	if room.is_empty():
		return
	var rooms: Array = [trans.from, trans.to] if not trans.is_empty() else [room]
	for r in rooms:
		_draw_room(r)
	for r in rooms:
		for it in r.items:
			_draw_item(it)
	_draw_fires()
	_draw_hazards()
	_draw_slashes()
	for r in rooms:
		for e in r.enemies:
			_draw_enemy(e)
	for pr in projs:
		if pr.owner == "enemy":
			_draw_projectile(pr)
	_draw_player()
	for pr in projs:
		if pr.owner == "player":
			_draw_projectile(pr)
	_draw_fx()
	_draw_parts()
	_draw_texts()

func _theme() -> Dictionary:
	return RLData.dungeon(dungeon_idx)

func _draw_room(r: Dictionary) -> void:
	var th := _theme()
	var o := RLDungeon.room_origin(r)
	var inner := RLDungeon.room_inner(r)
	var c1 := RLDraw.col(th.floor1)
	var c2 := RLDraw.col(th.floor2)
	# walls
	draw_rect(Rect2(o, Vector2(RLData.ROOM_W, RLData.ROOM_H)), RLDraw.col(th.wall))
	var brick := Color(0, 0, 0, 0.38)
	var y := o.y
	var row := 0
	while y < o.y + RLData.ROOM_H + 1.0:
		draw_line(Vector2(o.x, y), Vector2(o.x + RLData.ROOM_W, y), brick, 2.0)
		var off := 24.0 if row % 2 == 1 else 0.0
		var x := o.x + off
		while x < o.x + RLData.ROOM_W:
			draw_line(Vector2(x, y), Vector2(x, minf(y + 24.0, o.y + RLData.ROOM_H)), brick, 2.0)
			x += 48.0
		draw_rect(Rect2(o.x, y, RLData.ROOM_W, 2.0), Color(1, 1, 1, 0.045))
		y += 24.0
		row += 1
	# floor tiles
	var tile := 48.0
	var tx := 0
	while tx * tile < inner.size.x:
		var ty := 0
		while ty * tile < inner.size.y:
			var p := inner.position + Vector2(tx * tile, ty * tile)
			var h := _hash(tx, ty)
			draw_rect(Rect2(p, Vector2(tile, tile)), c2 if (tx + ty) % 2 == 0 else c1)
			draw_rect(Rect2(p, Vector2(tile, tile)), Color(1, 1, 1, 0.012 + h * 0.02))
			draw_rect(Rect2(p + Vector2(0.5, 0.5), Vector2(tile - 1.0, tile - 1.0)), Color(0, 0, 0, 0.25), false, 1.0)
			if h > 0.86:
				draw_polyline(PackedVector2Array([p + Vector2(10 + h * 10, 12), p + Vector2(22 + h * 8, 26), p + Vector2(18 + h * 10, 40)]), Color(0, 0, 0, 0.35), 1.0, true)
			elif h < 0.07:
				RLDraw.circle(self, p + Vector2(14 + h * 200, 30), 2.0, Color(1, 1, 1, 0.06))
			ty += 1
		tx += 1
	# wall shadows onto the floor
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 18)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - 18.0), Vector2(inner.size.x, 18)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(inner.position, Vector2(18, inner.size.y)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(Vector2(inner.end.x - 18.0, inner.position.y), Vector2(18, inner.size.y)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(inner.position, inner.size), Color(1, 1, 1, 0.09), false, 2.0)
	# room tint
	var tint: Array = th.boss_tint if r.type == "boss" else (th.treasure_tint if r.type == "treasure" else (th.tint if r.type == "start" else []))
	if tint.size() == 2:
		draw_rect(inner, RLDraw.alpha(tint[0], tint[1]))
	if r.type == "start":
		var sc := RLDungeon.room_center(r)
		RLDraw.rrect(self, Rect2(sc - Vector2(110, 70), Vector2(220, 140)), 14, RLDraw.col("#4a1e2a"), 4, RLDraw.col("#8a2a33"))
	_draw_torches(r)
	for d in RLData.DIRS:
		var n = RLDungeon.neighbor(dungeon, r, d)
		if n != null:
			_draw_door(r, d, n)
	for ob in r.obstacles:
		_draw_obstacle(ob)
	for ch in r.chests:
		_draw_chest(ch, r)
	if r.portal != null:
		_draw_portal(r.portal)

func _hash(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0

func _draw_torches(r: Dictionary) -> void:
	var th := _theme()
	var o := RLDungeon.room_origin(r)
	var pts: Array = []
	for x in [250.0, 500.0, 750.0, 1000.0]:
		pts.append(Vector2(o.x + x, o.y + 24.0))
		pts.append(Vector2(o.x + x, o.y + RLData.ROOM_H - 24.0))
	for yy in [215.0, 425.0]:
		pts.append(Vector2(o.x + 24.0, o.y + yy))
		pts.append(Vector2(o.x + RLData.ROOM_W - 24.0, o.y + yy))
	var crystal: bool = dungeon_idx == 1
	for i in pts.size():
		var p: Vector2 = pts[i]
		var f: float = sin(time * 11.0 + i * 1.7) * 2.0 + sin(time * 23.0 + i)
		RLDraw.glow(self, p, 72.0, RLDraw.alpha(th.torch_glow[0], th.torch_glow[1] * (1.0 + 0.1 * sin(time * 9.0 + i))))
		if crystal:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 10), p + Vector2(0, -14 - f * 0.5), p + Vector2(6, 10)]), RLDraw.col(th.torch))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 6), p + Vector2(0, -9 - f * 0.5), p + Vector2(3, 6)]), RLDraw.col(th.torch_core))
		else:
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(4, 12)), RLDraw.col(th.torch_wood))
			RLDraw.ellipse(self, p + Vector2(0, -7 + f * 0.3), 5.0, 8.0 + f * 0.4, RLDraw.col(th.torch))
			RLDraw.ellipse(self, p + Vector2(0, -5), 2.5, 4.0 + f * 0.2, RLDraw.col(th.torch_core))

func _draw_door(r: Dictionary, d: Dictionary, n: Dictionary) -> void:
	var dp := RLDungeon.door_pos(r, d)
	var open: bool = r.cleared or (not trans.is_empty() and trans.to.gx == r.gx and trans.to.gy == r.gy)
	var horiz: bool = d.v.x != 0.0
	draw_rect(dp, RLDraw.col(_theme().passage))
	draw_rect(Rect2(dp.get_center() - Vector2(dp.size.x * 0.5, 1.0), Vector2(dp.size.x, 2.0)) if horiz else Rect2(dp.get_center() - Vector2(1.0, dp.size.y * 0.5), Vector2(2.0, dp.size.y)), Color(1, 1, 1, 0.035))
	if not open:
		var bars := RLDraw.col("#5a5566")
		if horiz:
			var yy := dp.position.y + 8.0
			while yy < dp.end.y - 2.0:
				draw_rect(Rect2(dp.position.x + 6.0, yy, dp.size.x - 12.0, 4.0), bars)
				yy += 12.0
			draw_rect(Rect2(dp.get_center().x - 2.0, dp.position.y, 4.0, dp.size.y), RLDraw.col("#8a8496"))
		else:
			var xx := dp.position.x + 8.0
			while xx < dp.end.x - 2.0:
				draw_rect(Rect2(xx, dp.position.y + 6.0, 4.0, dp.size.y - 12.0), bars)
				xx += 12.0
			draw_rect(Rect2(dp.position.x, dp.get_center().y - 2.0, dp.size.x, 4.0), RLDraw.col("#8a8496"))
	else:
		var col := "#ff5a4a" if n.type == "boss" else ("#ffcf5a" if n.type == "treasure" else "#8a8496")
		draw_rect(Rect2(dp.position + Vector2(1.5, 1.5), dp.size - Vector2(3.0, 3.0)), RLDraw.col(col), false, 3.0)
	if n.type == "boss":
		_draw_skull(dp.get_center(), 9.0)
	elif n.type == "treasure":
		draw_set_transform(dp.get_center(), PI / 4.0, Vector2.ONE)
		draw_rect(Rect2(-5, -5, 10, 10), RLDraw.col("#ffcf5a"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_skull(p: Vector2, s: float) -> void:
	RLDraw.circle(self, p + Vector2(0, -1), s, RLDraw.col("#f3eee0"))
	draw_rect(Rect2(p + Vector2(-s * 0.6, s * 0.3), Vector2(s * 1.2, s * 0.6)), RLDraw.col("#f3eee0"))
	RLDraw.circle(self, p + Vector2(-s * 0.38, -s * 0.15), s * 0.28, RLDraw.col("#1a1a2a"))
	RLDraw.circle(self, p + Vector2(s * 0.38, -s * 0.15), s * 0.28, RLDraw.col("#1a1a2a"))

func _draw_obstacle(o: Dictionary) -> void:
	var p := Vector2(o.x, o.y)
	RLDraw.ellipse(self, p + Vector2(3, 7), o.r * 1.05, o.r * 0.6, Color(0, 0, 0, 0.35))
	if o.kind == "rock":
		var pts := PackedVector2Array()
		var seed_i := int(o.seed * 1000.0)
		for i in 8:
			var a := i * TAU / 8.0
			var rr: float = o.r * (0.85 + _hash(i, seed_i) * 0.3)
			pts.append(p + Vector2(cos(a) * rr, sin(a) * rr * 0.9))
		draw_colored_polygon(pts, RLDraw.col("#3b3747") if dungeon_idx == 0 else RLDraw.col("#33465e"))
		RLDraw.ellipse(self, p + Vector2(-o.r * 0.25, -o.r * 0.3), o.r * 0.45, o.r * 0.3, Color(1, 1, 1, 0.09))
		draw_line(p + Vector2(-o.r * 0.4, o.r * 0.1), p + Vector2(o.r * 0.1, o.r * 0.5), Color(0, 0, 0, 0.3), 1.5, true)
	else:
		var s: float = o.r * 1.5
		var base := "#464054" if dungeon_idx == 0 else "#3b5573"
		draw_rect(Rect2(p - Vector2(s * 0.5, s * 0.5) + Vector2(4, 8), Vector2(s, s)), RLDraw.col("#2e2a3a") if dungeon_idx == 0 else RLDraw.col("#1c2c40"))
		draw_rect(Rect2(p - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), RLDraw.col(base))
		draw_rect(Rect2(p - Vector2(s * 0.5, s * 0.5), Vector2(s, s * 0.3)), RLDraw.col("#5a5368") if dungeon_idx == 0 else RLDraw.col("#4f6f93"))
		draw_rect(Rect2(p - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), Color(0, 0, 0, 0.35), false, 2.0)

func _draw_chest(ch: Dictionary, r: Dictionary) -> void:
	var p := Vector2(ch.x, ch.y)
	var can_open: bool = r.cleared and not ch.opened
	RLDraw.ellipse(self, p + Vector2(2, 14), 26.0, 10.0, Color(0, 0, 0, 0.35))
	if can_open:
		RLDraw.glow(self, p, 56.0, RLDraw.alpha("#ffd25a", 0.35 + 0.08 * sin(time * 3.0)))
	if ch.opened:
		RLDraw.rrect(self, Rect2(p + Vector2(-22, -12), Vector2(44, 26)), 4, RLDraw.col("#4a2a12"))
		draw_rect(Rect2(p + Vector2(-18, -10), Vector2(36, 8)), RLDraw.col("#2a1808"))
		draw_rect(Rect2(p + Vector2(-4, -2), Vector2(8, 14)), RLDraw.col("#d9a441"))
		RLDraw.rrect(self, Rect2(p + Vector2(-22, -30), Vector2(44, 12)), 4, RLDraw.col("#5a3312"))
		draw_rect(Rect2(p + Vector2(-16, -9), Vector2(32, 6)), Color(1, 0.83, 0.35, 0.35))
	else:
		RLDraw.rrect(self, Rect2(p + Vector2(-22, -12), Vector2(44, 26)), 4, RLDraw.col("#7c4a1e"))
		RLDraw.rrect(self, Rect2(p + Vector2(-24, -18), Vector2(48, 14)), 6, RLDraw.col("#8f5a26"))
		RLDraw.rrect(self, Rect2(p + Vector2(-22, -12), Vector2(44, 26)), 4, Color(0, 0, 0, 0), 2, Color(0, 0, 0, 0.35))
		draw_rect(Rect2(p + Vector2(-4, -18), Vector2(8, 32)), RLDraw.col("#e0b34a"))
		RLDraw.circle(self, p + Vector2(0, -2), 4.0, RLDraw.col("#e0b34a"))
		draw_rect(Rect2(p + Vector2(-1.5, -2), Vector2(3, 6)), RLDraw.col("#5a3a10"))

func _draw_portal(pt: Dictionary) -> void:
	var p: Vector2 = pt.pos
	RLDraw.glow(self, p, 60.0, Color(0.6, 0.9, 1.0, 0.75))
	for i in 4:
		var col := Color(0.67, 0.94, 1.0, 0.75 - i * 0.15)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.55))
		draw_arc(Vector2.ZERO, 20.0 + i * 8.0, time * (1.2 + i * 0.4), time * (1.2 + i * 0.4) + 4.2, 24, col, 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if randf() < 0.3 and parts.size() < 500:
		parts.append({"pos": p + Vector2(randf_range(-24, 24), randf_range(-10, 10)), "v": Vector2(randf_range(-10, 10), -randf_range(30, 70)), "t": 0.0, "life": 0.8, "r": 2.5, "color": "#bdf0ff"})
	RLDraw.text(self, p + Vector2(0, -46), "ПОРТАЛ", Color(0.74, 0.94, 1.0), 12, true, 3)

func _draw_item(it: Dictionary) -> void:
	if it.kind == "heart":
		var y: float = it.pos.y + sin(time * 3.0 + it.pos.x) * 3.0
		var p := Vector2(it.pos.x, y)
		RLDraw.circle(self, p + Vector2(-4, -1), 7.0, RLDraw.col("#ff4d6d"))
		RLDraw.circle(self, p + Vector2(4, -1), 7.0, RLDraw.col("#ff4d6d"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-10.5, -2), p + Vector2(10.5, -2), p + Vector2(0, 11)]), RLDraw.col("#ff4d6d"))
		RLDraw.circle(self, p + Vector2(-4, -4), 2.2, Color(1, 1, 1, 0.55))
		return
	var w: Dictionary = it.w
	var rc := RLDraw.col(RLData.RARITIES[w.rarity].color)
	var t: float = time * 2.0 + it.t
	var y: float = it.pos.y + sin(t) * 3.0
	var p := Vector2(it.pos.x, y)
	RLDraw.glow(self, p, 34.0, Color(rc, 0.55))
	if w.rarity >= 2:
		draw_rect(Rect2(p + Vector2(-10, -150), Vector2(20, 150)), Color(rc, 0.08 + 0.05 * (w.rarity - 2)))
	draw_set_transform(it.pos, 0.0, Vector2(1.0, 0.36))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(rc, 0.7), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	RLDraw.weapon_icon(self, w.arch, w.color, 1.05, RLData.RARITIES[w.rarity].color, p, -PI / 4.0 + sin(t * 0.7) * 0.15)

func _draw_fires() -> void:
	for f in fires:
		var k: float = minf(1.0, f.t / 0.6)
		RLDraw.glow(self, f.pos, f.get("r", 26.0), RLDraw.alpha(f.color, 0.5 * k))
		if randf() < 0.15 and parts.size() < 500:
			parts.append({"pos": f.pos + Vector2(randf_range(-14, 14), 0), "v": Vector2(randf_range(-10, 10), -randf_range(30, 60)), "t": 0.0, "life": 0.5, "r": 2.5, "color": f.color})

func _draw_hazards() -> void:
	for h in hazards:
		var k: float = minf(1.0, h.t / h.dur)
		var c := RLDraw.col(h.color)
		if not h.get("done", false):
			draw_set_transform(h.pos, 0.0, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, h.r, Color(c, 0.12 + 0.1 * k))
			draw_arc(Vector2.ZERO, h.r, 0.0, TAU, 32, Color(c, 0.7), 2.0, true)
			draw_circle(Vector2.ZERO, h.r * k, Color(c, 0.25))
			for i in 7:
				var a := i * TAU / 7.0 + time
				var q: Vector2 = Vector2.from_angle(a) * h.r * 0.7
				draw_colored_polygon(PackedVector2Array([q + Vector2(-4, 4), q + Vector2(0, -10 * k - 2), q + Vector2(4, 4)]), Color(c, 0.8))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_set_transform(h.pos, 0.0, Vector2(1.0, 0.6))
			for i in 7:
				var a := i * TAU / 7.0 + time
				var q: Vector2 = Vector2.from_angle(a) * h.r * 0.7
				draw_colored_polygon(PackedVector2Array([q + Vector2(-6, 6), q + Vector2(0, -26), q + Vector2(6, 6)]), Color(c, 0.9))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_slashes() -> void:
	for s in slashes:
		var k: float = s.t / s.dur
		draw_set_transform(s.pos, s.angle, Vector2.ONE)
		if s.get("kind", "") == "thrust":
			var L: float = s.length * (0.3 + 0.7 * minf(1.0, k * 3.0))
			draw_line(Vector2(12, 0), Vector2(12 + L, 0), Color(RLDraw.col(s.color), 1.0 - k), s.width * 0.5, true)
			draw_line(Vector2(12, 0), Vector2(12 + L, 0), Color(RLDraw.col(s.color), (1.0 - k) * 0.3), s.width * 1.6, true)
		else:
			var sw: float = s.arc * (0.6 + 0.4 * minf(1.0, k * 2.0))
			var cc := RLDraw.col(s.color)
			draw_arc(Vector2.ZERO, s.range * 0.85, -sw * 0.5, sw * 0.5, 32, Color(cc, (1.0 - k) * 0.9), 10.0 * (1.0 - k) + 1.0, true)
			draw_arc(Vector2.ZERO, s.range * 0.78, -sw * 0.5, sw * 0.5, 32, Color(cc, (1.0 - k) * 0.25), 22.0 * (1.0 - k) + 1.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_projectile(pr: Dictionary) -> void:
	var p: Vector2 = pr.pos - Vector2(0, pr.get("z", 0.0))
	var c := RLDraw.col(pr.color)
	if pr.kind == "bomb":
		RLDraw.ellipse(self, pr.pos + Vector2(0, 10), maxf(4.0, 11.0 - pr.z * 0.06), 5.0, Color(0, 0, 0, 0.3))
		RLDraw.weapon_icon(self, "bomb", "#9aa3ad", 0.8, "#ffab2e", p, 0.0)
		return
	var a: float = pr.v.angle()
	match pr.kind:
		"arrow":
			draw_set_transform(p, a, Vector2.ONE)
			draw_line(Vector2(-12, 0), Vector2(8, 0), c, 2.5, true)
			draw_colored_polygon(PackedVector2Array([Vector2(6, -4), Vector2(13, 0), Vector2(6, 4)]), c)
		"bolt":
			draw_set_transform(p, a, Vector2.ONE)
			draw_rect(Rect2(-12, -2, 22, 4), c)
			draw_colored_polygon(PackedVector2Array([Vector2(10, -4), Vector2(17, 0), Vector2(10, 4)]), c)
		"boomerang", "chakram", "star":
			RLDraw.weapon_icon(self, {"boomerang": "boomerang", "chakram": "chakram", "star": "stars"}[pr.kind], pr.color, 0.8, "#ffffff", p, pr.t * 16.0)
		"dagger":
			draw_set_transform(p, a, Vector2.ONE)
			draw_line(Vector2(-12, 0), Vector2(-6, 0), RLDraw.col("#8a5a2b"), 3.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-6, -3.5), Vector2(12, 0), Vector2(-6, 3.5)]), c)
		"ice", "shard":
			draw_set_transform(p, a, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(-pr.r, 0), Vector2(0, -pr.r * 0.8), Vector2(pr.r * 1.6, 0), Vector2(0, pr.r * 0.8)]), c)
			draw_colored_polygon(PackedVector2Array([Vector2(-pr.r, 0), Vector2(0, -pr.r * 0.8), Vector2(0, pr.r * 0.8)]), Color(1, 1, 1, 0.45))
		"flame":
			RLDraw.glow(self, p, pr.r * 3.5, Color(c, 0.6))
			RLDraw.circle(self, p, pr.r, c)
			RLDraw.circle(self, p + Vector2(-pr.r * 0.3, -pr.r * 0.3), pr.r * 0.45, RLDraw.col("#ffd54a"))
		_:
			for i in pr.trail.size():
				var q: Vector2 = pr.trail[i]
				var kk: float = float(i + 1) / pr.trail.size()
				RLDraw.circle(self, q, pr.r * kk * 0.9, Color(c, 0.25 * kk))
			RLDraw.glow(self, p, pr.r * 2.6, Color(c, 0.6))
			RLDraw.circle(self, p, pr.r, c)
			RLDraw.circle(self, p - Vector2(pr.r * 0.3, pr.r * 0.3), pr.r * 0.35, Color(1, 1, 1, 0.75))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_fx() -> void:
	for f in fx:
		var k: float = minf(1.0, f.t / f.dur)
		var c := RLDraw.col(f.get("color", "#ffffff"))
		match f.kind:
			"ring":
				draw_arc(f.pos, f.r0 + (f.r1 - f.r0) * (1.0 - pow(1.0 - k, 3.0)), 0.0, TAU, 40, Color(c, (1.0 - k) * 0.9), f.w * (1.0 - k) + 1.0, true)
			"flash":
				RLDraw.circle(self, f.pos, f.r * (0.6 + 0.4 * k), Color(1.0, 0.95, 0.79, (1.0 - k) * 0.55))
			"beam":
				draw_line(f.a, f.b, Color(c, 1.0 - k), f.w * (1.0 - k * 0.5), true)
				draw_line(f.a, f.b, Color(c, (1.0 - k) * 0.35), f.w * 2.6, true)
			"bolt":
				draw_polyline(f.pts, Color(c, 1.0 - k), 2.5, true)
				draw_polyline(f.pts, Color(c, (1.0 - k) * 0.4), 8.0, true)
			"spawn":
				draw_arc(f.pos, f.r * (2.0 - k), 0.0, TAU, 32, Color(0.71, 0.48, 1.0, (1.0 - k) * 0.8), 3.0, true)

func _draw_parts() -> void:
	for q in parts:
		RLDraw.circle(self, q.pos, q.r, Color(RLDraw.col(q.color), 1.0 - q.t / q.life))

func _draw_texts() -> void:
	for t in texts:
		var k: float = t.t / t.life
		RLDraw.text(self, t.pos, t.txt, Color(RLDraw.col(t.color), 1.0 - k * k), 12 if t.small else 15, true, 3)

func _draw_player() -> void:
	var p := player
	if p.dead:
		return
	draw_set_transform(p.pos, 0.0, Vector2.ONE)
	var blink: bool = p.inv > 0.0 and p.dash.is_empty() and int(time * 24.0) % 2 == 0
	RLDraw.ellipse(self, Vector2(2, 12), 14.0, 6.0, Color(0, 0, 0, 0.35))
	if blink:
		RLDraw.circle(self, Vector2.ZERO, 13.0, Color(RLDraw.col(RLData.CLASSES[p.cls].color), 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	RLDraw.player_sprite(self, p.cls, p.aim, p.walk, time, p.pos)
	var w = p.weapons[p.active]
	if w != null:
		RLDraw.player_held_weapon(self, w, p.aim, p.pos)
		if w.type == "orbit" and not p.orbit.is_empty():
			var rad: float = w.radius + (24.0 if p.orbit.spin > 0.0 else 0.0)
			for i in int(w.blades):
				var a: float = p.orbit.a + i * TAU / w.blades
				RLDraw.weapon_icon(self, "daggers", w.color, 0.75, RLData.RARITIES[w.rarity].color, p.pos + Vector2.from_angle(a) * rad, a + PI / 2.0)
	if not p.dash.is_empty() and p.dash.kind == "shield":
		draw_set_transform(p.pos, 0.0, Vector2.ONE)
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 32, Color(0.63, 0.78, 1.0, 0.85), 4.0, true)
	if p.hurt_flash > 0.0:
		RLDraw.circle(self, p.pos, 16.0, Color(1.0, 0.19, 0.19, minf(0.6, p.hurt_flash * 1.5)))
	if p.slow > 0.0:
		RLDraw.circle(self, p.pos, 17.0, Color(0.56, 0.83, 1.0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_enemy(e: Dictionary) -> void:
	if e.dead:
		return
	draw_set_transform(e.pos, 0.0, Vector2.ONE)
	var base_a := 1.0
	if e.spawn_t > 0.0:
		var k: float = 1.0 - e.spawn_t / 0.8
		draw_arc(Vector2.ZERO, e.r * (2.0 - k), 0.0, TAU, 32, Color(0.71, 0.48, 1.0, 0.8), 3.0, true)
		base_a = maxf(0.15, k)
	if e.kind == "ghost":
		base_a *= 0.78
	var C := func(h: String) -> Color:
		var col := RLDraw.col(h)
		col.a *= base_a
		return col
	if not e.fly and e.kind != "boss":
		RLDraw.ellipse(self, Vector2(2, e.r * 0.8), e.r * 1.1, e.r * 0.45, Color(0, 0, 0, 0.35))
	var to_p: float = (player.pos - e.pos).angle()
	var dx := cos(to_p)
	var dy := sin(to_p)
	var icy: bool = e.slow_hit
	match e.kind:
		"slime":
			var sq: float = 1.15 if e.hop_t > 0.0 else 1.0 + sin(time * 5.0 + e.phase) * 0.06
			RLDraw.ellipse(self, Vector2(0, 2), e.r * sq, e.r * (2.0 - sq) * 0.9, C.call("#4fb8e0" if icy else "#3fa84a"))
			RLDraw.ellipse(self, Vector2(0, -1), e.r * 0.85 * sq, e.r * 0.8 * (2.0 - sq) * 0.9, C.call("#a8ecff" if icy else "#6fe07a"))
			RLDraw.circle(self, Vector2(dx * 5 - dy * 5, dy * 5 + dx * 5 - 3), 3.0, C.call("#ffffff"))
			RLDraw.circle(self, Vector2(dx * 5 + dy * 5, dy * 5 - dx * 5 - 3), 3.0, C.call("#ffffff"))
			RLDraw.circle(self, Vector2(dx * 6 - dy * 5, dy * 6 + dx * 5 - 3), 1.5, C.call("#1a1a2a"))
			RLDraw.circle(self, Vector2(dx * 6 + dy * 5, dy * 6 - dx * 5 - 3), 1.5, C.call("#1a1a2a"))
		"bat", "wisp":
			var f: float = sin(e.phase) * 7.0
			var wing: Color = C.call("#6d4fc0" if e.kind == "bat" else "#9fdfff")
			for s in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(s * 3, 0), Vector2(s * 14, -6 - f), Vector2(s * 19, 4 - f * 0.5), Vector2(s * 10, 7), Vector2(s * 3, 6)]), wing)
			RLDraw.circle(self, Vector2.ZERO, e.r, C.call(e.color))
			var eye: Color = C.call("#ff5a5a" if e.kind == "bat" else "#1a4a6a")
			RLDraw.circle(self, Vector2(dx * 4 - dy * 3, dy * 4 + dx * 3), 1.8, eye)
			RLDraw.circle(self, Vector2(dx * 4 + dy * 3, dy * 4 - dx * 3), 1.8, eye)
		"skeleton":
			RLDraw.circle(self, Vector2.ZERO, e.r, C.call("#d9d2c0"))
			RLDraw.circle(self, Vector2(0, -2), e.r * 0.8, C.call("#f3eee0"))
			RLDraw.circle(self, Vector2(dx * 3 - dy * 4 - 1, dy * 3 + dx * 4 - 3), 2.4, C.call("#1a1a2a"))
			RLDraw.circle(self, Vector2(dx * 3 + dy * 4 + 1, dy * 3 - dx * 4 - 3), 2.4, C.call("#1a1a2a"))
			draw_set_transform(e.pos, to_p, Vector2.ONE)
			draw_arc(Vector2(10, 0), 11.0, -1.3, 1.3, 12, C.call("#8a5a2b"), 2.5, true)
			draw_line(Vector2(10 + cos(1.3) * 11, -sin(1.3) * 11), Vector2(10 + cos(1.3) * 11, sin(1.3) * 11), C.call("#dddddd"), 1.0, true)
			draw_set_transform(e.pos, 0.0, Vector2.ONE)
		"ghost":
			draw_colored_polygon(PackedVector2Array([Vector2(-e.r, -2), Vector2(0, -e.r - 2), Vector2(e.r, -2), Vector2(e.r, 8), Vector2(0, 9), Vector2(-e.r, 8)]), C.call(e.color))
			RLDraw.circle(self, Vector2(dx * 3 - dy * 4, dy * 3 + dx * 4 - 3), 2.2, C.call("#1a2a3a"))
			RLDraw.circle(self, Vector2(dx * 3 + dy * 4, dy * 3 - dx * 4 - 3), 2.2, C.call("#1a2a3a"))
		"cultist":
			RLDraw.ellipse(self, Vector2(0, 2), e.r + 2, e.r, C.call("#1d3f5a" if icy else "#3a1545"))
			RLDraw.circle(self, Vector2.ZERO, e.r, C.call(e.color))
			RLDraw.circle(self, Vector2(dx * 2, dy * 2), e.r * 0.62, C.call("#142a3d" if icy else "#2a0f33"))
			RLDraw.circle(self, Vector2(dx * 4 - dy * 3.5, dy * 4 + dx * 3.5), 1.8, C.call("#bff0ff" if icy else "#ff7af5"))
			RLDraw.circle(self, Vector2(dx * 4 + dy * 3.5, dy * 4 - dx * 3.5), 1.8, C.call("#bff0ff" if icy else "#ff7af5"))
			draw_set_transform(e.pos, to_p, Vector2.ONE)
			draw_line(Vector2(-4, 12), Vector2(16, 12), C.call("#8a5a2b"), 2.5, true)
			RLDraw.circle(self, Vector2(18, 12), 3.5, C.call("#8fd8ff" if icy else "#e377ff"))
			draw_set_transform(e.pos, 0.0, Vector2.ONE)
		"golem":
			RLDraw.circle(self, Vector2.ZERO, e.r, C.call("#8fb3cc" if icy else "#6e5a44"))
			RLDraw.circle(self, Vector2(-2, -3), e.r * 0.82, C.call(e.color))
			var crack: Color = C.call("#5f7f99" if icy else "#4a3b2c")
			draw_line(Vector2(-10, -8), Vector2(-2, 0), crack, 2.0, true)
			draw_line(Vector2(4, -4), Vector2(12, 6), crack, 2.0, true)
			draw_line(Vector2(-6, 8), Vector2(2, 14), crack, 2.0, true)
			RLDraw.circle(self, Vector2(dx * 5 - dy * 6, dy * 5 + dx * 6 - 2), 2.5, C.call("#ff3030" if e.state == "telegraph" else "#ffb347"))
			RLDraw.circle(self, Vector2(dx * 5 + dy * 6, dy * 5 - dx * 6 - 2), 2.5, C.call("#ff3030" if e.state == "telegraph" else "#ffb347"))
		"crystal":
			var pulse: float = 1.0 + 0.06 * sin(time * 4.0 + e.phase)
			draw_set_transform(e.pos, e.phase, Vector2(pulse, pulse))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -e.r * 1.4), Vector2(e.r, 0), Vector2(0, e.r * 1.2), Vector2(-e.r, 0)]), C.call(e.color))
			var hl: Color = C.call("#ffffff")
			hl.a *= 0.35
			draw_colored_polygon(PackedVector2Array([Vector2(0, -e.r * 1.4), Vector2(e.r, 0), Vector2(0, 0)]), hl)
			draw_set_transform(e.pos, 0.0, Vector2.ONE)
		"boss":
			_draw_boss(e)
	if e.freeze > 0.0:
		RLDraw.circle(self, e.pos, e.r + 1.0, Color(0.56, 0.83, 1.0, 0.45 * base_a))
	if e.flash > 0.0:
		RLDraw.circle(self, e.pos, e.r + 1.0, Color(1, 1, 1, minf(0.85, e.flash * 9.0) * base_a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_boss(e: Dictionary) -> void:
	var queen: bool = e.type == "boss_queen"
	draw_set_transform(e.pos, 0.0, Vector2.ONE)
	if e.state == "telegraph":
		draw_set_transform(e.pos, e.charge_a, Vector2.ONE)
		draw_rect(Rect2(0, -28, 620, 56), Color(0.4, 0.8, 1.0, 0.2) if queen else Color(1.0, 0.24, 0.24, 0.2))
		draw_rect(Rect2(0, -28, 70, 56), Color(0.4, 0.8, 1.0, 0.5) if queen else Color(1.0, 0.24, 0.24, 0.5))
		draw_set_transform(e.pos, 0.0, Vector2.ONE)
	if e.state == "cast":
		RLDraw.circle(self, Vector2.ZERO, 76.0, Color(0.56, 0.9, 1.0, 0.12 + 0.08 * sin(time * 22.0)) if queen else Color(1.0, 0.31, 0.24, 0.12 + 0.08 * sin(time * 22.0)))
	RLDraw.ellipse(self, Vector2(4, 34), 50.0, 16.0, Color(0, 0, 0, 0.4))
	RLDraw.ellipse(self, Vector2(0, 10), 46.0, 40.0, RLDraw.col("#3a5a80" if queen else "#5a1e24"))
	RLDraw.ellipse(self, Vector2(0, 6), 40.0, 34.0, RLDraw.col("#5a86b0" if queen else "#8a2a33"))
	RLDraw.circle(self, Vector2.ZERO, 34.0, RLDraw.col("#d8eefc" if queen else "#cfc6b0"))
	RLDraw.circle(self, Vector2(-4, -6), 26.0, RLDraw.col("#f2fbff" if queen else "#efe8d6"))
	var rib := RLDraw.col("#9fc4de" if queen else "#b8ae95")
	for i in range(-1, 2):
		draw_line(Vector2(-14, 14 + i * 7), Vector2(14, 14 + i * 7), rib, 3.0, true)
	RLDraw.circle(self, Vector2(-42, 10), 10.0, RLDraw.col("#e6f4fc" if queen else "#d9d2bf"))
	RLDraw.circle(self, Vector2(42, 10), 10.0, RLDraw.col("#e6f4fc" if queen else "#d9d2bf"))
	var crown := RLDraw.col("#9fe8ff" if queen else "#d9a441")
	draw_colored_polygon(PackedVector2Array([Vector2(-30, -26), Vector2(-30, -44), Vector2(-15, -32), Vector2(0, -50), Vector2(15, -32), Vector2(30, -44), Vector2(30, -26)]), crown)
	var gem := RLDraw.col("#5fe0ff" if queen else "#ff4d6d")
	RLDraw.circle(self, Vector2(0, -31), 3.0, gem)
	RLDraw.circle(self, Vector2(-18, -30), 2.5, gem)
	RLDraw.circle(self, Vector2(18, -30), 2.5, gem)
	var ec := RLDraw.col("#ff3b3b" if (e.phase >= 2 and not queen) else ("#ff5ad6" if queen else "#7ce0ff"))
	RLDraw.circle(self, Vector2(-11, -6), 6.0, ec)
	RLDraw.circle(self, Vector2(11, -6), 6.0, ec)
	RLDraw.circle(self, Vector2(-11, -6), 2.5, RLDraw.col("#1a1a2a"))
	RLDraw.circle(self, Vector2(11, -6), 2.5, RLDraw.col("#1a1a2a"))
	draw_rect(Rect2(-10, 10, 20, 6), RLDraw.col("#2a1a1a"))
	for i in range(-1, 2):
		draw_rect(Rect2(i * 7 - 1.5, 10, 3, 6), RLDraw.col("#f2fbff" if queen else "#efe8d6"))

## Minimap drawn onto a HUD control (screen coordinates relative to that control).
func draw_minimap(c: CanvasItem, origin: Vector2) -> void:
	var minx := 1000000
	var miny := 1000000
	var maxx := -1000000
	var maxy := -1000000
	for r in dungeon.rooms:
		minx = mini(minx, r.gx)
		miny = mini(miny, r.gy)
		maxx = maxi(maxx, r.gx)
		maxy = maxi(maxy, r.gy)
	var cw := 30.0
	var ch := 20.0
	var gap := 4.0
	var w := (maxx - minx + 1) * (cw + gap) - gap
	var h := (maxy - miny + 1) * (ch + gap) - gap
	var ox := origin.x - w
	var oy := origin.y
	var known := func(r: Dictionary) -> bool:
		if r.visited or r.type == "boss":
			return true
		for d in RLData.DIRS:
			if RLDungeon.neighbor(dungeon, r, d) != null and RLDungeon.neighbor(dungeon, r, d).visited:
				return true
		return false
	RLDraw.rrect(c, Rect2(ox - 8, oy - 8, w + 16, h + 16), 8, Color(0.03, 0.03, 0.05, 0.6))
	var pos := func(r: Dictionary) -> Vector2:
		return Vector2(ox + (r.gx - minx) * (cw + gap), oy + (r.gy - miny) * (ch + gap))
	for r in dungeon.rooms:
		if not known.call(r):
			continue
		var p: Vector2 = pos.call(r)
		for dd in RLData.DIRS:
			if dd.v.x < 0 or dd.v.y < 0:
				continue
			var n = RLDungeon.neighbor(dungeon, r, dd)
			if n == null or not known.call(n):
				continue
			var q: Vector2 = pos.call(n)
			c.draw_line(p + Vector2(cw, ch) * 0.5, q + Vector2(cw, ch) * 0.5, RLDraw.col("#6c6280") if r.visited and n.visited else RLDraw.col("#3f3a50"), 3.0, true)
	for r in dungeon.rooms:
		if not known.call(r):
			continue
		var p: Vector2 = pos.call(r)
		var here: bool = r.gx == room.gx and r.gy == room.gy
		var fill := Color(0.35, 0.32, 0.48) if here else (RLDraw.col("#2e2940") if r.visited and r.cleared else (RLDraw.col("#3a2a3a") if r.visited else Color(0.08, 0.07, 0.12, 0.7)))
		RLDraw.rrect(c, Rect2(p, Vector2(cw, ch)), 4, fill, 2.0 if here else 1.0, RLDraw.col("#d9a441") if here else (RLDraw.col("#6c6280") if r.visited else RLDraw.col("#3f3a50")))
		if r.type == "boss":
			RLDraw.circle(c, p + Vector2(cw, ch) * 0.5, 4.0, RLDraw.col("#ff5a4a" if dungeon_idx == 0 else "#5fe0ff"))
		elif r.type == "treasure":
			c.draw_rect(Rect2(p + Vector2(cw, ch) * 0.5 - Vector2(3, 3), Vector2(6, 6)), RLDraw.col("#ffcf5a"))
		elif r.type == "start":
			RLDraw.circle(c, p + Vector2(cw, ch) * 0.5, 2.5, RLDraw.col("#8fd3ff"))
