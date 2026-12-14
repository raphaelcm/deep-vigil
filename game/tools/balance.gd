extends SceneTree
## W-Balance harness: AI-vs-AI missions, roster chains and whole campaigns with real battles,
## reporting the numbers that matter for fun.
##
##   G=/Applications/Godot.app/Contents/MacOS/Godot
##   $G --headless --path game --script res://tools/balance.gd -- --mode=missions --n=200
##   $G --headless --path game --script res://tools/balance.gd -- --mode=ranks --n=200
##   $G --headless --path game --script res://tools/balance.gd -- --mode=chain --n=60 --length=8
##   $G --headless --path game --script res://tools/balance.gd -- --mode=campaign --n=40
## Options: --policy=careful|rush|both (Vigil player; default both), --seed0=N (first seed),
##          --procs=N worker processes (default 2; 1 = run here; each is a full Godot, so mind memory when
##          other sessions are running), --out=path (one JSON line per
##          mission, for digging). Results do not depend on --procs: each seed is its own run.
##          --aliens=wwrwrw  aliens per battle, one letter each (w whisperer, r rattler, b bulwark); default the battle's six.
##          --ranks=0,1,3,5  ranks for --mode=ranks.  --tiers=game|spread|plus3  campaign battles take
##          the campaign's own aliens (game) or
##          TIER_TABLES[name][tier] aliens (default: every battle gets --aliens, or the battle's six).
##
## Vigil players: "rush" is tests/autoplay.gd (knows where every alien is, walks at the nearest,
## one aimed shot a turn, never takes cover or overwatch). "careful" is tools/vigil_bot.gd (plays on
## what the squad can see, takes cover, uses every pip, overwatches). A human is expected to sit
## at or above "careful"; the gap between the two is how much the numbers depend on play.
##
## Reads: battle.gd, ai.gd, roster.gd, campaign_flow.gd (and through it campaign.gd) via their public APIs.
## Writes: stdout, and the --out file if given.
## Does NOT touch: any game rule or constant (it only reads them), the view.

const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Unit = preload("res://sim/unit.gd")
const Roster = preload("res://sim/roster.gd")
const CampaignFlow = preload("res://sim/campaign_flow.gd")
const Data = preload("res://sim/campaign_data.gd")
const Autoplay = preload("res://tests/autoplay.gd")
const VigilBot = preload("res://tools/vigil_bot.gd")

const MAX_TURNS := 40
const RESEARCH_ORDER := ["locate_source", "whisperer_autopsy", "signal_interception", "alien_alloys",
	"rattler_autopsy", "bloom_suppressant", "coherent_weapons"]

## Candidate meanings for a campaign tier (alien kinds per tier 1-6), tried with --tiers=<name>.
## None is used by the game: what a tier means is the creator's call (ROADMAP §7). "flat" is today's game.
const W := "whisperer"
const R := "rattler"
const TIER_TABLES := {
	"spread": {1: [W, W, R, W], 2: [W, W, R, W, R], 3: [W, W, R, W, R, W], 4: [W, W, R, W, R, W, W],
		5: [W, W, R, W, R, W, W, R], 6: [W, W, R, W, R, W, W, R]},
	"plus3": {1: [W, W, R, W, R, W], 2: [W, W, R, W, R, W, W], 3: [W, W, R, W, R, W, W, R],
		4: [W, W, R, W, R, W, W, R], 5: [W, W, R, W, R, W, W, R], 6: [W, W, R, W, R, W, W, R]},
}

var opts := {"mode": "missions", "n": "100", "policy": "both", "seed0": "1", "procs": "", "length": "8", "out": "",
	"aliens": "", "ranks": "0,1,3,5", "tiers": "flat",
	"shard": "", "shards": "", "part": ""}
var _out: FileAccess = null
var _child := false        # a worker process: computes its share of every batch and writes it to --part
var _batches: Array = []   # parent: merged results of each run_parallel call, in call order
var _parts: Array = []     # child: {index: record} per run_parallel call
var _call := 0


## Wraps the alien AI to record what each alien turn did to the squad.
class Probe:
	var inner
	var turns: Array = []   # {turn, alive_before, alive_after, full_hp_dead}
	func _init(ai) -> void:
		inner = ai
	func take_turn(b) -> Array:
		var before: Array = b.living(0)
		var full: Array = before.filter(func(u): return u.hp == u.max_hp)
		var ev: Array = inner.take_turn(b)
		var after: Array = b.living(0)
		turns.append({"turn": b.turn, "alive_before": before.size(), "alive_after": after.size(),
			"full_hp_dead": full.filter(func(u): return not u.alive).size()})
		return ev


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_child = opts["shard"] != ""
	if opts["out"] != "" and not _child:
		_out = FileAccess.open(opts["out"], FileAccess.WRITE)
	var t0 := Time.get_ticks_msec()
	var procs := int(opts["procs"]) if opts["procs"] != "" else mini(2, OS.get_processor_count())
	if not _child and procs > 1 and not _spawn_workers(procs):
		quit(1)
		return
	var policies: Array = ["rush", "careful"] if opts["policy"] == "both" else [opts["policy"]]
	for p in policies:
		match opts["mode"]:
			"missions":
				report_missions("Default squad, %s player" % p, run_parallel(int(opts["n"]), func(i): return mission_default(_seed(i), p)))
			"ranks":
				for rank in Array(opts["ranks"].split(",")).map(func(x): return int(x)):
					report_missions("All-%s squad, %s player" % [Roster.RANKS[rank], p],
						run_parallel(int(opts["n"]), func(i): return mission_ranked(_seed(i), rank, p)))
			"chain":
				report_chains(p, run_parallel(int(opts["n"]), func(i): return chain(_seed(i), int(opts["length"]), p)))
			"campaign":
				report_campaigns(p, run_parallel(int(opts["n"]), func(i): return campaign(_seed(i), p)))
	if _child:
		var f := FileAccess.open(opts["part"], FileAccess.WRITE)
		f.store_string(var_to_str(_parts))
		f.close()
		quit(0)
		return
	print("\n(%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	if _out != null:
		for batch in _batches:
			for rec in batch:
				_log(rec)
		_out.close()
	quit(0)


func _seed(i: int) -> int:
	return int(opts["seed0"]) + i


## Runs job(i) for i in [0, n). In a worker, only this worker's share; in the parent, the merged
## results the workers wrote (or everything here, with --procs=1).
func run_parallel(n: int, job: Callable) -> Array:
	var k := _call
	_call += 1
	if _child:
		var mine := {}
		for i in range(n):
			if i % int(opts["shards"]) == int(opts["shard"]):
				mine[i] = job.call(i)
		_parts.append(mine)
		return []
	if k < _batches.size():
		return _batches[k]
	var results: Array = []
	for i in range(n):
		results.append(job.call(i))
	_batches.append(results)
	return results


## Re-runs this command in `procs` worker processes, each taking every procs-th seed, and merges
## what they write. Processes, not threads: battles share preloaded scripts and threads contend.
func _spawn_workers(procs: int) -> bool:
	var base: Array = []
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--procs") and not a.begins_with("--out"):
			base.append(a)
	var pids: Array = []
	var paths: Array = []
	for k in range(procs):
		var path := OS.get_cache_dir().path_join("dv_balance_%d_%d.part" % [OS.get_process_id(), k])
		paths.append(path)
		var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/balance.gd", "--"]
		args.append_array(base)
		args.append_array(["--shard=%d" % k, "--shards=%d" % procs, "--part=" + path])
		pids.append(OS.create_process(OS.get_executable_path(), args))
	while pids.any(func(p): return OS.is_process_running(p)):
		OS.delay_msec(200)
	var parts: Array = []
	for path in paths:
		var txt := FileAccess.get_file_as_string(path)
		if txt == "":
			printerr("balance: a worker wrote nothing (%s); see its errors above" % path)
			return false
		parts.append(str_to_var(txt))
		DirAccess.remove_absolute(path)
	for c in range(parts[0].size()):
		var merged := {}
		for p in parts:
			merged.merge(p[c])
		var batch: Array = []
		for i in range(merged.size()):
			batch.append(merged[i])
		_batches.append(batch)
	return true


# ---------------------------------------------------------------- one mission

## Fights one battle and returns its record. ranks: roster_id -> rank at deployment ({} for the default squad).
func fight(seed: int, squad: Array, ranks: Dictionary, policy: String, aliens: Array = _aliens()) -> Dictionary:
	var b = Battle.new(seed, true, squad, aliens)
	var probe := Probe.new(AI.new())
	b.ai_driver = probe
	if policy == "rush":
		Autoplay.play(b, MAX_TURNS)
	else:
		VigilBot.new().play(b, MAX_TURNS)
	var res: Dictionary = b.mission_result()
	var rec := {"seed": seed, "policy": policy, "outcome": "stall" if res.is_empty() else res["outcome"],
		"turns": b.turn, "deployed": [], "dead": [], "alien_turns": probe.turns, "result": res}
	var alien_turn_deaths := 0
	for t in probe.turns:
		alien_turn_deaths += t["alive_before"] - t["alive_after"]
	for u in b.units:
		if u.side != Unit.Side.VIGIL:
			continue
		var rank: int = ranks.get(u.roster_id, 0)
		rec["deployed"].append(rank)
		if not u.alive:
			rec["dead"].append({"rank": rank, "killed_by": u.killed_by})
	rec["vigil_turn_deaths"] = rec["dead"].size() - alien_turn_deaths
	rec["sudden_wipe"] = probe.turns.any(func(t): return t["alive_before"] >= 2 and t["alive_after"] == 0)
	rec["multi_death_turn"] = probe.turns.any(func(t): return t["alive_before"] - t["alive_after"] >= 2)
	rec["full_hp_deaths"] = probe.turns.reduce(func(acc, t): return acc + t["full_hp_dead"], 0)
	rec["aliens_left"] = b.living(Unit.Side.ALIEN).size()
	return rec


## The --aliens option as kinds ([] = the battle's default).
func _aliens() -> Array:
	var out: Array = []
	for ch in String(opts["aliens"]):
		out.append({"w": "whisperer", "b": "bulwark"}.get(ch, "rattler"))
	return out


func mission_default(seed: int, policy: String) -> Dictionary:
	return fight(seed, [], {}, policy)


## A squad of four fresh soldiers raised to one rank, so ranks compare on the same maps.
func mission_ranked(seed: int, rank: int, policy: String) -> Dictionary:
	var r = Roster.new(seed, 0)
	var ids: Array = []
	var ranks := {}
	for cls in ["Rifleman", "Rifleman", "Gunner", "Marksman"]:
		var s: Dictionary = r.recruit(cls)
		s["xp"] = Roster.RANK_XP[rank]
		r._promote(s)
		ids.append(s["id"])
		ranks[s["id"]] = rank
	return fight(seed * 31 + 7, r.squad_for(ids), ranks, policy)


## Writes mission records to --out, one JSON line each (a chain or campaign writes its missions).
func _log(rec: Dictionary) -> void:
	if rec.has("missions"):
		for m in rec["missions"]:
			_log(m)
		return
	var line := rec.duplicate()
	line.erase("result")
	_out.store_line(JSON.stringify(line))


# ---------------------------------------------------------------- roster chains

## One roster of 8 flies `length` missions, a week apart, best-ranked fit soldiers first.
func chain(seed: int, length: int, policy: String) -> Dictionary:
	var roster = Roster.new(seed)
	var missions: Array = []
	for m in range(length):
		var ids := pick_squad(roster)
		var ranks := {}
		for id in ids:
			ranks[id] = int(roster.get_soldier(id)["rank"])
		var rec := fight(seed * 1000 + m, roster.squad_for(ids), ranks, policy)
		rec["index"] = m
		missions.append(rec)
		if rec["outcome"] != "stall":
			roster.apply_mission_result(rec["result"])
		roster.advance_days(Data.DAYS_PER_WEEK)
	return {"missions": missions, "memorial": roster.memorial().size(), "recruited": roster.soldiers.size() - 8,
		"max_rank": roster.active().reduce(func(acc, s): return maxi(acc, int(s["rank"])), 0)}


static func pick_squad(roster) -> Array:
	var fit: Array = roster.available()
	fit.sort_custom(func(a, b): return int(a["xp"]) > int(b["xp"]) or (int(a["xp"]) == int(b["xp"]) and int(a["id"]) < int(b["id"])))
	while fit.size() < Roster.MAX_SQUAD:
		fit.append(roster.recruit())
	return fit.slice(0, Roster.MAX_SQUAD).map(func(s): return s["id"])


# ---------------------------------------------------------------- campaigns with real battles

## The "balanced" policy of tests/campaign_runner.gd, played through sim/campaign_flow.gd (the flow the
## game uses: real roster, research loadouts) with real battles. Squads are the flow's suggestion.
## Battle research unlocks other than armor do nothing yet (campaign_flow.NOT_IN_BATTLE_YET).
func campaign(seed: int, policy: String) -> Dictionary:
	var flow = CampaignFlow.new(seed)
	var c = flow.campaign
	var roster = flow.roster
	var missions: Array = []
	var guard := 0
	var skipped := 0
	while c.state == "running" and guard < 200:
		guard += 1
		_research(c)
		var inc := _incident(c)
		if not inc.is_empty():
			if flow.deployable().size() < Roster.MAX_SQUAD:
				skipped += 1
			else:
				var setup: Dictionary = flow.launch(int(inc["id"]), flow.suggested_squad())
				var ranks := {}
				for id in setup["squad_ids"]:
					ranks[id] = int(roster.get_soldier(id)["rank"])
				var aliens: Array = _aliens()
				if opts["tiers"] == "game":  # what the campaign itself puts in the battle (campaign_data ALIEN_MIX)
					aliens = setup.get("aliens", [])
				elif TIER_TABLES.has(opts["tiers"]):
					aliens = TIER_TABLES[opts["tiers"]][clampi(int(setup["difficulty"]), 1, 6)]
				var rec := fight(int(setup["seed"]), setup["squad"], ranks, policy, aliens)
				rec["type"] = setup["type"]
				rec["tier"] = setup["difficulty"]
				rec["week"] = c.week
				missions.append(rec)
				var res: Dictionary = rec["result"]
				if res.is_empty():   # a stalled battle: everyone pulled out, nothing gained
					res = {"outcome": "evacuated", "turns": MAX_TURNS, "soldiers": [], "aliens_killed": {}, "recovered": []}
				flow.finish(res)
		if c.state != "running":
			break
		flow.end_week()
		while roster.active().size() < 10 and not flow.recruit().is_empty():
			pass
		var reserve: int = 2 * int(Data.PURCHASES["recruit"]["cost"])
		while roster.active().size() >= 10 and c.scientists < 3 \
				and c.credits >= int(Data.PURCHASES["scientist"]["cost"]) + reserve and flow.hire_scientist():
			pass
	var e: Dictionary = c.ending
	if e.is_empty():
		e = {"result": "timeout", "reason": "timeout", "week": c.week}
	return {"ending": e, "missions": missions, "skipped": skipped, "fallen": c.fallen.size(), "bloom": int(c.bloom)}


func _research(c) -> void:
	var avail: Array = c.available_research()
	if avail.has("locate_source") and c.research_current != "locate_source":
		c.set_research("locate_source")
		return
	if c.research_current != "":
		return
	for id in RESEARCH_ORDER:
		if avail.has(id):
			c.set_research(id)
			return


func _incident(c) -> Dictionary:
	if c.incidents.is_empty() or not c.can_launch():
		return {}
	var best: Dictionary = {}
	var best_score := -INF
	var tech := int(c.unlocks.has("composite_armor")) + int(c.unlocks.has("coherent_rifle"))
	for inc in c.incidents:
		var conf: int = int(c.regions[inc["region"]]["confidence"]) if c.regions.has(inc["region"]) else 50
		var type_score := {"descent": 0.0, "nest": 300.0, "terror": 200.0, "harvest": 100.0, "scout": 100.0}
		var score: float = float(type_score[inc["type"]]) - conf
		if inc["type"] == "descent" and (tech >= 2 or c.bloom >= 70.0 or (tech >= 1 and c.week >= 18)):
			score = 1000.0
		if score > best_score:
			best_score = score
			best = inc
	return best


# ---------------------------------------------------------------- reports

## The creator's target (ROADMAP §7): real risk, rookies riskier than veterans, and neither "every rookie
## dies" nor "no rookie dies" common. Per mission that deployed a rookie: did none, some or all of them die?
func rookie_line(recs: Array) -> String:
	var with_rk := recs.filter(func(r): return r["outcome"] != "stall" and r["deployed"].has(0))
	var none := 0
	var all := 0
	var rk := [0, 0]   # deployed, died
	var vet := [0, 0]
	for r in recs:
		for k in r["deployed"]:
			if k == 0:
				rk[0] += 1
			else:
				vet[0] += 1
		for d in r["dead"]:
			if d["rank"] == 0:
				rk[1] += 1
			else:
				vet[1] += 1
	for r in with_rk:
		var died: int = r["dead"].filter(func(d): return d["rank"] == 0).size()
		none += int(died == 0)
		all += int(died == r["deployed"].count(0))
	var n := with_rk.size()
	return "rookies: of %d missions with rookies, none die %d%%, some die %d%%, ALL die %d%%;  P(death) rookie %d%% vs veteran %s" % [
		n, _pct(none, n), _pct(n - none - all, n), _pct(all, n), _pct(rk[1], rk[0]),
		"-" if vet[0] == 0 else "%d%%" % _pct(vet[1], vet[0])]


func report_missions(title: String, recs: Array) -> void:
	if _child:
		return
	var n := recs.size()
	var won := recs.filter(func(r): return r["outcome"] == "victory")
	var lost := recs.filter(func(r): return r["outcome"] == "defeat")
	var deaths := 0
	var deployed := 0
	var turns := 0
	var zero_death := 0
	var hist := [0, 0, 0, 0, 0]
	for r in recs:
		deaths += r["dead"].size()
		deployed += r["deployed"].size()
		turns += r["turns"]
		hist[mini(4, r["dead"].size())] += 1
		if r["dead"].is_empty() and r["outcome"] == "victory":
			zero_death += 1
	print("\n== %s%s: %d missions ==" % [title, "" if opts["aliens"] == "" else ", aliens " + opts["aliens"], n])
	var evac := recs.filter(func(r): return r["outcome"] == "evacuated")
	print("  win %d%%  evacuated %d%%  wiped %d%%  stall %d%%   turns %.1f (won %.1f)" % [_pct(won.size(), n), _pct(evac.size(), n),
		_pct(lost.size(), n), _pct(n - won.size() - lost.size() - evac.size(), n), float(turns) / n, _avg(won.map(func(r): return r["turns"]))])
	print("  deaths/mission %.2f   P(a deployed soldier dies) %d%%   flawless wins %d%%" % [float(deaths) / n, _pct(deaths, deployed), _pct(zero_death, n)])
	print("  deaths per mission 0/1/2/3/4: %s" % " / ".join(hist.map(func(h): return "%d%%" % _pct(h, n))))
	print("  deaths in won missions %.2f   in an alien turn %d%%, in the Vigil turn (reaction fire, strays) %d%%" % [
		_avg(won.map(func(r): return r["dead"].size())),
		_pct(deaths - recs.reduce(func(a, r): return a + r["vigil_turn_deaths"], 0), deaths),
		_pct(recs.reduce(func(a, r): return a + r["vigil_turn_deaths"], 0), deaths)])
	print("  fine->wipe in one alien turn (>=2 alive -> 0) %d%% of missions; 2+ deaths in one alien turn %d%%; full-HP soldier killed inside one alien turn %.2f/mission" % [
		_pct(recs.filter(func(r): return r["sudden_wipe"]).size(), n), _pct(recs.filter(func(r): return r["multi_death_turn"]).size(), n),
		float(recs.reduce(func(a, r): return a + r["full_hp_deaths"], 0)) / n])
	var by := {}
	for r in recs:
		for d in r["dead"]:
			by[d["killed_by"]] = int(by.get(d["killed_by"], 0)) + 1
	print("  killed by: %s" % JSON.stringify(by))
	print("  " + rookie_line(recs))


func report_chains(policy: String, chains: Array) -> void:
	if _child:
		return
	var length := int(opts["length"])
	print("\n== Roster chains, %s player: %d rosters x %d missions, a week apart ==" % [policy, chains.size(), length])
	print("  mission   win%  deaths  P(death|deployed)  rookies deployed  rookie P(death)")
	for m in range(length):
		var recs: Array = chains.map(func(c): return c["missions"][m])
		var won := recs.filter(func(r): return r["outcome"] == "victory").size()
		var deaths := 0
		var deployed := 0
		var rk_dep := 0
		var rk_dead := 0
		for r in recs:
			deaths += r["dead"].size()
			deployed += r["deployed"].size()
			rk_dep += r["deployed"].count(0)
			rk_dead += r["dead"].filter(func(d): return d["rank"] == 0).size()
		print("  %7d  %4d%%  %6.2f  %16d%%  %16.1f  %14d%%   %s" % [m + 1, _pct(won, recs.size()), float(deaths) / recs.size(),
			_pct(deaths, deployed), float(rk_dep) / recs.size(), _pct(rk_dead, rk_dep), rookie_line(recs)])
	# Death rate by rank at deployment, over every mission of every chain.
	var dep := {}
	var dead := {}
	for c in chains:
		for r in c["missions"]:
			for k in r["deployed"]:
				dep[k] = int(dep.get(k, 0)) + 1
			for d in r["dead"]:
				dead[d["rank"]] = int(dead.get(d["rank"], 0)) + 1
	var parts: Array = []
	for k in range(Roster.RANKS.size()):
		if dep.has(k):
			parts.append("%s %d%% (%d)" % [Roster.RANKS[k], _pct(int(dead.get(k, 0)), int(dep[k])), int(dep[k])])
	print("  P(death | deployed) by rank: %s" % ", ".join(parts))
	# Survival of the original eight: how many are still alive after k missions.
	var memorial := _avg(chains.map(func(c): return c["memorial"]))
	print("  after %d missions: %.1f dead, %.1f recruits hired, highest rank alive %.1f (0=Recruit)" % [length, memorial,
		_avg(chains.map(func(c): return c["recruited"])), _avg(chains.map(func(c): return c["max_rank"]))])


func report_campaigns(policy: String, camps: Array) -> void:
	if _child:
		return
	var n := camps.size()
	var reasons := {}
	var weeks := 0
	for c in camps:
		var e: Dictionary = c["ending"]
		var key: String = e["result"] + ":" + (e["epithet"] if e.get("epithet", "") != "" else e["reason"])
		reasons[key] = int(reasons.get(key, 0)) + 1
		weeks += int(e["week"])
	var wins: int = camps.filter(func(c): return c["ending"]["result"] == "won").size()
	print("\n== Campaigns with real battles, %s player, tiers %s%s: %d campaigns ==" % [policy, opts["tiers"],
		"" if opts["aliens"] == "" else ", aliens " + opts["aliens"], n])
	print("  campaign win %d%%   weeks %.1f   missions %.1f   fallen %.1f   weeks skipped (no squad) %.1f" % [_pct(wins, n),
		float(weeks) / n, _avg(camps.map(func(c): return c["missions"].size())), _avg(camps.map(func(c): return c["fallen"])),
		_avg(camps.map(func(c): return c["skipped"]))])
	print("  endings: %s" % JSON.stringify(reasons))
	var all: Array = []
	for c in camps:
		all.append_array(c["missions"])
	var by_type := {}
	for r in all:
		var t: String = r["type"]
		if not by_type.has(t):
			by_type[t] = [0, 0, 0]
		by_type[t][0] += 1
		by_type[t][1] += int(r["outcome"] == "victory")
		by_type[t][2] += r["dead"].size()
	var parts: Array = []
	for t in by_type:
		parts.append("%s %d%% won, %.2f dead (%d)" % [t, _pct(by_type[t][1], by_type[t][0]), float(by_type[t][2]) / by_type[t][0], by_type[t][0]])
	print("  missions by type: %s" % ", ".join(parts))
	print("  " + rookie_line(all))
	var tiers := {}
	for r in all:
		tiers[r["tier"]] = int(tiers.get(r["tier"], 0)) + 1
	print("  missions by tier: %s" % JSON.stringify(tiers))
	var descents := all.filter(func(r): return r["type"] == "descent")
	print("  reached the Descent %d%% of campaigns; won it %d%% of the time" % [_pct(descents.size(), n),
		_pct(descents.filter(func(r): return r["outcome"] == "victory").size(), descents.size())])


static func _pct(a: int, b: int) -> int:
	return 0 if b == 0 else int(round(100.0 * a / b))


static func _avg(xs: Array) -> float:
	if xs.is_empty():
		return 0.0
	var s := 0.0
	for x in xs:
		s += float(x)
	return s / xs.size()
