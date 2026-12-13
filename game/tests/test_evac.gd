extends RefCounted
## Evac zone and extraction tests. Called from run_tests.gd.

const Unit = preload("res://sim/unit.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Replay = preload("res://sim/replay.gd")
const Roster = preload("res://sim/roster.gd")
const Autoplay = preload("res://tests/autoplay.gd")

var t  # the test runner: check(), soldier(), blank_battle(), _log_text()


func run(runner) -> void:
	t = runner
	test_start_zone()
	test_extract_rules()
	test_extracted_is_out_of_play()
	test_full_evacuation()
	test_victory_after_partial_extraction()
	test_evacuated_with_dead()
	test_withdraw_autoplay_and_replay()


## Two soldiers and one alien on an open map, with the southern rows as an evac zone.
func small_battle() -> Array:
	var b = t.blank_battle(12, 12)
	var a = t.soldier(b, Vector2i(3, 10))
	var c = t.soldier(b, Vector2i(5, 10))
	var e = t.soldier(b, Vector2i(4, 2), Unit.Side.ALIEN)
	var tiles: Array = []
	for y in range(9, 12):
		for x in range(12):
			tiles.append(Vector2i(x, y))
	b.evac_zones = [{"id": "start", "kind": "start", "tiles": tiles, "open": true}]
	b.update_vision()
	return [b, a, c, e]


func test_start_zone() -> void:
	var ok := true
	for seed in [1, 3, 7, 42]:
		var b = Battle.new(seed)
		ok = ok and b.evac_zones.size() == 1 and b.evac_zones[0]["kind"] == "start" and b.evac_zones[0]["open"]
		for u in b.living(Unit.Side.VIGIL):
			ok = ok and not b.evac_zone_at(u.pos).is_empty()
		for tile in b.evac_zones[0]["tiles"]:
			ok = ok and b.map.walkable(tile)
	t.check(ok, "every battle has an open start evac zone under the squad's spawns, all walkable")


func test_extract_rules() -> void:
	var s := small_battle()
	var b = s[0]
	var a = s[1]
	var c = s[2]
	b.move(a, Vector2i(3, 6))  # out of the zone
	t.check(not b.can_extract(a) and b.extract(a).is_empty(), "no extraction outside an evac zone")
	var log_size: int = b.command_log.size()
	c.pips = 1
	var ev: Array = b.extract(c)
	t.check(ev.size() == 1 and ev[0]["type"] == "extract" and ev[0]["unit"] == c.id and ev[0]["zone"] == "start",
		"extracting emits one extract event")
	t.check(c.extracted and c.alive and c.pips == 0 and b.command_log.size() == log_size + 1 and b.command_log[-1] == ["extract", c.id],
		"extraction needs one pip, spends them all, and is logged")
	var s2 := small_battle()
	var b2 = s2[0]
	b2.set_overwatch(s2[1])
	t.check(not b2.can_extract(s2[1]), "a soldier with no pips left cannot extract")
	b2.evac_zones[0]["open"] = false
	t.check(not b2.can_extract(s2[2]), "a closed zone does not extract")


func test_extracted_is_out_of_play() -> void:
	var s := small_battle()
	var b = s[0]
	var a = s[1]
	var e = s[3]
	e.known[a.id] = a.pos
	b.extract(a)
	t.check(not b.living(Unit.Side.VIGIL).has(a) and b.unit_at(a.pos) == null, "an extracted soldier leaves the map")
	b.end_turn()  # alien side, no driver
	e.pips = 4
	t.check(b.shoot(e, a).is_empty(), "an extracted soldier cannot be shot")
	b.perceive(e)
	t.check(not e.known.has(a.id), "aliens forget an extracted soldier")
	t.check(b.winner == -1, "the battle goes on while a soldier remains")


func test_full_evacuation() -> void:
	var b = Battle.new(3)
	b.ai_driver = AI.new()
	var ev: Array = []
	for u in b.living(Unit.Side.VIGIL):
		ev.append_array(b.extract(u))
	t.check(b.winner == Unit.Side.ALIEN and b.outcome() == "evacuated", "extracting every soldier ends the mission as evacuated")
	t.check(ev[-1]["type"] == "game_over" and ev[-1]["outcome"] == "evacuated", "game_over carries the outcome")
	var r: Dictionary = b.mission_result()
	t.check(r["outcome"] == "evacuated" and r["soldiers"].all(func(x): return x["alive"] and x["extracted"] and x["killed_by"] == ""),
		"MissionResult: everyone alive and extracted")
	t.check(r["recovered"].is_empty(), "evacuated recovers nothing: the field was not held")
	t.check(b.end_turn().is_empty(), "no turns after the mission ends")


func test_victory_after_partial_extraction() -> void:
	var s := small_battle()
	var b = s[0]
	var a = s[1]
	var c = s[2]
	var e = s[3]
	b.extract(a)
	e.hp = 1
	c.aim = 200
	b.shoot(c, e, "aimed")
	t.check(b.outcome() == "victory", "the squad still on the map can win after others extract")
	var r: Dictionary = b.mission_result()
	var ra: Dictionary = r["soldiers"][0]
	var rc: Dictionary = r["soldiers"][1]
	t.check(ra["extracted"] and ra["alive"] and not rc["extracted"] and rc["alive"], "per-soldier extracted flag on a victory")
	t.check(r["recovered"] == ["whisperer_corpse"], "a won field is recovered even if some soldiers left early")


func test_evacuated_with_dead() -> void:
	var s := small_battle()
	var b = s[0]
	var a = s[1]
	var c = s[2]
	var e = s[3]
	b.extract(a)
	b._damage(c, 99, e)
	b._check_winner()
	var r: Dictionary = b.mission_result()
	t.check(r["outcome"] == "evacuated" and r["soldiers"][0]["alive"] and not r["soldiers"][1]["alive"]
		and r["soldiers"][1]["killed_by"] == "whisperer" and not r["soldiers"][1]["extracted"],
		"the last soldier on the map dying after others got out: evacuated, with the dead counted")
	# Consumers keep working: the roster buries the dead and keeps the survivor.
	var roster = Roster.new(2)
	r["soldiers"][0]["roster_id"] = 0
	r["soldiers"][1]["roster_id"] = 1
	var story: Array = roster.apply_mission_result(r)
	t.check(roster.soldiers[1]["status"] == "kia" and roster.soldiers[0]["status"] != "kia"
		and story.any(func(x): return x["type"] == "death" and x["id"] == 1), "the roster reads an evacuated MissionResult")


## The balance harness's withdraw rule pulls soldiers out on some seeds, and those games replay exactly.
func test_withdraw_autoplay_and_replay() -> void:
	var extractions := 0
	var replay_ok := true
	var outcomes := {}
	for seed in range(1, 7):
		var b = Battle.new(seed)
		b.ai_driver = AI.new()
		Autoplay.play(b, 40, true)
		outcomes[b.outcome()] = int(outcomes.get(b.outcome(), 0)) + 1
		var n := 0
		for c in b.command_log:
			if c[0] == "extract":
				n += 1
		extractions += n
		if n > 0:
			var r: Dictionary = Replay.verify(Replay.parse(t._log_text(b)))
			if not r["ok"]:
				print("  evac replay seed %d: %s" % [seed, r["error"]])
				replay_ok = false
	print("withdraw autoplay, 6 seeds: %s, %d extractions" % [str(outcomes), extractions])
	t.check(extractions > 0, "the withdraw rule extracts soldiers in some games")
	t.check(replay_ok, "games with extractions replay to the identical final state")
	# A hand-played evacuation: move out, come back, extract everyone; replay it.
	var b2 = Battle.new(11)
	b2.ai_driver = AI.new()
	var start: Dictionary = {}
	for u in b2.living(Unit.Side.VIGIL):
		start[u.id] = u.pos
		b2.move(u, u.pos + Vector2i(0, -2))
	b2.end_turn()
	for u in b2.living(Unit.Side.VIGIL):
		b2.move(u, start[u.id])
		b2.extract(u)
	var r2: Dictionary = Replay.verify(Replay.parse(t._log_text(b2)))
	t.check(b2.outcome() == "evacuated" and r2["ok"] and r2["battle"].outcome() == "evacuated",
		"an evacuation replays to the same end state and outcome%s" % ("" if r2["ok"] else ": " + r2["error"]))
