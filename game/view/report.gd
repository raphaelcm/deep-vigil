extends RefCounted
## Builds the one file a playtester sends back.
## Reads: a battle log, a summary (with the player's answers in it), Godot's own log files, and
##   optionally the log of an earlier session that ended without closing (a crash).
## Writes: one zip under the given folder. Returns its absolute path ("" on failure).
## Does NOT touch: the logs themselves, battle state, or the network.

const QUESTIONS := [
	["best", "What was the best moment?"],
	["bored", "When did you get bored?"],
	["confused", "What confused you?"],
	["other", "Anything else? (optional)"],
]


static func build(folder: String, log_path: String, summary: Dictionary, previous_unclosed: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var zip_path := "%s/deep-vigil-report_%s.zip" % [folder, stamp]
	var zip := ZIPPacker.new()
	if zip.open(zip_path) != OK:
		push_error("report: cannot create %s" % zip_path)
		return ""
	_add_text(zip, "feedback.txt", feedback_text(summary))
	_add_text(zip, "summary.json", JSON.stringify(summary, "  "))
	if log_path != "":
		_add_file(zip, "replay/" + log_path.get_file(), log_path)
	if previous_unclosed != "" and previous_unclosed != log_path:
		_add_file(zip, "previous-session-ended-unexpectedly/" + previous_unclosed.get_file(), previous_unclosed)
	# Godot's own log: script errors and engine crash backtraces land here.
	var logs := DirAccess.open("user://logs")
	if logs != null:
		# godot.log is this session; older sessions are rotated to godot<date>.log. Keep the two newest of those.
		var older: Array = Array(logs.get_files()).filter(func(n): return n.ends_with(".log") and n != "godot.log")
		older.sort()
		for n in ["godot.log"] + older.slice(max(0, older.size() - 2)):
			_add_file(zip, "engine-logs/" + n, "user://logs/" + n)
	zip.close()
	return ProjectSettings.globalize_path(zip_path)


static func feedback_text(summary: Dictionary) -> String:
	var fb: Dictionary = summary.get("feedback", {})
	var lines: Array = ["Deep Vigil playtest report", "",
		"Build: %s (%s) on %s" % [summary.get("build", {}).get("version", "?"), summary.get("build", {}).get("commit", "?"), summary.get("build", {}).get("os", "?")],
		"When: %s" % fb.get("context", ""),
		"Mission: seed %s, %s after %s turns" % [summary.get("seed", "?"), summary.get("outcome", "?"), summary.get("turns", "?")], ""]
	for q in QUESTIONS:
		lines.append(q[1])
		lines.append(str(fb.get(q[0], "")).strip_edges() if str(fb.get(q[0], "")).strip_edges() != "" else "(no answer)")
		lines.append("")
	return "\n".join(lines)


static func _add_text(zip: ZIPPacker, name: String, text: String) -> void:
	zip.start_file(name)
	zip.write_file(text.to_utf8_buffer())
	zip.close_file()


static func _add_file(zip: ZIPPacker, name: String, path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	zip.start_file(name)
	zip.write_file(FileAccess.get_file_as_bytes(path))
	zip.close_file()
