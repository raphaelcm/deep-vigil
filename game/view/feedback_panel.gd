extends CanvasLayer
## The three playtest questions, answerable at any moment (F8) or from the mission-end screen.
## Reads: the player's answers.
## Writes: a report zip, through Playtest.make_report(); then shows where it is.
## Does NOT touch: battle state, the log contents, or the network.
## The game is paused while the panel is open, so typing never pans the camera or moves the turn on.

signal closed

const Report = preload("res://view/report.gd")
const UiStyle = preload("res://view/ui_style.gd")

var context := ""
var _fields := {}
var _status: Label
var _was_paused := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true
	var root := UiStyle.backdrop(self)
	var box := UiStyle.panel(root, 640)
	box.add_child(UiStyle.title("FIELD REPORT"))
	box.add_child(UiStyle.body("Three questions. Short answers are fine. Your answers and a replay of this mission go into one file for you to send."))
	for q in Report.QUESTIONS:
		box.add_child(UiStyle.body(q[1], true))
		var t := TextEdit.new()
		t.custom_minimum_size = Vector2(0, 58)
		t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		box.add_child(t)
		_fields[q[0]] = t
	_status = UiStyle.body("")
	_status.visible = false
	box.add_child(_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var save := UiStyle.button(row, "Save report and show the file")
	save.pressed.connect(_save)
	var cancel := UiStyle.button(row, "Back to the game")
	cancel.pressed.connect(close)
	_fields["best"].grab_focus.call_deferred()


func _save() -> void:
	var answers := {"context": context}
	for k in _fields:
		answers[k] = _fields[k].text
	var path: String = Playtest.make_report(answers)
	if path == "":
		_status.text = "Could not write the report. The game's log folder is: %s" % ProjectSettings.globalize_path("user://playtest")
	else:
		_status.text = "Saved. Please send this file to the creator:\n%s" % path
		OS.shell_show_in_file_manager(path)
	_status.visible = true


func close() -> void:
	get_tree().paused = _was_paused
	closed.emit()
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
