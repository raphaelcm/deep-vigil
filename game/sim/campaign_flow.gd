extends RefCounted
## The campaign game: one Campaign and one Roster, composed (ROADMAP §5, "the campaign flow").
##
## campaign.gd owns the clock, regions, research and incidents; roster.gd owns soldiers; a battle
## turns a squad into a MissionResult. None of them calls another. This is the one place that does,
## so the screens stay presentation and the whole loop runs headless.
##
## Reads:  player verbs (launch, finish, end_week, recruit, hire_scientist, set_research) and a
##         finished battle's MissionResult.
## Writes: through the public APIs only: campaign verbs, roster.apply_mission_result / advance_days /
##         recruit. Its own state: `pending` (the launched battle's setup, so a quit mid-battle can
##         re-fly it) and `chronicle` (soldier story lines for the end screen). Save files.
## Does NOT touch: campaign or roster internals, battle rules, the view. It builds the battle setup
##         (seed + combat records) but never runs a battle; the caller does, and hands back the result.

const Campaign = preload("res://sim/campaign.gd")
const Roster = preload("res://sim/roster.gd")

## Composite plate, from the "alien_alloys" research (campaign_data.gd: "+2 HP for every soldier").
## Applied to the combat records at launch, so the roster's base stats stay the soldier's own.
const ARMOR_HP := 2
## Unlock flags that change nothing in battle yet. The research screen says so next to the project.
const NOT_IN_BATTLE_YET := {
	"coherent_rifle": "not in battles yet: there is no coherent rifle in the battle rules",
}

var campaign
var roster
var pending: Dictionary = {}           # setup of the launched, unfinished battle ({} when none)
var chronicle: Array[String] = []      # "W03  Promoted: ..." soldier lines, in order


func _init(seed: int = 1) -> void:
	campaign = Campaign.new(seed)
	roster = Roster.new(seed * 7919 + 13)


# ---------------------------------------------------------------- queries

func deployable() -> Array:
	return roster.available()


## Why the dropship cannot fly now ("" when it can).
func launch_blocker() -> String:
	if campaign.state != "running":
		return "The campaign is over."
	if not pending.is_empty():
		return "A mission is under way."
	if not campaign.can_launch():
		return "The dropship has flown this week."
	if deployable().is_empty():
		return "Nobody is fit to deploy."
	return ""


## The squad to suggest: fit soldiers, highest rank first, then most XP, then roster order.
func suggested_squad() -> Array:
	var fit: Array = deployable().duplicate()
	fit.sort_custom(func(a, b):
		if int(a["rank"]) != int(b["rank"]):
			return int(a["rank"]) > int(b["rank"])
		if int(a["xp"]) != int(b["xp"]):
			return int(a["xp"]) > int(b["xp"])
		return int(a["id"]) < int(b["id"]))
	return fit.slice(0, Roster.MAX_SQUAD).map(func(s): return int(s["id"]))


# ---------------------------------------------------------------- verbs

## Commit the dropship and the squad. Returns the battle setup
## {incident_id, type, name, region, difficulty, seed, squad_ids, squad}, or {} if not allowed.
## Battle.new(setup.seed, true, setup.squad) builds the battle.
func launch(incident_id: int, squad_ids: Array) -> Dictionary:
	if launch_blocker() != "" or squad_ids.is_empty() or squad_ids.size() > Roster.MAX_SQUAD:
		return {}
	for id in squad_ids:
		if int(id) < 0 or int(id) >= roster.soldiers.size() or not roster.can_deploy(roster.get_soldier(int(id))):
			return {}
	var spec: Dictionary = campaign.launch(incident_id)
	if spec.is_empty():
		return {}
	var ids: Array = squad_ids.map(func(x): return int(x))
	pending = spec.duplicate()
	pending["seed"] = int(spec["seed"])
	pending["squad_ids"] = ids
	pending["squad"] = loadout(roster.squad_for(ids))
	return pending


## The unlocks the campaign has researched, applied to combat records.
func loadout(records: Array) -> Array:
	var out: Array = records.duplicate(true)
	for r in out:
		if campaign.unlocks.has("composite_armor"):
			r["max_hp"] = int(r["max_hp"]) + ARMOR_HP
	return out


## Apply a finished battle's MissionResult to the roster and the campaign.
## Returns events {type, text}: the soldiers' first ("death", "wound", "promotion", "callsign"),
## then the campaign's ("mission", "act", "end", ...).
func finish(result: Dictionary) -> Array:
	if pending.is_empty() or result.is_empty():
		return []
	pending = {}
	var events: Array = []
	for e in roster.apply_mission_result(result):
		e["text"] = soldier_text(e)
		events.append(e)
		chronicle.append("W%02d  %s" % [campaign.week, e["text"]])
	events.append_array(campaign.resolve(result))
	return events


## Close the week. Time passing heals and rests the roster. Returns the campaign's events
## (without the bookkeeping "time" event).
func end_week() -> Array:
	if not pending.is_empty():
		return []
	var events: Array = campaign.end_week()
	for e in events:
		if e["type"] == "time":
			roster.advance_days(int(e["days"]))
	return events.filter(func(e): return e["type"] != "time")


func recruit() -> Dictionary:
	if not campaign.purchase("recruit"):
		return {}
	var s: Dictionary = roster.recruit()
	chronicle.append("W%02d  Enlisted: %s, %s." % [campaign.week, ranked(s), s["class"]])
	return s


func hire_scientist() -> bool:
	return campaign.purchase("scientist")


func set_research(id: String) -> bool:
	return campaign.set_research(id)


# ---------------------------------------------------------------- text

## What a soldier is called (creator's rule): the callsign, or the surname until one is earned.
## Same rule as the battle view's _short(). The full "Surname "Callsign"" is for a detail header only.
static func call_name(s: Dictionary) -> String:
	return s["surname"] if String(s["callsign"]) == "" else s["callsign"]


## Rank and name: "Pvt. Lantern".
static func ranked(s: Dictionary) -> String:
	return "%s %s" % [Roster.RANK_ABBR[int(s["rank"])], call_name(s)]


func soldier_text(e: Dictionary) -> String:
	var s: Dictionary = roster.get_soldier(int(e["id"]))
	var who: String = ranked(s)
	match e["type"]:
		"death":
			var by: String = e["killed_by"]
			if by == "left_behind":
				return "Captured: %s was left behind when the dropship lifted off." % who
			return "Killed in action: %s, %s." % [who, cause_of_death(by)]
		"wound":
			return "Wounded: %s lost %d HP, out for %d days." % [who, int(e["hp_lost"]), int(e["days"])]
		"promotion":
			var gains: Array = []
			for stat in e["gains"]:
				gains.append("+%s %s" % [str(e["gains"][stat]), "HP" if stat == "max_hp" else stat])
			return "Promoted: %s to %s (%s)." % [call_name(s), e["rank"], ", ".join(gains)]
		"callsign":
			return "%s has earned a callsign: from now on, \"%s\"." % [s["surname"], e["callsign"]]
	return ""


## How a soldier on the memorial was lost, from MissionResult killed_by: "killed by a rattler",
## "killed by friendly fire", or "captured (left behind)" (creator, 2026-12-13: a soldier left behind
## at take-off is captured, effectively dead; a rescue mission may come later).
static func fate(killed_by: String) -> String:
	match killed_by:
		"soldier":
			return "killed by friendly fire"
		"left_behind":
			return "captured (left behind)"
	return "killed by a " + killed_by


## The "by ..." half of a death line: "by a rattler", "by friendly fire".
static func cause_of_death(killed_by: String) -> String:
	return "by friendly fire" if killed_by == "soldier" else "by a " + killed_by


# ---------------------------------------------------------------- persistence

func to_data() -> Dictionary:
	return {"version": 1, "campaign": campaign.to_data(), "roster": roster.to_data(),
		"pending": pending.duplicate(true), "chronicle": chronicle.duplicate()}


static func from_data(d: Dictionary) -> RefCounted:
	var f = load("res://sim/campaign_flow.gd").new(1)
	f.campaign = Campaign.from_data(d["campaign"])
	f.roster = Roster.from_data(d["roster"])
	f.chronicle.assign(d["chronicle"])
	var p: Dictionary = (d["pending"] as Dictionary).duplicate(true)
	if not p.is_empty():
		p["seed"] = int(p["seed"])
		p["incident_id"] = int(p["incident_id"])
		p["difficulty"] = int(p["difficulty"])
		p["squad_ids"] = (p["squad_ids"] as Array).map(func(x): return int(x))
		for r in p["squad"]:
			r["roster_id"] = int(r["roster_id"])
			r["max_hp"] = int(r["max_hp"])
			r["aim"] = int(r["aim"])
			r["reactions"] = int(r["reactions"])
			r["mobility"] = float(r["mobility"])
	f.pending = p
	return f


func save(path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_data()))
	return true


static func load_file(path: String) -> RefCounted:
	if not FileAccess.file_exists(path):
		return null
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 1:
		return null
	return from_data(parsed)
