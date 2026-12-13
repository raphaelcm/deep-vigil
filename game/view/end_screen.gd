extends CanvasLayer
## Mission-end screen, opened by view/main.gd when the battle reports game over.
## Reads: Playtest.summary() (outcome, turns, each soldier's fate, aliens killed, and MissionResult
##   totals when the battle provides them).
## Writes: Playtest.next_seed and a scene reload ("play again"), or opens the feedback panel, or quits.
## Does NOT touch: battle state, the log, or the tactical view's nodes.

const UiStyle = preload("res://view/ui_style.gd")


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var s: Dictionary = Playtest.summary()
	var won: bool = s.get("outcome", "") == "victory"
	var evacuated: bool = s.get("outcome", "") == "evacuated"
	var root := UiStyle.backdrop(self)
	var box := UiStyle.panel(root, 620)
	box.add_child(UiStyle.title("AREA SECURE" if won else ("EVACUATED" if evacuated else "SQUAD LOST"),
		UiStyle.C_GOOD if won else (UiStyle.C_TEXT if evacuated else UiStyle.C_BAD)))
	var secs: int = int(s.get("seconds", 0))
	box.add_child(UiStyle.body("Operation Hollow Lantern · map %d · %d turns · %d:%02d played" % [s.get("seed", 0), s.get("turns", 0), secs / 60, secs % 60], true))
	box.add_child(HSeparator.new())

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	box.add_child(grid)
	for sol in s.get("soldiers", []):
		grid.add_child(_cell(sol["name"], UiStyle.C_TEXT))
		grid.add_child(_cell(sol["role"], UiStyle.C_DIM))
		if sol.get("extracted", false):
			grid.add_child(_cell("extracted · %d/%d hp" % [sol["hp"], sol["max_hp"]], UiStyle.C_GOOD))
		elif sol.get("left_behind", false):
			grid.add_child(_cell("CAPTURED (left behind)", UiStyle.C_BAD))
		elif sol["alive"]:
			grid.add_child(_cell("alive · %d/%d hp" % [sol["hp"], sol["max_hp"]], UiStyle.C_GOOD))
		else:
			grid.add_child(_cell("KIA", UiStyle.C_BAD))

	var killed: Dictionary = s.get("aliens_killed", {})
	var parts: Array = []
	for kind in killed:
		parts.append("%d %s%s" % [killed[kind], kind.capitalize(), "s" if killed[kind] > 1 else ""])
	box.add_child(HSeparator.new())
	box.add_child(UiStyle.body("Hostiles killed: " + (", ".join(parts) if not parts.is_empty() else "none"), true))
	if s.has("mission_result"):
		var shots := 0
		var hits := 0
		for r in s["mission_result"].get("soldiers", []):
			shots += int(r.get("shots", 0))
			hits += int(r.get("hits", 0))
		if shots > 0:
			box.add_child(UiStyle.body("Squad fire: %d hits from %d shots (%d%%)" % [hits, shots, roundi(100.0 * hits / shots)]))

	box.add_child(UiStyle.body("This mission's replay is saved. Press \"Send feedback\" to answer three quick questions; it makes one file to send back."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var again := UiStyle.button(row, "Play again (new map)")
	again.pressed.connect(_play_again)
	var fb := UiStyle.button(row, "Send feedback…")
	fb.pressed.connect(func(): Playtest.open_feedback("after the mission (%s)" % s.get("outcome", "")))
	var quit := UiStyle.button(row, "Quit")
	quit.pressed.connect(func(): get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit())
	again.grab_focus.call_deferred()


func _cell(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", color)
	return l


func _play_again() -> void:
	Playtest.next_seed = randi_range(1, 999999)
	get_tree().reload_current_scene()
