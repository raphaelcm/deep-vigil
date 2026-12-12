extends RefCounted
## Tactical map state: a grid of tiles with edge walls and tile objects.
## Reads: nothing. Writes: its own tile/wall/object state. Does NOT touch units or rendering.
##
## Coordinates: Vector2i(x, y), x to the east, y to the south.
## wall_n[t] is the wall on the NORTH edge of tile t (between t and t + (0,-1)).
## wall_w[t] is the wall on the WEST edge of tile t (between t and t + (-1,0)).

enum Cover { NONE = 0, HALF = 1, FULL = 2 }

const HP_LOW_WALL := 10
const HP_FULL_WALL := 20
const HP_CRATE := 8
const HP_CONTAINER := 25

var width: int
var height: int
var wall_n: PackedByteArray
var wall_n_hp: PackedInt32Array
var wall_w: PackedByteArray
var wall_w_hp: PackedInt32Array
var obj: PackedByteArray
var obj_hp: PackedInt32Array
## Bumped whenever geometry changes, so callers can invalidate derived caches (LOS).
var revision: int = 0


func _init(w: int, h: int) -> void:
	width = w
	height = h
	var n := w * h
	wall_n.resize(n)
	wall_n_hp.resize(n)
	wall_w.resize(n)
	wall_w_hp.resize(n)
	obj.resize(n)
	obj_hp.resize(n)


func idx(t: Vector2i) -> int:
	return t.y * width + t.x


func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width and t.y < height


static func cover_hp(kind: int, is_wall: bool) -> int:
	if is_wall:
		return HP_FULL_WALL if kind == Cover.FULL else HP_LOW_WALL
	return HP_CONTAINER if kind == Cover.FULL else HP_CRATE


func set_wall_n(t: Vector2i, kind: int) -> void:
	revision += 1
	wall_n[idx(t)] = kind
	wall_n_hp[idx(t)] = cover_hp(kind, true) if kind != Cover.NONE else 0


func set_wall_w(t: Vector2i, kind: int) -> void:
	revision += 1
	wall_w[idx(t)] = kind
	wall_w_hp[idx(t)] = cover_hp(kind, true) if kind != Cover.NONE else 0


func set_obj(t: Vector2i, kind: int) -> void:
	revision += 1
	obj[idx(t)] = kind
	obj_hp[idx(t)] = cover_hp(kind, false) if kind != Cover.NONE else 0


func obj_at(t: Vector2i) -> int:
	return obj[idx(t)] if in_bounds(t) else Cover.NONE


## Kind of wall on the edge between orthogonally adjacent tiles a and b.
## Returns FULL for the map boundary.
func edge_between(a: Vector2i, b: Vector2i) -> int:
	if not in_bounds(a) or not in_bounds(b):
		return Cover.FULL
	var d := b - a
	if d == Vector2i(0, -1):
		return wall_n[idx(a)]
	if d == Vector2i(0, 1):
		return wall_n[idx(b)]
	if d == Vector2i(-1, 0):
		return wall_w[idx(a)]
	if d == Vector2i(1, 0):
		return wall_w[idx(b)]
	push_error("edge_between: tiles not orthogonally adjacent %s %s" % [a, b])
	return Cover.NONE


## Edge key used by events and the view: [tile, "n"|"w"] that owns the edge between a and b.
func edge_key(a: Vector2i, b: Vector2i) -> Array:
	var d := b - a
	if d == Vector2i(0, -1):
		return [a, "n"]
	if d == Vector2i(0, 1):
		return [b, "n"]
	if d == Vector2i(-1, 0):
		return [a, "w"]
	return [b, "w"]


## A tile a unit can stand on.
func walkable(t: Vector2i) -> bool:
	return in_bounds(t) and obj[idx(t)] == Cover.NONE


## Damage the wall on an edge. Returns true if it was destroyed.
func damage_edge(tile: Vector2i, side: String, amount: int) -> bool:
	var i := idx(tile)
	if side == "n":
		if wall_n[i] == Cover.NONE:
			return false
		wall_n_hp[i] -= amount
		if wall_n_hp[i] <= 0:
			wall_n[i] = Cover.NONE
			wall_n_hp[i] = 0
			revision += 1
			return true
	else:
		if wall_w[i] == Cover.NONE:
			return false
		wall_w_hp[i] -= amount
		if wall_w_hp[i] <= 0:
			wall_w[i] = Cover.NONE
			wall_w_hp[i] = 0
			revision += 1
			return true
	return false


## Damage the object on a tile. Returns true if it was destroyed.
func damage_obj(t: Vector2i, amount: int) -> bool:
	var i := idx(t)
	if obj[i] == Cover.NONE:
		return false
	obj_hp[i] -= amount
	if obj_hp[i] <= 0:
		obj[i] = Cover.NONE
		obj_hp[i] = 0
		revision += 1
		return true
	return false
