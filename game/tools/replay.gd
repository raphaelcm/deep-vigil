extends SceneTree
## Replays a playtest log headless and reports whether it reproduces.
## Run:  Godot --headless --path game --script res://tools/replay.gd -- <log.dvlog | report.zip> [--upto=N | --mark=K]
##   (no option)  replay everything; check each regenerated alien command and the final state digest
##   --upto=N     stop after N recorded commands and print the battle as it was
##   --mark=K     stop at the K-th moment the player flagged (F8), counting from 1
## Exit code 0 when the replay reproduces the log, 1 when it diverges or cannot be read.
## Reads: a log file, or the replay inside a report zip. Writes: stdout only. Does NOT touch: any file.

const Replay = preload("res://sim/replay.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("usage: --script res://tools/replay.gd -- <log.dvlog | report.zip> [--upto=N | --mark=K]")
		quit(1)
		return
	var log := _load(args[0])
	var upto := -1
	for a in args.slice(1):
		if a.begins_with("--upto="):
			upto = int(a.substr(7))
		elif a.begins_with("--mark="):
			var k := int(a.substr(7)) - 1
			if k < 0 or k >= log["marks"].size():
				print("the log has %d marked moments" % log["marks"].size())
				quit(1)
				return
			upto = int(log["marks"][k]["at"])
			print("mark %d: %s" % [k + 1, log["marks"][k].get("note", "")])
	for e in log["errors"]:
		print("warning: ", e)
	var h: Dictionary = log["header"]
	print("log: seed %s, build %s, %d commands, %s" % [h.get("seed", "?"), str(h.get("build", {}).get("commit", "?")),
		log["commands"].size(), "ended: %s" % log["end"].get("reason", "") if not log["end"].is_empty() else "NO END RECORD (crashed or killed)"])
	if str(h.get("build", {}).get("commit", "")) not in ["", "dev"]:
		print("note: replays only reproduce on the rules of that build; check out commit %s if this diverges" % h["build"]["commit"])
	if upto >= 0:
		var r: Dictionary = Replay.play(log, upto)
		print("stopped after %d recorded commands%s" % [r["applied"], "" if r["error"] == "" else " — " + r["error"]])
		print(Replay.describe(r["battle"]))
		quit(0 if r["error"] == "" else 1)
		return
	var v: Dictionary = Replay.verify(log)
	print(Replay.describe(v["battle"]))
	if v["ok"]:
		print("REPRODUCED: %d commands, final state %s%s" % [v["battle"].command_log.size(), v["digest"],
			" (matches the recorded end state)" if v["expected"] != "" else " (log has no end state to compare)"])
		quit(0)
	else:
		print("DIVERGED%s: %s" % ["" if v["diverged_at"] < 0 else " at command %d" % v["diverged_at"], v["error"]])
		quit(1)


func _load(path: String) -> Dictionary:
	if path.ends_with(".zip"):
		var zip := ZIPReader.new()
		if zip.open(path) == OK:
			for f in zip.get_files():
				if f.begins_with("replay/") and f.ends_with(".dvlog"):
					return Replay.parse(zip.read_file(f).get_string_from_utf8())
		return {"header": {}, "commands": [], "end": {}, "marks": [], "errors": ["no replay in %s" % path]}
	return Replay.load_file(path)
