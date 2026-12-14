extends RefCounted
## Movement costs and pathfinding over a TacMap.
## Reads: the map and a set of blocked (occupied) tiles. Writes: nothing (pure queries).
##
## Costs are in tiles: orthogonal step 1, diagonal 1.5, crossing a low wall +1.
## Diagonals may not cut wall or object corners. Full walls are impassable, except to a breaker
## (the Bulwark), which smashes through low walls and through full walls of wood, glass or brick
## (BREAK_COST extra); concrete and metal stop it.

const TacMap = preload("res://sim/tac_map.gd")

const BREAK_COST := 2.0

const DIRS := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]


## Cost of a single step from a to neighbor b, or -1 if impassable.
static func step_cost(map: TacMap, a: Vector2i, b: Vector2i, blocked: Dictionary, breaker: bool = false) -> float:
	if not map.walkable(b) or blocked.has(b):
		return -1.0
	var d := b - a
	if abs(d.x) + abs(d.y) == 1:
		var e := map.edge_between(a, b)
		if breaker and e != TacMap.Cover.NONE and breakable(map, a, b):
			return 1.0 + BREAK_COST
		if e == TacMap.Cover.FULL:
			return -1.0
		return 2.0 if e == TacMap.Cover.HALF else 1.0
	# Diagonal: both intermediate tiles must be open, and no walls on the four edges involved.
	var r1 := Vector2i(b.x, a.y)
	var r2 := Vector2i(a.x, b.y)
	if not map.walkable(r1) or not map.walkable(r2):
		return -1.0
	if map.edge_between(a, r1) != 0 or map.edge_between(r1, b) != 0:
		return -1.0
	if map.edge_between(a, r2) != 0 or map.edge_between(r2, b) != 0:
		return -1.0
	return 1.5


## A wall a breaker can smash: any low wall, or a full wall of wood, glass or brick (not the map edge).
static func breakable(map: TacMap, a: Vector2i, b: Vector2i) -> bool:
	if not map.in_bounds(a) or not map.in_bounds(b):
		return false
	var e := map.edge_between(a, b)
	if e == TacMap.Cover.HALF:
		return true
	var k := map.edge_key(a, b)
	var mat := map.edge_mat(k[0], k[1])
	return e == TacMap.Cover.FULL and mat in [TacMap.Mat.WOOD, TacMap.Mat.GLASS, TacMap.Mat.BRICK]


## Dijkstra from start up to max_cost. Returns {"cost": {tile: float}, "prev": {tile: tile}}.
static func reachable(map: TacMap, start: Vector2i, max_cost: float, blocked: Dictionary, breaker: bool = false) -> Dictionary:
	var cost := {start: 0.0}
	var prev := {}
	var heap: Array = [[0.0, start]]
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var c: float = top[0]
		var t: Vector2i = top[1]
		if c > cost.get(t, INF):
			continue
		for d in DIRS:
			var n: Vector2i = t + d
			var sc := step_cost(map, t, n, blocked, breaker)
			if sc < 0.0:
				continue
			var nc := c + sc
			if nc > max_cost + 0.0001:
				continue
			if nc < cost.get(n, INF):
				cost[n] = nc
				prev[n] = t
				_push(heap, [nc, n])
	return {"cost": cost, "prev": prev}


## Path from the search's start to dest (excluding the start, including dest). Empty if unreachable.
static func path_to(search: Dictionary, dest: Vector2i) -> Array:
	if not search["cost"].has(dest):
		return []
	var out: Array = []
	var t := dest
	var prev: Dictionary = search["prev"]
	while prev.has(t):
		out.push_front(t)
		t = prev[t]
	return out


## Pips needed to move a path of this cost, given tiles per pip.
static func pips_for_cost(cost: float, band: float) -> int:
	if cost <= 0.0001:
		return 0
	return int(ceil((cost - 0.0001) / band))


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if heap[p][0] <= heap[i][0]:
			break
		var tmp = heap[p]
		heap[p] = heap[i]
		heap[i] = tmp
		i = p


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		var n := heap.size()
		while true:
			var l := 2 * i + 1
			var r := l + 1
			var m := i
			if l < n and heap[l][0] < heap[m][0]:
				m = l
			if r < n and heap[r][0] < heap[m][0]:
				m = r
			if m == i:
				break
			var tmp = heap[m]
			heap[m] = heap[i]
			heap[i] = tmp
			i = m
	return top
