extends SceneTree
## W-Soldiers hand-off: one roster flies a chain of battles; the roster is printed after each.
## Run: godot --headless --path game --script res://tests/roster_chain.gd [-- missions=8 seed=7 rest=4]

const Roster = preload("res://sim/roster.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Autoplay = preload("res://tests/autoplay.gd")


func _init() -> void:
	var opts := {"missions": 8, "seed": 7, "rest": 4}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() == 2 and opts.has(kv[0]):
			opts[kv[0]] = int(kv[1])
	var roster = Roster.new(opts["seed"])
	print("Roster at enlistment:")
	roster.print_roster()
	for m in range(opts["missions"]):
		var squad_ids := pick_squad(roster)
		var b = Battle.new(opts["seed"] * 1000 + m, true, roster.squad_for(squad_ids))
		b.ai_driver = AI.new()
		Autoplay.play(b, 40)
		var result: Dictionary = b.mission_result()
		if result.is_empty():
			print("\n(battle seed %d stalled after 40 turns: the scripted player only walks north; not counted)" % b.seed_value)
			continue
		print("\nMission %d (battle seed %d): %s in %d turns, aliens killed %s, recovered %s" % [
			roster.missions_run + 1, b.seed_value, result["outcome"].to_upper(), result["turns"], result["aliens_killed"], result["recovered"]])
		for e in roster.apply_mission_result(result):
			print("  * ", story(roster, e))
		roster.advance_days(opts["rest"])
		roster.print_roster()
	quit(0)


## Best-ranked fit soldiers first; recruits fill any gap.
static func pick_squad(roster) -> Array:
	var fit: Array = roster.available()
	fit.sort_custom(func(a, b): return int(a["xp"]) > int(b["xp"]) or (int(a["xp"]) == int(b["xp"]) and int(a["id"]) < int(b["id"])))
	while fit.size() < Roster.MAX_SQUAD:
		var r: Dictionary = roster.recruit()
		print("  + recruited %s (%s)" % [roster.display_name(r), r["class"]])
		fit.append(r)
	return fit.slice(0, Roster.MAX_SQUAD).map(func(s): return s["id"])


static func story(roster, e: Dictionary) -> String:
	var s: Dictionary = roster.get_soldier(e["id"])
	match e["type"]:
		"death":
			return "%s killed by %s" % [roster.display_name(s), e["killed_by"]]
		"wound":
			return "%s wounded (-%d HP), out %d days" % [roster.display_name(s), e["hp_lost"], e["days"]]
		"promotion":
			return "%s promoted to %s %s" % [s["surname"], e["rank"], e["gains"]]
		"callsign":
			return "%s earns the callsign \"%s\"" % [s["surname"], e["callsign"]]
	return str(e)
