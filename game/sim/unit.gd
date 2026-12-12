extends RefCounted
## A combatant. Plain data; the Battle owns and mutates it.

enum Side { VIGIL = 0, ALIEN = 1 }
enum Awareness { UNAWARE = 0, HUNTING = 1, ENGAGED = 2 }

const MAX_PIPS := 4

var id: int
var side: int
var kind: String          # "soldier", "whisperer", "rattler"
var name: String
var role: String          # class or species label
var pos: Vector2i
var hp: int
var max_hp: int
var aim: int
var mobility: float       # tiles per pip
var reactions: int
var vision: float
var weapon: Dictionary
var grenades: int = 0
var pips: int = 0
var move_credit: float = 0.0  # tiles already paid for by a movement pip but not yet walked (this turn only)
var overwatch: int = 0
var alive: bool = true

# Alien perception (filled by the Battle, read by the AI).
var awareness: int = Awareness.UNAWARE
var known: Dictionary = {}  # enemy unit id -> last known Vector2i
var home: Vector2i


func is_melee() -> bool:
	return weapon.get("melee", false)


func describe() -> String:
	return "%s (%s)" % [name, role]
