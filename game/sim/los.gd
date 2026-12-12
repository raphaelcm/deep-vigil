extends RefCounted
## Line of sight and projectile tracing over a TacMap.
## Reads: the map. Writes: nothing (pure queries).

const TacMap = preload("res://sim/tac_map.gd")

const STEP := 0.05
const PEEK := 0.4


static func center(t: Vector2i) -> Vector2:
	return Vector2(t.x + 0.5, t.y + 0.5)


static func dist(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a).distance_to(Vector2(b))


## Walks a segment and returns the ordered list of crossings:
##   {"kind": "edge", "tile": Vector2i, "side": String, "cover": int, "into": Vector2i}
##   {"kind": "tile", "tile": Vector2i}
## Diagonal corner crossings pick the more open of the two orthogonal routes.
static func trace(map: TacMap, from_pt: Vector2, to_pt: Vector2) -> Array:
	# Exact grid traversal (Amanatides & Woo).
	var out: Array = []
	var d := to_pt - from_pt
	if d.length() <= 0.0001:
		return out
	var cur := Vector2i(floori(from_pt.x), floori(from_pt.y))
	var step_x: int = 1 if d.x > 0 else -1
	var step_y: int = 1 if d.y > 0 else -1
	var t_delta_x: float = INF if d.x == 0 else abs(1.0 / d.x)
	var t_delta_y: float = INF if d.y == 0 else abs(1.0 / d.y)
	var t_max_x := INF
	if d.x > 0:
		t_max_x = (cur.x + 1 - from_pt.x) / d.x
	elif d.x < 0:
		t_max_x = (from_pt.x - cur.x) / -d.x
	var t_max_y := INF
	if d.y > 0:
		t_max_y = (cur.y + 1 - from_pt.y) / d.y
	elif d.y < 0:
		t_max_y = (from_pt.y - cur.y) / -d.y
	var guard := 0
	while guard < 4096:
		guard += 1
		var nxt: Vector2i
		if abs(t_max_x - t_max_y) < 1e-9:
			if t_max_x > 1.0:
				break
			nxt = cur + Vector2i(step_x, step_y)
			# Exact corner: go through the more open intermediate tile.
			var r1 := Vector2i(nxt.x, cur.y)
			var r2 := Vector2i(cur.x, nxt.y)
			var mid := r1 if _route_score(map, cur, r1, nxt) <= _route_score(map, cur, r2, nxt) else r2
			_cross(map, cur, mid, out)
			_cross(map, mid, nxt, out)
			t_max_x += t_delta_x
			t_max_y += t_delta_y
		elif t_max_x < t_max_y:
			if t_max_x > 1.0:
				break
			nxt = cur + Vector2i(step_x, 0)
			_cross(map, cur, nxt, out)
			t_max_x += t_delta_x
		else:
			if t_max_y > 1.0:
				break
			nxt = cur + Vector2i(0, step_y)
			_cross(map, cur, nxt, out)
			t_max_y += t_delta_y
		cur = nxt
		if not map.in_bounds(cur):
			break
	return out


static func _cross(map: TacMap, a: Vector2i, b: Vector2i, out: Array) -> void:
	var c := map.edge_between(a, b)
	if c != TacMap.Cover.NONE and map.in_bounds(a) and map.in_bounds(b):
		var key := map.edge_key(a, b)
		out.append({"kind": "edge", "tile": key[0], "side": key[1], "cover": c, "into": b})
	out.append({"kind": "tile", "tile": b})


static func _route_score(map: TacMap, a: Vector2i, mid: Vector2i, b: Vector2i) -> int:
	return map.edge_between(a, mid) + map.obj_at(mid) + map.edge_between(mid, b)


## True if a sight line between the two points is not blocked by full walls or full objects.
static func _clear(map: TacMap, from_pt: Vector2, to_pt: Vector2, end_tile: Vector2i) -> bool:
	for c in trace(map, from_pt, to_pt):
		if c["kind"] == "edge":
			if c["cover"] == TacMap.Cover.FULL:
				return false
		else:
			var t: Vector2i = c["tile"]
			if not map.in_bounds(t):
				return false
			if t != end_tile and map.obj_at(t) == TacMap.Cover.FULL:
				return false
	return true


## Line of sight from tile a to tile b, allowing a unit to lean out of its tile (peek).
static func has_los(map: TacMap, a: Vector2i, b: Vector2i) -> bool:
	if a == b:
		return true
	var ca := center(a)
	var cb := center(b)
	if _clear(map, ca, cb, b):
		return true
	var dir := (cb - ca).normalized()
	var perp := Vector2(-dir.y, dir.x) * PEEK
	return _clear(map, ca + perp, cb, b) or _clear(map, ca - perp, cb, b)


static func can_see(map: TacMap, a: Vector2i, b: Vector2i, vision: float) -> bool:
	return dist(a, b) <= vision and has_los(map, a, b)


## All tiles visible from a (within vision range).
static func visible_tiles(map: TacMap, a: Vector2i, vision: float) -> Array:
	var out: Array = []
	var r := int(ceil(vision))
	for y in range(a.y - r, a.y + r + 1):
		for x in range(a.x - r, a.x + r + 1):
			var t := Vector2i(x, y)
			if map.in_bounds(t) and can_see(map, a, t, vision):
				out.append(t)
	return out
