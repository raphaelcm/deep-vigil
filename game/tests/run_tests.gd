extends SceneTree
## Headless test runner.
## Run: godot --headless --path game --script res://tests/run_tests.gd   (or game/tests/run_tests.sh)
##
## It has no preloads: each suite is loaded at run time, so a suite (or a sim script it uses) that
## fails to compile is reported here instead of stopping Godot from loading the runner at all.
## Any script or engine error logged during the run is a failure: a GDScript runtime error aborts
## the function it happens in and execution carries on, so checks after it would silently not run.
## A suite is a script with run(runner) that calls runner.check(cond, label). Add new suites to SUITES.
## Suites may also use the shared fixtures soldier(), blank_battle() and _log_text() (they live in test_core.gd).
## The last line is always "N passed, M failed"; the exit code is 0 only when M is 0.

const SUITES := [
	"res://tests/test_core.gd",
	"res://tests/test_campaign.gd",
	"res://tests/test_roster.gd",
	"res://tests/test_evac.gd",
	"res://tests/test_look.gd",
	"res://tests/test_campaign_flow.gd",
	"res://tests/test_campaign_words.gd",
	"res://tests/test_balance.gd",
]


## Counts every error Godot logs (script errors, push_error, engine errors) while the tests run.
class ErrorCounter extends Logger:
	var count := 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array) -> void:
		_mutex.lock()
		count += 1
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


var failures := 0
var passes := 0
var _done := false
var _fixtures = null   # a test_core.gd instance, loaded on first use


func _init() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var t0 := Time.get_ticks_msec()
	# Nothing here may fail on a script error: a failing call returns, and the summary and quit still run.
	for path in SUITES:
		_run_suite(path, errors)
	OS.remove_logger(errors)
	print("\n%d passed, %d failed (%d ms)" % [passes, failures, Time.get_ticks_msec() - t0])
	_done = true
	quit(1 if failures > 0 else 0)


func _run_suite(path: String, errors: ErrorCounter) -> void:
	var before := errors.count
	var script = load(path)
	if script == null or not script.can_instantiate():
		fail("%s did not load: it, or a script it uses, fails to compile (see the errors above)" % path)
		return
	if _call_run(script) != true:
		fail("%s stopped before the end of run()" % path)
	if errors.count > before:
		fail("%s logged %d error(s) (see above)" % [path, errors.count - before])


## Returns true only if run() returned normally: a script error aborts this function before the return.
func _call_run(script) -> bool:
	script.new().run(self)
	return true


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
	else:
		fail(label)


# Shared fixtures, forwarded to test_core.gd (loaded at run time, like every suite).
func soldier(b, pos: Vector2i, s: int = 0):
	return _core().soldier(b, pos, s)


func blank_battle(w: int = 12, h: int = 12):
	return _core().blank_battle(w, h)


func _log_text(b, end := true) -> String:
	return _core()._log_text(b, end)


func _core():
	if _fixtures == null:
		_fixtures = load("res://tests/test_core.gd").new()
	return _fixtures


func fail(label: String) -> void:
	failures += 1
	print("FAIL: ", label)


## Backstop: _init always quits, so the main loop should never get here. If it does, fail rather than idle forever.
func _process(_delta: float) -> bool:
	if not _done:
		print("FAIL: the test runner reached the main loop without finishing")
		quit(2)
	return true
