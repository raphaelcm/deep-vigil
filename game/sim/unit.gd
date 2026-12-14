extends RefCounted
## A combatant. Plain data; the Battle owns and mutates it.

enum Side { VIGIL = 0, ALIEN = 1 }
enum Awareness { UNAWARE = 0, HUNTING = 1, ENGAGED = 2 }

const MAX_PIPS := 4

var id: int
var side: int
var kind: String          # "soldier", "whisperer", "rattler", "bulwark"
var name: String
var role: String          # class or species label
var pos: Vector2i
var hp: int
var max_hp: int
var aim: int
var mobility: float       # tiles per pip
var reactions: int
var armor: int = 0        # taken off every hit's damage (a hit always does at least 1)
var vision: float
var weapon: Dictionary
var grenades: int = 0
var pips: int = 0
var move_credit: float = 0.0  # tiles already paid for by a movement pip but not yet walked (this turn only)
var overwatch: int = 0
var crouched: bool = false  # Battle.crouch; moving stands the unit up
var alive: bool = true
var extracted: bool = false  # aboard the craft when it took off: alive and out (Battle.take_off)
var left_behind: bool = false  # outside the craft when it took off: lost (alive is false)

# Mission bookkeeping (read by Battle.mission_result; no effect on combat).
var roster_id: int = -1   # soldier record this unit was built from; -1 for the default squad and aliens
var hp_start: int = 0
var kills: int = 0        # enemy units this unit killed (shots, strays and grenades)
var shots: int = 0        # shots resolved, reaction shots included
var hits: int = 0         # hits and grazes on the intended target
var killed_by: String = ""  # kind of the unit that killed this one

# Alien perception (filled by the Battle, read by the AI).
var awareness: int = Awareness.UNAWARE
var known: Dictionary = {}  # enemy unit id -> last known Vector2i
var home: Vector2i


## In play: alive and still on the map. Extracted soldiers are alive but out of the battle.
func on_map() -> bool:
	return alive and not extracted


func is_melee() -> bool:
	return weapon.get("melee", false)


func describe() -> String:
	return "%s (%s)" % [name, role]
