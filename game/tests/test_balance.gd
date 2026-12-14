extends RefCounted
## W-Balance tests: the battle's alien input (ROADMAP §5) and the careful Vigil player the harness uses.
## A suite listed in run_tests.gd.

const Unit = preload("res://sim/unit.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Replay = preload("res://sim/replay.gd")
const VigilBot = preload("res://tools/vigil_bot.gd")

var t  # the test runner: check(), _log_text()


func run(runner) -> void:
	t = runner
	test_alien_input()
	test_alien_input_replays()
	test_careful_player()


func _kinds(b) -> Array:
	return b.units.filter(func(u): return u.side == Unit.Side.ALIEN).map(func(u): return u.kind)


func test_alien_input() -> void:
	var d = Battle.new(12)
	t.check(_kinds(d) == Battle.DEFAULT_ALIENS and d.alien_kinds.is_empty(), "no alien input spawns the default six")
	var four = Battle.new(12, true, [], ["rattler", "whisperer", "whisperer", "whisperer"])
	t.check(_kinds(four) == ["rattler", "whisperer", "whisperer", "whisperer"], "the alien input sets kinds and count")
	var won = Battle.new(12, true, [], ["whisperer"])
	won.units[4].alive = false
	won._check_winner()
	t.check(won.mission_result()["aliens"] == ["whisperer"], "MissionResult echoes the aliens the battle spawned")
	var eight: Array = Battle.DEFAULT_ALIENS + ["whisperer", "rattler"]
	var big = Battle.new(12, true, [], eight)
	t.check(_kinds(big).size() == 8, "up to eight aliens (the map's alien spawn points)")
	# Same map and squad: the alien input draws no RNG.
	var same := true
	for i in range(4):
		same = same and four.units[i].name == d.units[i].name and four.units[i].pos == d.units[i].pos
	t.check(same and four.map.revision == d.map.revision, "the alien input leaves the map and squad unchanged")


func test_alien_input_replays() -> void:
	var b = Battle.new(21, true, [], ["whisperer", "rattler", "whisperer", "whisperer"])
	b.ai_driver = AI.new()
	VigilBot.new().play(b, 12)
	var log: Dictionary = Replay.parse(t._log_text(b))
	var r: Dictionary = Replay.verify(log)
	t.check(r["ok"] and b.command_log.size() > 10, "a battle with an alien input replays to the identical final state%s" % ("" if r["ok"] else ": " + r["error"]))
	log["header"].erase("aliens")
	t.check(not Replay.verify(log)["ok"], "the same log without its alien input is reported as diverging")


func test_careful_player() -> void:
	var ended := 0
	for seed in [2, 4, 6]:
		var b = Battle.new(seed)
		b.ai_driver = AI.new()
		VigilBot.new().play(b, 40)
		ended += int(b.winner != -1)
	t.check(ended == 3, "the careful player finishes its battles (%d/3)" % ended)
