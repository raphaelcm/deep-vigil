extends RefCounted
## Procedural gray-box map: buildings with doors and windows, low walls, crates, containers.
## Reads: a seed and a size. Writes: a new TacMap plus spawn lists. Does NOT touch battle state.

const TacMap = preload("res://sim/tac_map.gd")
const Pathing = preload("res://sim/pathing.gd")


## Returns {"map": TacMap, "vigil_spawns": Array[Vector2i], "alien_spawns": Array[Vector2i], "seed": int}.
static func generate(seed: int, w: int = 30, h: int = 30) -> Dictionary:
	for attempt in range(50):
		var result := _try(seed + attempt * 7919, w, h)
		if not result.is_empty():
			return result
	push_error("map_gen: could not build a connected map")
	return {}


static func _try(seed: int, w: int, h: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var map := TacMap.new(w, h)
	var mrng := RandomNumberGenerator.new()  # materials only: its own stream, so layouts don't change
	mrng.seed = seed * 31 + 17
	var reserved := {}  # tiles inside or next to buildings: keep clutter out
	var buildings: Array = []

	for i in range(14):
		if buildings.size() >= 5:
			break
		var bw := rng.randi_range(5, 9)
		var bh := rng.randi_range(4, 7)
		var x0 := rng.randi_range(1, w - bw - 1)
		var y0 := rng.randi_range(2, h - bh - 7)
		var rect := Rect2i(x0, y0, bw, bh)
		var ok := true
		for b in buildings:
			if rect.grow(2).intersects(b):
				ok = false
				break
		if not ok:
			continue
		buildings.append(rect)
		_build(map, rng, rect, TacMap.Mat.CONCRETE if mrng.randf() < 0.4 else TacMap.Mat.BRICK)
		for y in range(y0 - 1, y0 + bh + 1):
			for x in range(x0 - 1, x0 + bw + 1):
				reserved[Vector2i(x, y)] = true

	# Low wall runs (half cover on edges).
	for i in range(9):
		var horizontal := rng.randf() < 0.5
		var length := rng.randi_range(2, 4)
		var t := Vector2i(rng.randi_range(1, w - 5), rng.randi_range(2, h - 4))
		var fence := TacMap.Mat.WOOD if mrng.randf() < 0.5 else TacMap.Mat.CONCRETE  # wooden fence or concrete barrier
		for k in range(length):
			var s := t + (Vector2i(k, 0) if horizontal else Vector2i(0, k))
			if not map.in_bounds(s) or reserved.has(s):
				break
			if horizontal:
				map.set_wall_n(s, TacMap.Cover.HALF, fence)
			else:
				map.set_wall_w(s, TacMap.Cover.HALF, fence)

	# Crates (half) and containers (full).
	for i in range(26):
		var t := Vector2i(rng.randi_range(0, w - 1), rng.randi_range(1, h - 4))
		if not reserved.has(t):
			map.set_obj(t, TacMap.Cover.HALF, TacMap.Mat.WOOD)
	for i in range(7):
		var t := Vector2i(rng.randi_range(1, w - 3), rng.randi_range(1, h - 5))
		var horizontal := rng.randf() < 0.5
		var t2 := t + (Vector2i(1, 0) if horizontal else Vector2i(0, 1))
		if not reserved.has(t) and not reserved.has(t2):
			map.set_obj(t, TacMap.Cover.FULL, TacMap.Mat.METAL)
			map.set_obj(t2, TacMap.Cover.FULL, TacMap.Mat.METAL)

	# Spawns: Vigil along the south edge, aliens in the northern half.
	var vigil: Array = []
	var cx := w / 2
	for dx in [-2, -1, 1, 2, -3, 3, 0, -4, 4]:
		for y in [h - 2, h - 1, h - 3]:
			var t := Vector2i(cx + dx, y)
			if map.walkable(t) and not vigil.has(t):
				vigil.append(t)
				break
		if vigil.size() == 4:
			break
	if vigil.size() < 4:
		return {}

	var search := Pathing.reachable(map, vigil[0], 9999.0, {})
	var reach: Dictionary = search["cost"]
	var walk_count := 0
	for y in range(h):
		for x in range(w):
			if map.walkable(Vector2i(x, y)):
				walk_count += 1
	if reach.size() < walk_count * 0.85:
		return {}
	for v in vigil:
		if not reach.has(v):
			return {}

	var aliens: Array = []
	var tries := 0
	while aliens.size() < 8 and tries < 400:
		tries += 1
		var t := Vector2i(rng.randi_range(1, w - 2), rng.randi_range(1, h / 2))
		if not reach.has(t) or aliens.has(t):
			continue
		var spaced := true
		for a in aliens:
			if Vector2(a).distance_to(Vector2(t)) < 3.0:
				spaced = false
				break
		if spaced:
			aliens.append(t)
	if aliens.size() < 8:
		return {}
	return {"map": map, "vigil_spawns": vigil, "alien_spawns": aliens, "seed": seed}


## A building: outer walls of `mat`, glass windows, a wooden partition, wooden clutter.
static func _build(map: TacMap, rng: RandomNumberGenerator, r: Rect2i, mat: int) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x  # one past the east column
	var y1 := r.end.y  # one past the south row
	# Perimeter: full walls, some windows (half), and doors (gaps).
	var edges: Array = []  # [tile, "n"|"w"]
	for x in range(x0, x1):
		edges.append([Vector2i(x, y0), "n"])
		if map.in_bounds(Vector2i(x, y1)):
			edges.append([Vector2i(x, y1), "n"])
	for y in range(y0, y1):
		edges.append([Vector2i(x0, y), "w"])
		if map.in_bounds(Vector2i(x1, y)):
			edges.append([Vector2i(x1, y), "w"])
	for e in edges:
		_set_edge(map, e, TacMap.Cover.FULL, mat)
	var doors := rng.randi_range(2, 3)
	for i in range(doors):
		_set_edge(map, edges[rng.randi_range(0, edges.size() - 1)], TacMap.Cover.NONE)
	var windows := rng.randi_range(1, 3)
	for i in range(windows):
		var e: Array = edges[rng.randi_range(0, edges.size() - 1)]
		if _get_edge(map, e) == TacMap.Cover.FULL:
			_set_edge(map, e, TacMap.Cover.HALF, TacMap.Mat.GLASS)
	# Interior partition with a doorway.
	if r.size.x >= 7:
		var px := x0 + r.size.x / 2
		var gap := rng.randi_range(y0, y1 - 1)
		for y in range(y0, y1):
			if y != gap:
				map.set_wall_w(Vector2i(px, y), TacMap.Cover.FULL, TacMap.Mat.WOOD)
	# A little interior clutter.
	for i in range(rng.randi_range(0, 2)):
		var t := Vector2i(rng.randi_range(x0 + 1, x1 - 2), rng.randi_range(y0 + 1, y1 - 2))
		map.set_obj(t, TacMap.Cover.HALF, TacMap.Mat.WOOD)


static func _set_edge(map: TacMap, e: Array, kind: int, mat: int = TacMap.Mat.DEFAULT) -> void:
	if e[1] == "n":
		map.set_wall_n(e[0], kind, mat)
	else:
		map.set_wall_w(e[0], kind, mat)


static func _get_edge(map: TacMap, e: Array) -> int:
	return map.wall_n[map.idx(e[0])] if e[1] == "n" else map.wall_w[map.idx(e[0])]
