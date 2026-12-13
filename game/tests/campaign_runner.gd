extends SceneTree
## Headless campaign runner: plays whole campaigns with scripted decisions and random
## mission outcomes, to show the arc and tune campaign_data.gd.
##
## Run one campaign and print its story:
##   Godot --headless --path game --script res://tests/campaign_runner.gd -- --seed=3 --policy=balanced
## Sweep many seeds per policy and print the numbers:
##   Godot --headless --path game --script res://tests/campaign_runner.gd -- --sweep=500
##
## Reads: campaign.gd's public verbs and state.
## Writes: stdout only.
## Does NOT touch: battle.gd or roster.gd. Missions are not fought; their outcome is a
## dice roll from tier and tech (outcome_model below), and the "roster" here is a bare list
## of ids so MissionResult fakes have roster_ids. Wounds and fatigue are not modeled.

const Campaign = preload("res://sim/campaign.gd")
const Data = preload("res://sim/campaign_data.gd")

const POLICIES := ["balanced", "prepared", "cautious", "aggressive", "passive"]
const SQUAD := 6
const ROSTER_TARGET := 10
const RESEARCH_ORDER := ["locate_source", "whisperer_autopsy", "signal_interception", "alien_alloys",
	"rattler_autopsy", "bloom_suppressant", "coherent_weapons"]

var rng := RandomNumberGenerator.new()
var roster: Array[int] = []
var next_soldier := 0


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("sweep"):
		sweep(int(args["sweep"]))
	else:
		var c = play(int(args.get("seed", "1")), String(args.get("policy", "balanced")))
		print_story(c, String(args.get("policy", "balanced")))
	quit(0)


## The fake battle: win chance falls with tier and rises with field tech.
func outcome_model(tier: int, tech: int, squad: int) -> float:
	return clampf(0.92 - 0.12 * (tier - 1) + 0.08 * tech - 0.06 * (SQUAD - squad), 0.08, 0.97)


func play(seed: int, policy: String):
	rng.seed = seed * 7919 + 1
	roster.clear()
	next_soldier = 0
	for i in range(ROSTER_TARGET):
		_hire()
	var c = Campaign.new(seed)
	var guard := 0
	while c.state == "running" and guard < 200:
		guard += 1
		_choose_research(c, policy)
		if policy != "passive" and roster.size() >= 4:
			var inc: Dictionary = _choose_incident(c, policy)
			if not inc.is_empty():
				var spec: Dictionary = c.launch(int(inc["id"]))
				c.resolve(_fight(c, spec))
		if c.state != "running":
			break
		c.end_week()
		_spend(c)
	return c


func _hire() -> void:
	roster.append(next_soldier)
	next_soldier += 1


func _tech(c) -> int:
	return int(c.unlocks.has("composite_armor")) + int(c.unlocks.has("coherent_rifle"))


func _fight(c, spec: Dictionary) -> Dictionary:
	var squad: Array[int] = []
	for i in range(mini(SQUAD, roster.size())):
		squad.append(roster[i])
	var tier: int = spec["difficulty"]
	var won := rng.randf() < outcome_model(tier, _tech(c), squad.size())
	var p_death := (0.03 + 0.025 * tier) if won else (0.15 + 0.05 * tier)
	p_death *= 1.0 - 0.25 * int(c.unlocks.has("composite_armor"))
	var soldiers: Array = []
	for id in squad:
		var alive := rng.randf() >= p_death
		soldiers.append({"roster_id": id, "alive": alive, "hp_start": 8, "hp_end": 8 if alive else 0,
			"kills": 0, "shots": 0, "hits": 0})
		if not alive:
			roster.erase(id)
	var killed := {}
	if won:
		killed["whisperer"] = rng.randi_range(0, 4)
		killed["rattler"] = rng.randi_range(0, 3)
	var recovered: Array = []  # like a battle: one corpse per dead alien on a won field
	for kind in killed:
		for i in range(int(killed[kind])):
			recovered.append("%s_corpse" % kind)
	return {"outcome": "victory" if won else "defeat", "turns": 10, "soldiers": soldiers,
		"aliens_killed": killed, "recovered": recovered}


func _choose_research(c, policy: String) -> void:
	var avail: Array = c.available_research()
	# "prepared" finishes the field tech before the endgame unless the Bloom is closing in.
	var rush: bool = policy != "prepared" or c.unlocks.has("coherent_rifle") or c.bloom >= 60.0
	if rush and avail.has("locate_source") and c.research_current != "locate_source":
		c.set_research("locate_source")   # the policy drops everything for the endgame
		return
	if c.research_current != "":
		return
	for id in RESEARCH_ORDER:
		if id == "locate_source" and not rush:
			continue
		if avail.has(id):
			c.set_research(id)
			return


func _choose_incident(c, policy: String) -> Dictionary:
	if c.incidents.is_empty():
		return {}
	var best: Dictionary = {}
	var best_score := -INF
	for inc in c.incidents:
		var tier: int = inc["difficulty"]
		var conf: int = int(c.regions[inc["region"]]["confidence"]) if c.regions.has(inc["region"]) else 50
		var score := 0.0
		match policy:
			"cautious":
				score = -tier * 10.0 - conf * 0.1
			"aggressive":
				score = tier * 10.0 - conf * 0.1
			_:
				# balanced and prepared: endgame when equipped, nests (they feed the Bloom), terror, then the weakest region
				var type_score := {"descent": 0.0, "nest": 300.0, "terror": 200.0, "harvest": 100.0, "scout": 100.0}
				score = float(type_score[inc["type"]]) - conf
				if inc["type"] == "descent" and (_tech(c) >= 2 or c.bloom >= 70.0 or (_tech(c) >= 1 and c.week >= 18)):
					score = 1000.0
		if score > best_score:
			best_score = score
			best = inc
	return best


func _spend(c) -> void:
	while roster.size() < ROSTER_TARGET and c.purchase("recruit"):
		_hire()
	# Scientists only from surplus: keep enough for two replacement recruits.
	var reserve: int = 2 * int(Data.PURCHASES["recruit"]["cost"])
	while roster.size() >= ROSTER_TARGET and c.scientists < 3 \
			and c.credits >= int(Data.PURCHASES["scientist"]["cost"]) + reserve and c.purchase("scientist"):
		pass


func print_story(c, policy: String) -> void:
	print("=== Deep Vigil campaign, seed %d, policy %s ===" % [c.seed_value, policy])
	for line in c.story:
		print(line)
	print("\n--- Month by month (at each Council Review) ---")
	print("month  act  credits  income  bloom  mean_conf  NA  EU  EA  SA  AF  won/lost  fallen  research")
	for h in c.history:
		var cf: Dictionary = h["confidence"]
		var cols: Array[String] = []
		for id in c.region_order:
			cols.append("%3s" % ("DEF" if int(cf[id]) < 0 else str(cf[id])))
		print("%5d  %3d  %7d  %6d  %5d  %9d  %s  %4d/%-4d  %6d  %d done" % [h["month"], h["act"], h["credits"],
			h["income"], h["bloom"], h["mean_conf"], " ".join(cols), h["won"], h["lost"], h["fallen"], h["research"].size()])
	print("\nENDING: %s" % JSON.stringify(c.ending))


func sweep(n: int) -> void:
	print("Sweep: %d campaigns per policy" % n)
	print("policy      win%  weeks  missions  fallen  bloom@end  regions_held  losses by reason / win epithets")
	for policy in POLICIES:
		var wins := 0
		var weeks := 0
		var missions := 0
		var fallen := 0
		var bloom_end := 0
		var held := 0
		var reasons := {}
		for s in range(1, n + 1):
			var c = play(s, policy)
			var e: Dictionary = c.ending
			if e.is_empty():
				e = {"result": "timeout", "reason": "timeout", "epithet": "", "week": c.week, "regions_held": 0, "bloom": int(c.bloom)}
			if e["result"] == "won":
				wins += 1
			var key: String = e["epithet"] if e["result"] == "won" else e["reason"]
			reasons[key] = int(reasons.get(key, 0)) + 1
			weeks += int(e["week"])
			missions += c.missions_won + c.missions_lost
			fallen += c.fallen.size()
			bloom_end += int(e["bloom"])
			held += int(e["regions_held"])
		print("%-10s  %4d  %5.1f  %8.1f  %6.1f  %9.1f  %12.1f  %s" % [policy, 100 * wins / n, float(weeks) / n,
			float(missions) / n, float(fallen) / n, float(bloom_end) / n, float(held) / n, JSON.stringify(reasons)])
