extends RefCounted
## Evac tests: the landed craft and its take-off. Called from run_tests.gd.

const Unit = preload("res://sim/unit.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Replay = preload("res://sim/replay.gd")
const Roster = preload("res://sim/roster.gd")
const Autoplay = preload("res://tests/autoplay.gd")

var t  # the test runner: check(), soldier(), blank_battle(), _log_text()


func run(runner) -> void:
	t = runner
	test_dropship_zone()
	test_take_off_rules()
	test_take_off_everyone_aboard()
	test_left_behind()
	test_recovery()
	test_defeat_is_still_a_wipe()
	test_withdraw_autoplay_and_replay()


## Two soldiers aboard a craft (the southern rows) and one alien on an open map.
func small_battle() -> Array:
	var b = t.blank_battle(12, 12)
	var a = t.soldier(b, Vector2i(3, 10))
	var c = t.soldier(b, Vector2i(5, 10))
	var e = t.soldier(b, Vector2i(4, 2), Unit.Side.ALIEN)
	var tiles: Array = []
	for y in range(9, 12):
		for x in range(12):
			tiles.append(Vector2i(x, y))
	b.evac_zones = [{"id": "dropship", "kind": "craft", "tiles": tiles, "open": true}]
	b.update_vision()
	return [b, a, c, e]


func test_dropship_zone() -> void:
	var ok := true
	for seed in [1, 3, 7, 42]:
		var b = Battle.new(seed)
		ok = ok and b.evac_zones.size() == 1 and b.evac_zones[0]["kind"] == "craft" and b.evac_zones[0]["open"]
		for u in b.living(Unit.Side.VIGIL):
			ok = ok and b.is_aboard(u)
		for tile in b.evac_zones[0]["tiles"]:
			ok = ok and b.map.walkable(tile)
	t.check(ok, "every battle starts with the squad aboard an open dropship zone, all walkable")


func test_take_off_rules() -> void:
	var s := small_battle()
	var b = s[0]
	var a = s[1]
	var c = s[2]
	b.move(a, Vector2i(3, 6))
	b.move(c, Vector2i(5, 6))
	t.check(not b.can_take_off() and b.take_off().is_empty() and b.winner == -1, "no take-off with nobody aboard")
	var s2 := small_battle()
	var b2 = s2[0]
	b2.set_overwatch(s2[1])
	b2.set_overwatch(s2[2])
	t.check(b2.can_take_off(), "take-off costs no pips: soldiers with none left still leave")
	b2.side = Unit.Side.ALIEN
	t.check(not b2.can_take_off(), "no take-off on the aliens' turn")
	b2.side = Unit.Side.VIGIL
	b2.evac_zones[0]["open"] = false
	t.check(not b2.can_take_off(), "a closed zone does not take off")


func test_take_off_everyone_aboard() -> void:
	var b = Battle.new(3)
	b.ai_driver = AI.new()
	var n: int = b.command_log.size()
	var ev: Array = b.take_off()
	t.check(ev.size() == 2 and ev[0]["type"] == "take_off" and ev[0]["zone"] == "dropship" and ev[0]["aboard"].size() == 4
		and ev[0]["left_behind"].is_empty() and ev[1]["type"] == "game_over" and ev[1]["outcome"] == "evacuated",
		"take-off with everyone aboard: one take_off event, then game over (evacuated)")
	t.check(b.command_log.size() == n + 1 and b.command_log[-1] == ["take_off"], "take-off is logged")
	var r: Dictionary = b.mission_result()
	t.check(r["outcome"] == "evacuated" and r["soldiers"].all(func(x): return x["alive"] and x["extracted"] and not x["left_behind"]),
		"MissionResult: everyone alive and extracted")
	t.check(b.end_turn().is_empty() and b.living(Unit.Side.VIGIL).is_empty(), "nothing happens after take-off")


func test_left_behind() -> void:
	var s := small_battle()
	var b = s[0]
	var a = s[1]
	var c = s[2]
	b.move(a, Vector2i(3, 6))
	var ev: Array = b.take_off()
	t.check(ev[0]["aboard"] == [c.id] and ev[0]["left_behind"] == [a.id], "take_off lists who is aboard and who is left")
	var r: Dictionary = b.mission_result()
	var ra: Dictionary = r["soldiers"][0]
	t.check(r["outcome"] == "evacuated" and not ra["alive"] and ra["left_behind"] and not ra["extracted"] and ra["killed_by"] == "left_behind",
		"a soldier outside the craft is left behind (captured: dead to the roster)")
	t.check(r["soldiers"][1]["extracted"] and r["soldiers"][1]["alive"], "the soldier aboard is extracted")
	# Consumers keep working: the roster loses the one left behind and keeps the other.
	var roster = Roster.new(2)
	r["soldiers"][0]["roster_id"] = 0
	r["soldiers"][1]["roster_id"] = 1
	roster.apply_mission_result(r)
	t.check(roster.soldiers[0]["status"] == "kia" and roster.soldiers[1]["status"] != "kia", "the roster reads a take-off MissionResult")


func test_recovery() -> void:
	var s := small_battle()
	var b = s[0]
	var e = s[3]
	var e2 = t.soldier(b, Vector2i(8, 3), Unit.Side.ALIEN)
	e.pos = Vector2i(7, 10)  # inside the craft
	b._damage(e, 99, s[1])
	b._damage(e2, 99, s[1])  # outside
	t.check(b.winner == -1, "(setup) the battle is still running")
	var t3 = t.soldier(b, Vector2i(1, 2), Unit.Side.ALIEN)  # keeps the mission going
	var ev: Array = b.take_off()
	t.check(ev[0]["recovered"] == ["whisperer_corpse"] and b.mission_result()["recovered"] == ["whisperer_corpse"],
		"take-off recovers only the corpses inside the craft")
	var v := small_battle()
	var bv = v[0]
	v[3].hp = 1
	v[2].aim = 200
	bv.shoot(v[2], v[3], "aimed")
	var rv: Dictionary = bv.mission_result()
	t.check(rv["outcome"] == "victory" and rv["recovered"] == ["whisperer_corpse"] and rv["soldiers"].all(func(x): return not x["extracted"]),
		"a won field recovers every corpse; nobody counts as extracted")


func test_defeat_is_still_a_wipe() -> void:
	var s := small_battle()
	var b = s[0]
	b._damage(s[1], 99, s[3])
	b._damage(s[2], 99, s[3])
	b._check_winner()
	t.check(b.outcome() == "defeat" and b.mission_result()["recovered"].is_empty(), "every soldier dead without a take-off: defeat")


## The balance harness's withdraw rule takes off on some seeds, and those games replay exactly.
func test_withdraw_autoplay_and_replay() -> void:
	var take_offs := 0
	var replay_ok := true
	var outcomes := {}
	for seed in range(1, 7):
		var b = Battle.new(seed)
		b.ai_driver = AI.new()
		Autoplay.play(b, 40, true)
		outcomes[b.outcome()] = int(outcomes.get(b.outcome(), 0)) + 1
		if b.command_log.has(["take_off"]):
			take_offs += 1
			var r: Dictionary = Replay.verify(Replay.parse(t._log_text(b)))
			if not r["ok"]:
				print("  take-off replay seed %d: %s" % [seed, r["error"]])
				replay_ok = false
	print("withdraw autoplay, 6 seeds: %s, %d take-offs" % [str(outcomes), take_offs])
	t.check(take_offs > 0, "the withdraw rule takes off in some games")
	t.check(replay_ok, "games with a take-off replay to the identical final state")
	# Hand-played: two soldiers step out, the craft leaves without them; replay it.
	var b2 = Battle.new(11)
	b2.ai_driver = AI.new()
	var squad: Array = b2.living(Unit.Side.VIGIL)
	for u in squad.slice(0, 2):
		var search: Dictionary = b2.reachable_for(u, 2)
		var far: Vector2i = u.pos
		for tile in search["cost"]:
			if tile.y < far.y:
				far = tile
		b2.move(u, far)
	b2.end_turn()
	b2.take_off()
	var lost: int = b2.units.filter(func(u): return u.left_behind).size()
	var r2: Dictionary = Replay.verify(Replay.parse(t._log_text(b2)))
	t.check(b2.outcome() == "evacuated" and lost >= 1 and r2["ok"] and r2["battle"].outcome() == "evacuated"
		and r2["battle"].units.filter(func(u): return u.left_behind).size() == lost,
		"a take-off leaving soldiers behind replays to the same end state%s" % ("" if r2["ok"] else ": " + r2["error"]))
