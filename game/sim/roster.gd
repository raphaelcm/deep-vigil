extends RefCounted
## The soldiers on the books, across missions (SPEC §6).
## Reads: MissionResult dictionaries (ROADMAP §5) and the passage of days (advance_days).
## Writes: soldier records (plain Dictionaries, JSON-safe): identity, class, stats, XP, rank,
##         wounds, fatigue, service record, death. Returns story events for what changed.
## Does NOT touch: battles (it hands out combat records via squad_for and never sees a Battle),
##                 the campaign clock, funding or research (the campaign decides when days pass
##                 and which mission is flown), or the view.
##
## Soldier record fields:
##   id, surname, callsign ("" until first promotion), class, weapon, rank, xp,
##   max_hp, aim, mobility, reactions,
##   status ("active" | "kia"), wound_days, fatigue,
##   missions, kills, shots, hits, wounds_taken, traumas (Array, data only until M4),
##   joined_day, death ({} or {day, mission, killed_by, squadmates})

const CLASSES := {
	"Rifleman": {"weapon": "rifle", "aim": 0},
	"Gunner": {"weapon": "lmg", "aim": -4},
	"Marksman": {"weapon": "marksman", "aim": 6},
}
const STARTING_CLASSES := ["Rifleman", "Rifleman", "Rifleman", "Rifleman", "Gunner", "Gunner", "Marksman", "Marksman"]
const RECRUIT_CLASSES := ["Rifleman", "Rifleman", "Gunner", "Marksman"]

const RANKS := ["Recruit", "Private", "Corporal", "Sergeant", "Lieutenant", "Captain"]
const RANK_ABBR := ["Rct.", "Pvt.", "Cpl.", "Sgt.", "Lt.", "Capt."]
const RANK_XP := [0, 3, 8, 14, 21, 30]
## Gains on reaching each rank (index = new rank). A veteran's pips are worth more; the pip count never grows.
const RANK_GAINS := [
	{},
	{"aim": 4, "reactions": 4},
	{"aim": 4, "reactions": 4, "max_hp": 1},
	{"aim": 4, "reactions": 4, "mobility": 0.5},
	{"aim": 4, "reactions": 4, "max_hp": 1},
	{"aim": 4, "reactions": 4, "mobility": 0.5},
]

const XP_SURVIVE := 2
const XP_PER_KILL := 1
const XP_VICTORY := 1

const WOUND_DAYS_PER_HP := 3
const FATIGUE_PER_MISSION := 35
const FATIGUE_RECOVERY_PER_DAY := 10
const FATIGUE_EXHAUSTED := 70   # at or above this a soldier cannot deploy
const MAX_SQUAD := 4            # map generation places 4 Vigil spawns (SPEC §6.5: grows to 6 and 8 later)

const SURNAMES := ["Okafor", "Lindqvist", "Reyes", "Tanaka", "Moreau", "Kowalski", "Haddad", "Novak",
	"Mbeki", "Sato", "Ferreira", "Ivanova", "Brennan", "Castillo", "Adeyemi", "Larsen",
	"Quispe", "Nakamura", "Oyelaran", "Petrov", "Dubois", "Mendes", "Halvorsen", "Achterberg",
	"Rahman", "Szabo", "Kaur", "Delacroix", "Muller", "Abara", "Vance", "Ortega"]
## A callsign is never reused, not even a dead soldier's (creator, 2026-12-13): it belongs to that soldier.
const CALLSIGNS := ["Moth", "Deacon", "Sparrow", "Tinker", "Ghost", "Brick", "Halo", "Saint", "Rook", "Wick",
	"Lantern", "Hollow", "Magpie", "Anvil", "Cinder", "Patch", "Static", "Ferry", "Bishop", "Thistle",
	"Kettle", "Flint", "Gravel", "Juniper", "Latch", "Marrow", "Needle", "Oakum", "Pilgrim", "Quarry",
	"Rivet", "Shale", "Tallow", "Umber", "Vesper", "Warden", "Yarrow", "Bramble", "Cobble", "Dusk",
	"Ember", "Fable", "Grackle", "Harrow", "Ingot", "Jackdaw", "Kestrel", "Loam", "Mortar", "Nettle",
	"Orrin", "Plover", "Quill", "Rasp", "Sorrel", "Tern", "Vane", "Whit", "Barrow", "Clinker"]

var soldiers: Array = []   # every soldier ever enlisted, dead ones included (the memorial reads them)
var day: int = 0
var missions_run: int = 0
var rng := RandomNumberGenerator.new()


func _init(seed: int = 1, starting_size: int = 8) -> void:
	rng.seed = seed
	for i in range(starting_size):
		recruit(STARTING_CLASSES[i % STARTING_CLASSES.size()])


# ---------------------------------------------------------------- enlistment

## Adds a new recruit. Class is random from RECRUIT_CLASSES when not given.
func recruit(cls: String = "") -> Dictionary:
	if cls == "":
		cls = RECRUIT_CLASSES[rng.randi_range(0, RECRUIT_CLASSES.size() - 1)]
	var c: Dictionary = CLASSES[cls]
	var s := {
		"id": soldiers.size(),
		"surname": _fresh_surname(),
		"callsign": "",
		"class": cls,
		"weapon": c["weapon"],
		"rank": 0,
		"xp": 0,
		"max_hp": rng.randi_range(7, 9),
		"aim": rng.randi_range(60, 72) + int(c["aim"]),
		"mobility": 4.0 + rng.randi_range(0, 2) * 0.5,
		"reactions": rng.randi_range(35, 60),
		"status": "active",
		"wound_days": 0,
		"fatigue": 0,
		"missions": 0,
		"kills": 0,
		"shots": 0,
		"hits": 0,
		"wounds_taken": 0,
		"traumas": [],
		"joined_day": day,
		"death": {},
	}
	soldiers.append(s)
	return s


func _fresh_surname() -> String:
	var used := {}
	for s in soldiers:
		used[s["surname"]] = true
	var free: Array = SURNAMES.filter(func(n): return not used.has(n))
	if free.is_empty():
		free = SURNAMES
	return free[rng.randi_range(0, free.size() - 1)]


func _fresh_callsign() -> String:
	var used := {}
	for s in soldiers:  # the dead keep theirs
		used[s["callsign"]] = true
	var free: Array = CALLSIGNS.filter(func(n): return not used.has(n))
	if free.is_empty():
		return ""  # all taken: the soldier keeps the surname
	return free[rng.randi_range(0, free.size() - 1)]


# ---------------------------------------------------------------- queries

func get_soldier(id: int) -> Dictionary:
	return soldiers[id]


func active() -> Array:
	return soldiers.filter(func(s): return s["status"] == "active")


func memorial() -> Array:
	return soldiers.filter(func(s): return s["status"] == "kia")


func can_deploy(s: Dictionary) -> bool:
	return s["status"] == "active" and int(s["wound_days"]) == 0 and int(s["fatigue"]) < FATIGUE_EXHAUSTED


func available() -> Array:
	return soldiers.filter(func(s): return can_deploy(s))


## Name as the battle shows it: surname first (the view uses the first word as a short name).
func battle_name(s: Dictionary) -> String:
	if s["callsign"] == "":
		return s["surname"]
	return "%s \"%s\"" % [s["surname"], s["callsign"]]


func display_name(s: Dictionary) -> String:
	return "%s %s" % [RANK_ABBR[s["rank"]], battle_name(s)]


## Combat records for Battle.new(seed, true, squad). Only the fields a battle reads (ROADMAP §5).
func squad_for(ids: Array) -> Array:
	assert(ids.size() <= MAX_SQUAD, "squad larger than the map's spawn points")
	var out: Array = []
	for id in ids:
		var s: Dictionary = soldiers[id]
		assert(can_deploy(s), "soldier %d cannot deploy" % id)
		out.append({
			"roster_id": s["id"],
			"name": battle_name(s),
			"role": s["class"],
			"weapon": s["weapon"],
			"max_hp": s["max_hp"],
			"aim": s["aim"],
			"mobility": s["mobility"],
			"reactions": s["reactions"],
		})
	return out


# ---------------------------------------------------------------- consequences

## Applies a finished battle's MissionResult. Returns story events in order:
## {type: "death"|"wound"|"promotion"|"callsign", id, ...}.
func apply_mission_result(result: Dictionary) -> Array:
	missions_run += 1
	var ev: Array = []
	var present: Array = []
	for e in result["soldiers"]:
		if int(e["roster_id"]) >= 0:
			present.append(int(e["roster_id"]))
	var victory: bool = result["outcome"] == "victory"
	for e in result["soldiers"]:
		var id: int = e["roster_id"]
		if id < 0:
			continue
		var s: Dictionary = soldiers[id]
		s["missions"] = int(s["missions"]) + 1
		s["kills"] = int(s["kills"]) + int(e["kills"])
		s["shots"] = int(s["shots"]) + int(e["shots"])
		s["hits"] = int(s["hits"]) + int(e["hits"])
		if not e["alive"]:
			s["status"] = "kia"
			s["wound_days"] = 0
			s["death"] = {"day": day, "mission": missions_run, "killed_by": e["killed_by"],
				"squadmates": present.filter(func(o): return o != id)}
			ev.append({"type": "death", "id": id, "killed_by": e["killed_by"]})
			continue
		s["fatigue"] = int(s["fatigue"]) + FATIGUE_PER_MISSION
		var lost: int = int(e["hp_start"]) - int(e["hp_end"])
		if lost > 0:
			s["wounds_taken"] = int(s["wounds_taken"]) + 1
			s["wound_days"] = lost * WOUND_DAYS_PER_HP
			ev.append({"type": "wound", "id": id, "hp_lost": lost, "days": s["wound_days"]})
		var xp: int = XP_SURVIVE + XP_PER_KILL * int(e["kills"]) + (XP_VICTORY if victory else 0)
		s["xp"] = int(s["xp"]) + xp
		ev.append_array(_promote(s))
	return ev


func _promote(s: Dictionary) -> Array:
	var ev: Array = []
	while int(s["rank"]) + 1 < RANKS.size() and int(s["xp"]) >= RANK_XP[int(s["rank"]) + 1]:
		s["rank"] = int(s["rank"]) + 1
		var gains: Dictionary = RANK_GAINS[s["rank"]]
		for stat in gains:
			s[stat] = s[stat] + gains[stat]
		ev.append({"type": "promotion", "id": s["id"], "rank": RANKS[s["rank"]], "gains": gains})
		if s["callsign"] == "":
			s["callsign"] = _fresh_callsign()
			if s["callsign"] != "":
				ev.append({"type": "callsign", "id": s["id"], "callsign": s["callsign"]})
	return ev


## Time passes at base: wounds heal and fatigue fades. The campaign clock calls this.
func advance_days(n: int) -> void:
	day += n
	for s in active():
		s["wound_days"] = max(0, int(s["wound_days"]) - n)
		s["fatigue"] = max(0, int(s["fatigue"]) - FATIGUE_RECOVERY_PER_DAY * n)


# ---------------------------------------------------------------- persistence

func to_data() -> Dictionary:
	return {"soldiers": soldiers.duplicate(true), "day": day, "missions_run": missions_run,
		"rng_seed": str(rng.seed), "rng_state": str(rng.state)}  # strings: JSON numbers are doubles and would lose bits


static func from_data(d: Dictionary) -> RefCounted:
	var r = load("res://sim/roster.gd").new(1, 0)
	r.soldiers = (d["soldiers"] as Array).map(func(s): return _record_from_data(s))
	r.day = int(d["day"])
	r.missions_run = int(d["missions_run"])
	r.rng.seed = str(d["rng_seed"]).to_int()
	r.rng.state = str(d["rng_state"]).to_int()
	return r


## JSON turns every number into a float; put the int fields back to ints (mobility stays a float),
## so a reloaded record is the same record (same JSON, same "%d"/str() text).
static func _record_from_data(src: Dictionary) -> Dictionary:
	var s: Dictionary = src.duplicate(true)
	for k in ["id", "rank", "xp", "max_hp", "aim", "reactions", "wound_days", "fatigue", "missions",
			"kills", "shots", "hits", "wounds_taken", "joined_day"]:
		s[k] = int(s[k])
	s["mobility"] = float(s["mobility"])
	var d: Dictionary = s["death"]
	if not d.is_empty():
		d["day"] = int(d["day"])
		d["mission"] = int(d["mission"])
		d["squadmates"] = (d["squadmates"] as Array).map(func(x): return int(x))
	return s


# ---------------------------------------------------------------- printing

func describe(s: Dictionary) -> String:
	var acc: int = 0 if int(s["shots"]) == 0 else int(round(100.0 * int(s["hits"]) / int(s["shots"])))
	var line := "%-30s %-8s xp %2d  aim %d hp %d mob %.1f rea %d | %d missions, %d kills, %d%% hits" % [
		display_name(s), s["class"], s["xp"], s["aim"], s["max_hp"], s["mobility"], s["reactions"],
		s["missions"], s["kills"], acc]
	if s["status"] == "kia":
		var d: Dictionary = s["death"]
		var mates: Array = (d["squadmates"] as Array).map(func(id): return soldiers[id]["surname"])
		line += " | KIA day %d, mission %d, by %s; with %s" % [d["day"], d["mission"],
			"friendly fire" if d["killed_by"] == "soldier" else d["killed_by"], ", ".join(mates) if not mates.is_empty() else "nobody"]
	else:
		var st: Array = []
		if int(s["wound_days"]) > 0:
			st.append("wounded %dd" % s["wound_days"])
		if int(s["fatigue"]) >= FATIGUE_EXHAUSTED:
			st.append("exhausted")
		elif int(s["fatigue"]) > 0:
			st.append("fatigue %d" % s["fatigue"])
		line += " | " + (", ".join(st) if not st.is_empty() else "fit")
	return line


func print_roster() -> void:
	print("  day %d, %d missions flown" % [day, missions_run])
	for s in active():
		print("  ", describe(s))
	for s in memorial():
		print("  ✝ ", describe(s))
