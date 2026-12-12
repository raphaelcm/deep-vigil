extends RefCounted
## Cover a tile offers against an attacker, from edge walls and adjacent objects.
## Reads: the map. Writes: nothing (pure queries).

const TacMap = preload("res://sim/tac_map.gd")

const SIDES := {"e": Vector2i(1, 0), "w": Vector2i(-1, 0), "s": Vector2i(0, 1), "n": Vector2i(0, -1)}


## Cover on one side of a tile: the edge wall on that side, or an object in the next tile.
static func side_cover(map: TacMap, t: Vector2i, dir: Vector2i) -> int:
	var n := t + dir
	var e := map.edge_between(t, n) if map.in_bounds(n) else TacMap.Cover.NONE
	return max(e, map.obj_at(n))


## Cover on each of the four sides of a tile: {"n": int, "e": int, "s": int, "w": int}.
static func cover_sides(map: TacMap, t: Vector2i) -> Dictionary:
	var out := {}
	for k in SIDES:
		out[k] = side_cover(map, t, SIDES[k])
	return out


## Cover the target has against the attacker. A side protects if the attacker is
## within about 63 degrees of that side's facing. Flanked = in cover, but none of it faces the attacker.
static func cover_against(map: TacMap, target: Vector2i, attacker: Vector2i) -> Dictionary:
	var d := attacker - target
	var best := TacMap.Cover.NONE
	if d.x != 0 and abs(d.x) * 2 >= abs(d.y):
		best = max(best, side_cover(map, target, Vector2i(signi(d.x), 0)))
	if d.y != 0 and abs(d.y) * 2 >= abs(d.x):
		best = max(best, side_cover(map, target, Vector2i(0, signi(d.y))))
	var any := false
	for k in SIDES:
		if side_cover(map, target, SIDES[k]) != TacMap.Cover.NONE:
			any = true
			break
	return {"cover": best, "flanked": best == TacMap.Cover.NONE and any}
