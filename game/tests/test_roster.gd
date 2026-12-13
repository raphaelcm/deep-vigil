extends RefCounted
## Roster, squad input and MissionResult tests (W-Soldiers). A suite listed in run_tests.gd.

const Unit = preload("res://sim/unit.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Roster = preload("res://sim/roster.gd")
const Autoplay = preload("res://tests/autoplay.gd")

var t  # the test runner: check(cond, label)


func run(runner) -> void:
	t = runner
	test_default_squad_unchanged()
	test_squad_input()
	test_mission_result()
	test_death_and_memorial()
	test_wounds_and_fatigue()
	test_promotion()
	test_persistence()
	test_battle_chain()


func fake_result(outcome: String, entries: Array) -> Dictionary:
	return {"outcome": outcome, "turns": 6, "soldiers": entries, "aliens_killed": {}, "recovered": []}


func entry(id: int, alive: bool, hp_start: int, hp_end: int, kills: int = 0) -> Dictionary:
	return {"roster_id": id, "alive": alive, "hp_start": hp_start, "hp_end": hp_end, "kills": kills,
		"shots": kills, "hits": kills, "killed_by": "" if alive else "rattler"}


func test_default_squad_unchanged() -> void:
	var b = Battle.new(42)
	var vigil: Array = b.living(Unit.Side.VIGIL)
	t.check(vigil.size() == 4 and vigil.all(func(u): return u.roster_id == -1), "no squad: default squad of 4, no roster ids")
	t.check(b.mission_result().is_empty(), "mission_result is empty before the battle ends")


func test_squad_input() -> void:
	var r = Roster.new(3)
	var ids: Array = [0, 4, 6]
	var b = Battle.new(9, true, r.squad_for(ids))
	var vigil: Array = b.living(Unit.Side.VIGIL)
	t.check(vigil.size() == 3, "squad input: battle fields exactly the squad given")
	var ok := true
	for i in range(3):
		var s: Dictionary = r.get_soldier(ids[i])
		var u = vigil[i]
		ok = ok and u.roster_id == s["id"] and u.max_hp == s["max_hp"] and u.hp == s["max_hp"] \
			and u.aim == s["aim"] and u.role == s["class"] and u.weapon == Battle.WEAPONS[s["weapon"]]
	t.check(ok, "squad input: units carry the roster's stats, class and weapon")
	t.check(str(b.squad_records) == str(r.squad_for(ids)), "battle exposes the squad it was given")
	var b2 = Battle.new(9, true, r.squad_for(ids))
	t.check(b.map.obj == b2.map.obj and str(b.units.map(func(u): return u.pos)) == str(b2.units.map(func(u): return u.pos)),
		"squad input: deterministic from seed and squad")


func test_mission_result() -> void:
	var seen_victory := false
	var seen_defeat := false
	for seed in range(1, 9):
		var r = Roster.new(seed)
		var b = Battle.new(seed, true, r.squad_for([0, 1, 4, 6]))
		b.ai_driver = AI.new()
		Autoplay.play(b, 40)
		if b.winner == -1:
			continue
		var res: Dictionary = b.mission_result()
		var dead_aliens: int = b.units.filter(func(u): return u.side == Unit.Side.ALIEN and not u.alive).size()
		var counted: int = 0
		for k in res["aliens_killed"]:
			counted += int(res["aliens_killed"][k])
		var kills: int = 0
		var consistent: bool = res["soldiers"].size() == 4
		for e in res["soldiers"]:
			kills += int(e["kills"])
			consistent = consistent and (e["alive"] == (int(e["hp_end"]) > 0)) and int(e["hits"]) <= int(e["shots"]) \
				and (e["alive"] == (e["killed_by"] == "")) and [0, 1, 4, 6].has(int(e["roster_id"]))
		t.check(consistent, "mission_result seed %d: soldier entries are consistent" % seed)
		t.check(counted == dead_aliens and kills <= dead_aliens, "mission_result seed %d: kills add up" % seed)
		if res["outcome"] == "victory":
			seen_victory = true
			t.check(res["recovered"].size() == dead_aliens, "victory recovers one corpse per dead alien")
		else:
			seen_defeat = true
			t.check(res["recovered"].is_empty(), "defeat recovers nothing")
	t.check(seen_victory, "at least one autoplayed battle is won")


func test_death_and_memorial() -> void:
	var r = Roster.new(1)
	var ev: Array = r.apply_mission_result(fake_result("victory", [entry(0, false, 8, 0), entry(1, true, 8, 8, 2), entry(2, true, 8, 8)]))
	var s: Dictionary = r.get_soldier(0)
	t.check(s["status"] == "kia" and r.memorial().size() == 1 and not r.available().has(s), "the dead go to the memorial and never deploy")
	t.check(s["death"]["killed_by"] == "rattler" and s["death"]["squadmates"] == [1, 2] and s["death"]["mission"] == 1,
		"memorial records cause, mission and squadmates present")
	t.check(ev[0]["type"] == "death", "death event reported")
	r.advance_days(30)
	t.check(r.get_soldier(0)["status"] == "kia", "death is permanent")


func test_wounds_and_fatigue() -> void:
	var r = Roster.new(1)
	var hp: int = r.get_soldier(0)["max_hp"]
	r.apply_mission_result(fake_result("victory", [entry(0, true, hp, hp - 3), entry(1, true, 8, 8)]))
	var s: Dictionary = r.get_soldier(0)
	t.check(s["wound_days"] == 3 * Roster.WOUND_DAYS_PER_HP and not r.can_deploy(s), "a wounded soldier is out for days scaled by HP lost")
	r.advance_days(s["wound_days"] - 1)
	t.check(not r.can_deploy(s), "still wounded a day early")
	r.advance_days(1)
	t.check(r.can_deploy(s), "healed after the recovery time")
	var f: Dictionary = r.get_soldier(3)
	r.apply_mission_result(fake_result("victory", [entry(3, true, 8, 8)]))
	t.check(r.can_deploy(f), "one mission tires but does not exhaust")
	r.apply_mission_result(fake_result("victory", [entry(3, true, 8, 8)]))
	t.check(int(f["fatigue"]) >= Roster.FATIGUE_EXHAUSTED and not r.can_deploy(f), "two missions without rest exhaust a soldier")
	r.advance_days(1)
	t.check(r.can_deploy(f), "a day's rest lets them deploy again")


func test_promotion() -> void:
	var r = Roster.new(1)
	var s: Dictionary = r.get_soldier(2)
	var aim0: int = s["aim"]
	var ev: Array = r.apply_mission_result(fake_result("victory", [entry(2, true, 8, 8, 3)]))
	t.check(s["xp"] == Roster.XP_SURVIVE + 3 * Roster.XP_PER_KILL + Roster.XP_VICTORY, "xp from survival, kills and victory")
	t.check(s["rank"] == 1 and s["aim"] == aim0 + 4 and s["callsign"] != "", "promotion raises stats and earns a callsign")
	t.check(ev.any(func(e): return e["type"] == "promotion") and ev.any(func(e): return e["type"] == "callsign"), "promotion events reported")
	t.check(r.squad_for([2])[0]["name"].begins_with(s["surname"] + " \""), "battle name is surname then callsign")
	var dead_sign: String = s["callsign"]
	s["status"] = "kia"
	var taken := {}
	for i in range(80):
		var c: String = r._fresh_callsign()
		taken[c] = true
		var n: Dictionary = r.recruit()
		n["callsign"] = c
	t.check(not taken.has(dead_sign), "a dead soldier's callsign is never given out again")
	t.check(taken.has("") and taken.size() == r.CALLSIGNS.size(), "callsigns never repeat; when all are taken, none is given")
	var lone: Dictionary = r.get_soldier(3)
	r.apply_mission_result(fake_result("defeat", [entry(3, true, 8, 8)]))
	t.check(lone["xp"] == Roster.XP_SURVIVE and lone["rank"] == 0, "no promotion below the threshold")


func test_persistence() -> void:
	var r = Roster.new(5)
	r.apply_mission_result(fake_result("victory", [entry(0, false, 8, 0), entry(1, true, 8, 5, 4)]))
	r.advance_days(2)
	var data = JSON.parse_string(JSON.stringify(r.to_data()))
	var r2 = Roster.from_data(data)
	t.check(r2.day == 2 and r2.memorial().size() == 1 and r2.get_soldier(1)["rank"] == r.get_soldier(1)["rank"],
		"roster survives a JSON round trip")
	t.check(r2.recruit()["surname"] == r.recruit()["surname"], "recruiting continues the same after a reload")


func test_battle_chain() -> void:
	var r = Roster.new(11)
	var flown := 0
	var ok := true
	for m in range(5):
		var fit: Array = r.available()
		while fit.size() < 4:
			fit.append(r.recruit())
		var ids: Array = fit.slice(0, 4).map(func(s): return s["id"])
		var before: Array = ids.map(func(id): return int(r.get_soldier(id)["missions"]))
		var b = Battle.new(500 + m, true, r.squad_for(ids))
		b.ai_driver = AI.new()
		Autoplay.play(b, 40)
		if b.winner == -1:
			continue
		var res: Dictionary = b.mission_result()
		r.apply_mission_result(res)
		flown += 1
		for i in range(4):
			var s: Dictionary = r.get_soldier(ids[i])
			ok = ok and int(s["missions"]) == before[i] + 1
			var alive: bool = res["soldiers"][i]["alive"]
			ok = ok and (s["status"] == "active") == alive
		r.advance_days(3)
	t.check(flown >= 3, "battle chain: most missions finish")
	t.check(ok, "battle chain: every deployed soldier's record reflects the mission")
	t.check(r.available().all(func(s): return s["status"] == "active"), "battle chain: the dead never come back")
