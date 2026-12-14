extends RefCounted
## Tactical map state: a grid of tiles with edge walls and tile objects.
## Reads: nothing. Writes: its own tile/wall/object state. Does NOT touch units or rendering.
##
## Coordinates: Vector2i(x, y), x to the east, y to the south.
## wall_n[t] is the wall on the NORTH edge of tile t (between t and t + (0,-1)).
## wall_w[t] is the wall on the WEST edge of tile t (between t and t + (-1,0)).

enum Cover { NONE = 0, HALF = 1, FULL = 2 }
## What a wall or object is made of (creator, 2026-12-13: a wooden fence and a concrete wall
## shouldn't behave the same). DEFAULT means "what this kind of cover was before materials".
enum Mat { DEFAULT = 0, WOOD = 1, GLASS = 2, BRICK = 3, CONCRETE = 4, METAL = 5 }

## Per material: hit points as half / full cover, and how much of a bullet's or a blast's terrain
## damage gets through. Playtest numbers: first guesses, to be judged in play.
const MATERIALS := {
	Mat.WOOD: {"name": "wood", "hp": [6, 12], "bullet": 1.0, "blast": 1.5},
	Mat.GLASS: {"name": "glass", "hp": [2, 3], "bullet": 1.0, "blast": 1.0},
	Mat.BRICK: {"name": "brick", "hp": [10, 20], "bullet": 0.75, "blast": 1.0},
	Mat.CONCRETE: {"name": "concrete", "hp": [16, 30], "bullet": 0.5, "blast": 1.0},
	Mat.METAL: {"name": "metal", "hp": [10, 25], "bullet": 0.5, "blast": 0.75},
}

var width: int
var height: int
var wall_n: PackedByteArray
var wall_n_hp: PackedInt32Array
var wall_w: PackedByteArray
var wall_w_hp: PackedInt32Array
var obj: PackedByteArray
var obj_hp: PackedInt32Array
var wall_n_mat: PackedByteArray
var wall_w_mat: PackedByteArray
var obj_mat: PackedByteArray
## A window is a GLASS half wall: a pane over a sill. Its sill's material, by edge key (see
## _edge_key); a shot through the pane shatters it and leaves the sill.
var window_sill := {}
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
	wall_n_mat.resize(n)
	wall_w_mat.resize(n)
	obj_mat.resize(n)


func idx(t: Vector2i) -> int:
	return t.y * width + t.x


func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width and t.y < height


## The material a DEFAULT resolves to: walls are brick; crates wood; containers metal.
static func resolve_mat(mat: int, kind: int, is_wall: bool) -> int:
	if mat != Mat.DEFAULT:
		return mat
	if is_wall:
		return Mat.BRICK
	return Mat.METAL if kind == Cover.FULL else Mat.WOOD


static func cover_hp(kind: int, is_wall: bool, mat: int = Mat.DEFAULT) -> int:
	if kind == Cover.NONE:
		return 0
	return MATERIALS[resolve_mat(mat, kind, is_wall)]["hp"][1 if kind == Cover.FULL else 0]


func set_wall_n(t: Vector2i, kind: int, mat: int = Mat.DEFAULT) -> void:
	revision += 1
	var m := resolve_mat(mat, kind, true)
	wall_n[idx(t)] = kind
	wall_n_mat[idx(t)] = m
	wall_n_hp[idx(t)] = cover_hp(kind, true, m)


func set_wall_w(t: Vector2i, kind: int, mat: int = Mat.DEFAULT) -> void:
	revision += 1
	var m := resolve_mat(mat, kind, true)
	wall_w[idx(t)] = kind
	wall_w_mat[idx(t)] = m
	wall_w_hp[idx(t)] = cover_hp(kind, true, m)


## A window on an edge: a glass pane over a sill of `sill_mat`.
func set_window(t: Vector2i, side: String, sill_mat: int) -> void:
	if side == "n":
		set_wall_n(t, Cover.HALF, Mat.GLASS)
	else:
		set_wall_w(t, Cover.HALF, Mat.GLASS)
	window_sill[_edge_key(t, side)] = resolve_mat(sill_mat, Cover.HALF, true)


## Shatters an intact window's pane; the sill stays as half cover of its own material.
## Returns the sill's material, or -1 when the edge holds no intact window.
func shatter_window(t: Vector2i, side: String) -> int:
	var k := _edge_key(t, side)
	var kind: int = wall_n[idx(t)] if side == "n" else wall_w[idx(t)]
	if not window_sill.has(k) or kind != Cover.HALF or edge_mat(t, side) != Mat.GLASS:
		return -1
	var sill: int = window_sill[k]
	window_sill.erase(k)
	if side == "n":
		set_wall_n(t, Cover.HALF, sill)
	else:
		set_wall_w(t, Cover.HALF, sill)
	return sill


func _edge_key(t: Vector2i, side: String) -> int:
	return idx(t) * 2 + (0 if side == "n" else 1)


func set_obj(t: Vector2i, kind: int, mat: int = Mat.DEFAULT) -> void:
	revision += 1
	var m := resolve_mat(mat, kind, false)
	obj[idx(t)] = kind
	obj_mat[idx(t)] = m
	obj_hp[idx(t)] = cover_hp(kind, false, m)


func edge_mat(tile: Vector2i, side: String) -> int:
	return wall_n_mat[idx(tile)] if side == "n" else wall_w_mat[idx(tile)]


## How much of the edge's wall is left, 0..1 (0 when there is none).
func edge_health(tile: Vector2i, side: String) -> float:
	var i := idx(tile)
	var kind: int = wall_n[i] if side == "n" else wall_w[i]
	var hp: int = wall_n_hp[i] if side == "n" else wall_w_hp[i]
	var full := cover_hp(kind, true, edge_mat(tile, side))
	return float(hp) / full if full > 0 else 0.0


## How much of the tile's object is left, 0..1 (0 when there is none).
func obj_health(t: Vector2i) -> float:
	var full := cover_hp(obj[idx(t)], false, obj_mat[idx(t)])
	return float(obj_hp[idx(t)]) / full if full > 0 else 0.0


## Terrain damage after the material: bullets do less to hard materials, blasts more to wood.
static func material_damage(mat: int, amount: int, blast: bool) -> int:
	if amount <= 0:
		return 0
	var f: float = MATERIALS[mat]["blast" if blast else "bullet"]
	return maxi(1, int(round(amount * f)))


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


## Damage the wall on an edge (after its material). Returns true if it was destroyed.
func damage_edge(tile: Vector2i, side: String, amount: int, blast: bool = false) -> bool:
	var i := idx(tile)
	amount = material_damage(edge_mat(tile, side), amount, blast)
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


## Damage the object on a tile (after its material). Returns true if it was destroyed.
func damage_obj(t: Vector2i, amount: int, blast: bool = false) -> bool:
	var i := idx(t)
	if obj[i] == Cover.NONE:
		return false
	obj_hp[i] -= material_damage(obj_mat[i], amount, blast)
	if obj_hp[i] <= 0:
		obj[i] = Cover.NONE
		obj_hp[i] = 0
		revision += 1
		return true
	return false
