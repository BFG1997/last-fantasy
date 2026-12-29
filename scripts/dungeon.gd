class_name RLDungeon
extends RefCounted
## Procedural dungeon layout and room helpers.

static func key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]

static func room_origin(r: Dictionary) -> Vector2:
	return Vector2(r.gx * RLData.ROOM_W, r.gy * RLData.ROOM_H)

static func room_center(r: Dictionary) -> Vector2:
	var o := room_origin(r)
	return o + Vector2(RLData.ROOM_W, RLData.ROOM_H) * 0.5

static func room_inner(r: Dictionary) -> Rect2:
	var o := room_origin(r)
	return Rect2(o.x + RLData.WALL, o.y + RLData.WALL, RLData.ROOM_W - 2.0 * RLData.WALL, RLData.ROOM_H - 2.0 * RLData.WALL)

## Rectangle of the door opening (in world coordinates) in direction d.
static func door_pos(r: Dictionary, d: Dictionary) -> Rect2:
	var o := room_origin(r)
	var cx := o.x + RLData.ROOM_W * 0.5
	var cy := o.y + RLData.ROOM_H * 0.5
	var w := RLData.WALL
	match d.id:
		"up":
			return Rect2(cx - 40, o.y, 80, w)
		"down":
			return Rect2(cx - 40, o.y + RLData.ROOM_H - w, 80, w)
		"left":
			return Rect2(o.x, cy - 40, w, 80)
		_:
			return Rect2(o.x + RLData.ROOM_W - w, cy - 40, w, 80)

static func neighbor(dungeon: Dictionary, r: Dictionary, d: Dictionary) -> Variant:
	return dungeon.map.get(key(r.gx + int(d.v.x), r.gy + int(d.v.y)))

static func neighbors_of(dungeon: Dictionary, r: Dictionary) -> Array:
	var out: Array = []
	for d in RLData.DIRS:
		var n = neighbor(dungeon, r, d)
		if n != null:
			out.append(n)
	return out

static func generate(didx: int, depth: int) -> Dictionary:
	var rooms: Array = []
	var map := {}
	var add := func(x: int, y: int) -> Dictionary:
		var r := {"gx": x, "gy": y, "type": "combat", "visited": false, "cleared": false, "enemies": [], "chests": [], "items": [],
			"obstacles": [], "portal": null, "depth": 0}
		rooms.append(r)
		map[key(x, y)] = r
		return r
	var start: Dictionary = add.call(0, 0)
	start.type = "start"
	start.cleared = true
	var target: int = mini(16, RLData.dungeon(didx).rooms + (depth - 1) * 2 + randi_range(0, 1))
	var guard := 0
	while rooms.size() < target and guard < 600:
		guard += 1
		var base: Dictionary = rooms.pick_random()
		var d: Dictionary = RLData.DIRS.pick_random()
		var nx: int = base.gx + int(d.v.x)
		var ny: int = base.gy + int(d.v.y)
		if map.has(key(nx, ny)):
			continue
		var adj := 0
		for dd in RLData.DIRS:
			if map.has(key(nx + int(dd.v.x), ny + int(dd.v.y))):
				adj += 1
		if adj > 1 and randf() < 0.7:
			continue
		add.call(nx, ny)
	# BFS depth from the start room
	var q: Array = [start]
	start.depth = 0
	var seen := {start: true}
	while not q.is_empty():
		var r: Dictionary = q.pop_front()
		for d in RLData.DIRS:
			var n = map.get(key(r.gx + int(d.v.x), r.gy + int(d.v.y)))
			if n != null and not seen.has(n):
				n.depth = r.depth + 1
				seen[n] = true
				q.append(n)
	var dead_ends: Array = rooms.filter(func(r): return r != start and _adj_count(map, r) == 1)
	var far: Array = dead_ends if dead_ends.size() > 0 else rooms.filter(func(r): return r != start)
	far.sort_custom(func(a, b): return a.depth > b.depth)
	var boss_room: Dictionary = far[0]
	boss_room.type = "boss"
	var cands: Array = far.slice(1)
	var n_treas: int = maxi(1, mini(2, cands.size()))
	for i in mini(n_treas, cands.size()):
		cands[i].type = "treasure"
	if rooms.filter(func(r): return r.type == "treasure").is_empty():
		var combat: Array = rooms.filter(func(r): return r.type == "combat" and r != start)
		if combat.size() > 0:
			combat.pick_random().type = "treasure"
	for r in rooms:
		populate_room(r, map)
	return {"rooms": rooms, "map": map, "start": start, "boss_room": boss_room, "index": didx}

static func _adj_count(map: Dictionary, r: Dictionary) -> int:
	var n := 0
	for d in RLData.DIRS:
		if map.has(key(r.gx + int(d.v.x), r.gy + int(d.v.y))):
			n += 1
	return n

static func populate_room(r: Dictionary, map: Dictionary) -> void:
	var inner := room_inner(r)
	var c := inner.position + inner.size * 0.5
	if r.type == "treasure":
		r.chests.append({"x": c.x, "y": c.y - 20.0, "opened": false})
	elif r.type == "combat" and randf() < 0.25:
		r.chests.append({"x": c.x + randf_range(-220, 220), "y": c.y + randf_range(-130, 130), "opened": false})
	var n := 0 if r.type == "boss" else (2 if r.type == "start" else randi_range(1, 4))
	for i in n:
		var pos = null
		for t in 30:
			if pos != null:
				break
			var p := Vector2(randf_range(inner.position.x + 70, inner.end.x - 70), randf_range(inner.position.y + 70, inner.end.y - 70))
			var ok := true
			for d in RLData.DIRS:
				if map.has(key(r.gx + int(d.v.x), r.gy + int(d.v.y))):
					var dp := door_pos(r, d)
					if p.distance_to(dp.get_center()) < 160.0:
						ok = false
					# keep the corridors from the room centre to every door free
					if d.v.y != 0 and absf(p.x - c.x) < 75.0:
						ok = false
					if d.v.x != 0 and absf(p.y - c.y) < 75.0:
						ok = false
			for ch in r.chests:
				if p.distance_to(Vector2(ch.x, ch.y)) < 130.0:
					ok = false
			for o in r.obstacles:
				if p.distance_to(Vector2(o.x, o.y)) < 95.0:
					ok = false
			if p.distance_to(c) < (150.0 if r.type == "start" else 70.0):
				ok = false
			if ok:
				pos = p
		if pos != null:
			r.obstacles.append({"x": pos.x, "y": pos.y, "r": randf_range(20, 27), "kind": "pillar" if randf() < 0.3 else "rock", "seed": randf()})

## A free spot inside room r, away from doors, obstacles, chests, other enemies and the point `avoid`.
static func random_free_pos(dungeon: Dictionary, r: Dictionary, avoid: Variant, min_avoid: float, min_doors: float) -> Vector2:
	var inner := room_inner(r)
	for i in 70:
		var p := Vector2(randf_range(inner.position.x + 44, inner.end.x - 44), randf_range(inner.position.y + 44, inner.end.y - 44))
		var ok := true
		if avoid != null and typeof(avoid) == TYPE_VECTOR2 and p.distance_to(avoid) < min_avoid:
			ok = false
		for d in RLData.DIRS:
			if neighbor(dungeon, r, d) != null:
				if p.distance_to(door_pos(r, d).get_center()) < min_doors:
					ok = false
		for o in r.obstacles:
			if p.distance_to(Vector2(o.x, o.y)) < o.r + 34.0:
				ok = false
		for ch in r.chests:
			if p.distance_to(Vector2(ch.x, ch.y)) < 70.0:
				ok = false
		for e in r.enemies:
			if p.distance_to(e.pos) < 64.0:
				ok = false
		if ok:
			return p
	return inner.position + inner.size * 0.5
