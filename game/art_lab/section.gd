extends RefCounted
## The one small map section every art direction renders, so the three are compared like for like.
## Reads: nothing. Writes: nothing (pure data). Does NOT touch the game's sim or view.
##
## A loading bay of a colony facility: a partition wall with a door, a broken south wall,
## half cover (low walls, crates), full cover (a cargo container), one working sodium lamp.
## One soldier behind a low wall; a Whisperer by a crate across the room; a Rattler coming
## out of the dark. Tiles are 1 world unit; tile (x, z) is centred on (x, 0, z).

const W := 14
const H := 10

const UNEXPLORED := 0
const REMEMBERED := 1
const VISIBLE := 2

## Edge walls, as in the game: "n" sits on the tile's north edge, "w" on its west edge.
## h is "full" (blocks sight, full cover) or "half" (half cover).
const WALLS := [
	# north wall of the bay
	[0, 0, "n", "full"], [1, 0, "n", "full"], [2, 0, "n", "full"], [3, 0, "n", "full"],
	[4, 0, "n", "full"], [5, 0, "n", "full"], [6, 0, "n", "full"], [7, 0, "n", "full"],
	[8, 0, "n", "full"], [9, 0, "n", "full"], [10, 0, "n", "full"], [11, 0, "n", "full"],
	[12, 0, "n", "full"], [13, 0, "n", "full"],
	# west wall
	[0, 0, "w", "full"], [0, 1, "w", "full"], [0, 2, "w", "full"], [0, 3, "w", "full"],
	[0, 4, "w", "full"], [0, 5, "w", "full"], [0, 6, "w", "full"],
	# partition between the two rooms, door at z = 2, broken below z = 5
	[7, 0, "w", "full"], [7, 1, "w", "full"], [7, 3, "w", "full"], [7, 4, "w", "full"],
	[7, 5, "w", "half"],
	# low walls: the soldier's cover, and one on the far side
	[3, 7, "n", "half"], [4, 7, "n", "half"], [5, 7, "n", "half"],
	[10, 7, "w", "half"], [10, 8, "w", "half"],
]

## Objects on tiles. "crate" = half cover, "container" = full cover over two tiles (x, z) and (x+1, z).
const OBJECTS := [
	["crate", 2, 3], ["crate", 2, 4], ["crate", 12, 5],
	["container", 9, 2],
	["barrel", 5, 2],
]

const LAMP := Vector3(3.0, 1.25, -0.42)       # sodium lamp on the north wall
const DEAD_LAMP := Vector3(11.0, 1.25, -0.42)  # a broken one in the far room

const SOLDIER := Vector2i(4, 8)
const SOLDIER_FACING := Vector2(1.0, -0.55)    # towards the aliens
const WHISPERER := Vector2i(11, 5)
const RATTLER := Vector2i(9, 8)

## Hazard-striped floor tiles (door threshold, loading edge).
const HAZARD_TILES := [Vector2i(7, 2), Vector2i(6, 2), Vector2i(8, 9), Vector2i(9, 9)]


## Fog of war for the shot: what the soldier sees now, what the squad saw earlier, and the unknown.
static func vis(x: int, z: int) -> int:
	if x >= 13 or z >= 10 or (x >= 12 and z <= 1):
		return UNEXPLORED
	if x >= 8 and z <= 1:
		return REMEMBERED  # behind the container, out of sight now
	var d := Vector2(x - SOLDIER.x, z - SOLDIER.y).length()
	if d <= 8.2:
		return VISIBLE
	return REMEMBERED


static func wall_vis(w: Array) -> int:
	# A wall is shown if either tile it borders is shown.
	var x: int = w[0]
	var z: int = w[1]
	var a := vis(x, z)
	var b := vis(x, z - 1) if w[2] == "n" else vis(x - 1, z)
	if z - 1 < 0 and w[2] == "n":
		b = a
	if x - 1 < 0 and w[2] == "w":
		b = a
	return maxi(a, b)
