extends Node
## Playtest recorder (autoload "Playtest").
## Reads: the running scene's `battle` (read-only: seed, command_log, winner, units) and build_info.json.
## Writes: under user://playtest/ — one log per battle (logs/*.dvlog, flushed every frame, so a crash
##   loses at most the frame it happened in), a summary at mission end (logs/*.summary.json), and
##   report zips built by view/report.gd. Holds `next_seed` for "play again".
## Does NOT touch: battle state or rules, the tactical view's nodes, or the network (nothing is uploaded).
##
## F8 opens the feedback panel at any moment, and marks that moment in the log.

const Replay = preload("res://sim/replay.gd")
const Report = preload("res://view/report.gd")
const FeedbackPanel = preload("res://view/feedback_panel.gd")

const DIR := "user://playtest"
const FIRST_SEED := 7   # every tester's first mission is the same map, so reports are comparable

var next_seed := -1     # read by view/main.gd when a battle starts; -1 = the default seed
var build := {}
var log_path := ""
var summary_path := ""
var previous_unclosed := ""  # a log from an earlier session that never got an end record (crash or kill)

var _battle = null
var _file: FileAccess
var _written := 0
var _ended := false
var _started_msec := 0
var _panel = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR + "/logs")
	DirAccess.make_dir_recursive_absolute(DIR + "/reports")
	build = _read_build()
	previous_unclosed = _find_unclosed_log()
	print("playtest: logging to ", ProjectSettings.globalize_path(DIR))
	if OS.get_cmdline_user_args().has("--autoplay"):
		add_child(load("res://view/autoplay.gd").new())


func _read_build() -> Dictionary:
	var info := {"version": str(ProjectSettings.get_setting("application/config/version", "dev")), "commit": "dev"}
	if FileAccess.file_exists("res://build_info.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://build_info.json"))
		if parsed is Dictionary:
			info.merge(parsed, true)
	info["godot"] = Engine.get_version_info()["string"]
	info["os"] = OS.get_name()
	return info


# ---------------------------------------------------------------- recording

func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	var b = scene.get("battle") if scene != null else null
	if b != _battle:
		_close("new_battle")
		_battle = b
		if b != null:
			_open(b)
	if _battle == null or _file == null:
		return
	_flush_commands()
	if _battle.winner != -1 and not _ended:
		_finish()


func _open(b) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	log_path = "%s/logs/%s_seed%d.dvlog" % [DIR, stamp, b.seed_value]
	summary_path = log_path.replace(".dvlog", ".summary.json")
	_file = FileAccess.open(log_path, FileAccess.WRITE)
	_written = 0
	_ended = false
	_started_msec = Time.get_ticks_msec()
	if _file == null:
		push_error("playtest: cannot write %s" % log_path)
		return
	_file.store_line(JSON.stringify({"type": "header", "format": Replay.FORMAT, "seed": b.seed_value,
		"build": build, "started": Time.get_datetime_string_from_system(true) + "Z"}))
	_file.flush()


func _flush_commands() -> void:
	var cl: Array = _battle.command_log
	if cl.size() == _written:
		return
	for i in range(_written, cl.size()):
		_file.store_line(Replay.cmd_line(i, cl[i]))
	_written = cl.size()
	_file.flush()


func _end_record(reason: String) -> void:
	_file.store_line(JSON.stringify({"type": "end", "reason": reason, "commands": _written,
		"digest": Replay.digest(_battle), "seconds": (Time.get_ticks_msec() - _started_msec) / 1000}))
	_file.flush()


## Mission over: close the log and write the summary.
func _finish() -> void:
	_ended = true
	_end_record("game_over")
	var f := FileAccess.open(summary_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary(), "  "))


func _close(reason: String) -> void:
	if _file == null:
		return
	if _battle != null:
		_flush_commands()
		if not _ended:
			_end_record(reason)
	_file.close()
	_file = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close("quit")
	elif what == NOTIFICATION_CRASH and _file != null:
		# Best effort: the commands are already on disk, this only labels the end.
		_file.store_line(JSON.stringify({"type": "end", "reason": "crash", "commands": _written}))
		_file.flush()


## Flags the current moment in the log so it can be replayed to exactly here.
func mark(note: String) -> void:
	if _file == null:
		return
	_flush_commands()
	_file.store_line(JSON.stringify({"type": "mark", "at": _written, "turn": _battle.turn, "note": note}))
	_file.flush()


## What happened in the battle being recorded. Uses the battle's mission_result() when it has one
## (the MissionResult contract in ROADMAP §5), and what is visible in battle state otherwise.
func summary() -> Dictionary:
	var b = _battle
	if b == null:
		return {}
	var soldiers: Array = []
	var killed := {}
	for u in b.units:
		if u.side == 0:
			soldiers.append({"name": u.name, "role": u.role, "alive": u.alive, "hp": max(u.hp, 0), "max_hp": u.max_hp})
		elif not u.alive:
			killed[u.kind] = killed.get(u.kind, 0) + 1
	var out := {"seed": b.seed_value, "outcome": ["victory", "defeat"][b.winner] if b.winner != -1 else "unfinished",
		"turns": b.turn, "commands": b.command_log.size(), "soldiers": soldiers, "aliens_killed": killed,
		"seconds": (Time.get_ticks_msec() - _started_msec) / 1000, "build": build,
		"log": log_path.get_file()}
	if b.winner != -1 and b.has_method("mission_result"):
		out["mission_result"] = b.mission_result()
	return out


# ---------------------------------------------------------------- feedback

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_F8:
		open_feedback()
		get_viewport().set_input_as_handled()


## Opens the feedback panel over whatever is on screen. The game pauses while it is open.
func open_feedback(context := "") -> void:
	if _panel != null:
		return
	if context == "":
		context = "mid-mission, turn %d" % _battle.turn if _battle != null and not _ended else "between missions"
	mark("feedback opened (%s)" % context)
	_panel = FeedbackPanel.new()
	_panel.context = context
	_panel.closed.connect(func(): _panel = null)
	add_child(_panel)


## Bundles the current log, its summary, the engine log and the player's answers into one zip.
## Returns the zip's absolute path.
func make_report(answers: Dictionary) -> String:
	if _file != null:
		_flush_commands()
	var sum := summary()
	sum["feedback"] = answers
	return Report.build(DIR + "/reports", log_path, sum, previous_unclosed)


func _find_unclosed_log() -> String:
	var dir := DirAccess.open(DIR + "/logs")
	if dir == null:
		return ""
	var logs: Array = Array(dir.get_files()).filter(func(n): return n.ends_with(".dvlog"))
	if logs.is_empty():
		return ""
	logs.sort()
	var newest: String = DIR + "/logs/" + logs[-1]
	var end: Dictionary = Replay.load_file(newest)["end"]
	return newest if end.is_empty() or end.get("reason", "") == "crash" else ""
