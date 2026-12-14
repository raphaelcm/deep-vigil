extends RefCounted
## Replay logs: rebuild a battle from its seed and the commands the player gave.
## Reads: a log (a header Dictionary plus the recorded `battle.command_log`), and the Battle's public API.
## Writes: a fresh Battle, driven by re-issuing the player's commands; plain-text log lines.
## Does NOT touch: files that are not logs, the scene tree, or how commands resolve (that is the Battle's job).
##
## Only Vigil's commands and end_turn are re-issued. Alien commands in the log are not: the AI
## regenerates them from the same seed. Comparing the regenerated log with the recorded one is the
## determinism check; the first mismatch is the point where the replay stopped matching the game.
##
## Log file format (one JSON value per line, so a log cut short by a crash is still readable):
##   line 1:   {"type": "header", "format": 1, "seed": N, "squad": [roster combat records], "build": {...}, ...}
##             ("squad" is the battle's squad input, Battle.squad_records; [] for the default squad;
##              "aliens" is its alien input, Battle.alien_kinds; [] or absent for the default six)
##   then:     {"type": "cmd", "i": index, "cmd": [command encoded]}
##   optional: {"type": "end", "reason": "game_over" | "quit" | "new_battle", "digest": "...", "commands": N}
##   optional: {"type": "mark", "at": index, "note": "..."}   (a moment the player flagged)
## Vector2i values are encoded as {"v2i": [x, y]} because JSON has no vector type.

const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Unit = preload("res://sim/unit.gd")

const FORMAT := 1


# ---------------------------------------------------------------- encoding

static func encode(v):
	if v is Vector2i:
		return {"v2i": [v.x, v.y]}
	if v is Array:
		return v.map(func(x): return encode(x))
	if v is Dictionary:
		var out := {}
		for k in v:
			out[str(k)] = encode(v[k])
		return out
	return v


## JSON turns every number into a float; commands only carry integers (unit ids, coordinates)
## and strings, so integral floats come back as ints.
static func decode(v):
	if v is Dictionary:
		if v.size() == 1 and v.has("v2i"):
			return Vector2i(int(v["v2i"][0]), int(v["v2i"][1]))
		var out := {}
		for k in v:
			out[k] = decode(v[k])
		return out
	if v is Array:
		return v.map(func(x): return decode(x))
	if v is float and v == floorf(v):
		return int(v)
	return v


## The header line for a battle's log: everything Battle.new needs to rebuild it, plus `extra`
## (build stamp, start time) from the caller.
static func header_line(b, extra: Dictionary = {}) -> String:
	var h := {"type": "header", "format": FORMAT, "seed": b.seed_value, "squad": b.squad_records, "aliens": b.alien_kinds}
	h.merge(extra)
	return JSON.stringify(encode(h))


static func cmd_line(index: int, cmd: Array) -> String:
	return JSON.stringify({"type": "cmd", "i": index, "cmd": encode(cmd)})


## Parses log text. Returns {"header", "commands", "end", "marks", "errors"}.
## A missing "end" record means the session stopped without closing the log (a crash or a kill).
static func parse(text: String) -> Dictionary:
	var out := {"header": {}, "commands": [], "end": {}, "marks": [], "errors": []}
	var n := 0
	for line in text.split("\n", false):
		n += 1
		var rec = JSON.parse_string(line)
		if not rec is Dictionary:
			out["errors"].append("line %d is not a JSON object" % n)
			continue
		match rec.get("type", ""):
			"header":
				out["header"] = decode(rec)
			"cmd":
				out["commands"].append(decode(rec["cmd"]))
			"end":
				out["end"] = decode(rec)
			"mark":
				out["marks"].append(decode(rec))
			_:
				out["errors"].append("line %d has unknown type %s" % [n, rec.get("type", "")])
	return out


static func load_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"header": {}, "commands": [], "end": {}, "marks": [], "errors": ["cannot open %s" % path]}
	return parse(f.get_as_text())


# ---------------------------------------------------------------- state digest

## A short fingerprint of everything a replay must reproduce: turn, side, winner, each unit's
## position, health and pips, the map's damage, and the RNG state.
static func digest(b) -> String:
	var parts: Array = [b.turn, b.side, b.winner, b.map.revision, b.rng.state, b.command_log.size()]
	for u in b.units:
		parts.append([u.id, u.pos, u.hp, u.alive, u.pips, u.overwatch, snappedf(u.move_credit, 0.001)])
		if u.extracted:
			parts.append([u.id, "extracted"])  # only when true, so digests of logs without evac are unchanged
	parts.append(b.map.wall_n_hp)
	parts.append(b.map.wall_w_hp)
	parts.append(b.map.obj_hp)
	return str(parts).md5_text().substr(0, 12)


# ---------------------------------------------------------------- replaying

## Whether a recorded command was the player's (re-issue it) or the AI's (it will be regenerated).
static func is_player_command(b, cmd: Array) -> bool:
	if cmd[0] == "end_turn" or cmd[0] == "take_off":
		return true
	return b.units[cmd[1]].side == Unit.Side.VIGIL


## Re-issues one player command through the Battle's public API.
## Returns "" on success, otherwise why it could not be applied.
static func apply(b, cmd: Array) -> String:
	var before: int = b.command_log.size()
	match cmd[0]:
		"move":
			b.move(b.units[cmd[1]], cmd[2])
		"shoot":
			b.shoot(b.units[cmd[1]], b.units[cmd[2]], cmd[3])
		"melee":
			b.shoot(b.units[cmd[1]], b.units[cmd[2]])
		"grenade":
			b.grenade(b.units[cmd[1]], cmd[2])
		"overwatch":
			b.set_overwatch(b.units[cmd[1]])
		"crouch":
			b.crouch(b.units[cmd[1]])
		"take_off":
			b.take_off()
		"end_turn":
			b.end_turn()
		_:
			return "unknown command %s" % str(cmd)
	if b.command_log.size() == before:
		return "the battle refused %s" % str(cmd)
	return ""


## Rebuilds the battle from a parsed log. Stops after `upto` recorded commands (all if -1),
## so a reported moment can be inspected as it was.
## Returns {"battle", "applied": recorded commands consumed, "diverged_at": -1 or the first
## recorded index whose regenerated command differs, "error": "" or why it stopped}.
static func play(log: Dictionary, upto: int = -1) -> Dictionary:
	var b = Battle.new(int(log["header"].get("seed", 1)), true, log["header"].get("squad", []), log["header"].get("aliens", []))
	b.ai_driver = AI.new()
	var rec: Array = log["commands"]
	var stop: int = rec.size() if upto < 0 else mini(upto, rec.size())
	var result := {"battle": b, "applied": 0, "diverged_at": -1, "error": ""}
	var i := 0
	while i < stop:
		var cmd: Array = rec[i]
		if b.command_log.size() > i:
			# The AI already regenerated this one; it must match what was recorded.
			if str(b.command_log[i]) != str(cmd):
				result["diverged_at"] = i
				result["error"] = "recorded %s, replay produced %s" % [str(cmd), str(b.command_log[i])]
				break
			i += 1
			continue
		if not is_player_command(b, cmd):
			result["diverged_at"] = i
			result["error"] = "recorded alien command %s was not regenerated" % str(cmd)
			break
		var err := apply(b, cmd)
		if err != "":
			result["diverged_at"] = i
			result["error"] = err
			break
		i += 1
	result["applied"] = i
	if result["error"] == "" and upto < 0 and b.command_log.size() != rec.size():
		# end_turn ran the alien turn further than the log goes: the log was cut short mid-turn.
		result["error"] = "log ends after %d commands; replay ran to %d (log cut short?)" % [rec.size(), b.command_log.size()]
	return result


## Replays a whole log and checks it against the recorded end state, when the log has one.
## Returns play()'s result plus {"ok": bool, "digest": String, "expected": String}.
static func verify(log: Dictionary) -> Dictionary:
	var r := play(log)
	r["digest"] = digest(r["battle"])
	r["expected"] = str(log["end"].get("digest", ""))
	r["ok"] = r["error"] == "" and (r["expected"] == "" or r["expected"] == r["digest"])
	if r["error"] == "" and not r["ok"]:
		r["error"] = "end state differs: recorded %s, replayed %s" % [r["expected"], r["digest"]]
	return r


## A human-readable account of a battle's state, for reading a replayed moment.
static func describe(b) -> String:
	var lines: Array = ["turn %d, %s to act%s" % [b.turn, "Vigil" if b.side == Unit.Side.VIGIL else "aliens",
		"" if b.winner == -1 else ", over: %s" % b.outcome()]]
	for u in b.units:
		lines.append("  #%d %-28s %s hp %d/%d pips %d%s" % [u.id, u.describe(), str(u.pos), max(u.hp, 0), u.max_hp, u.pips,
			"  EXTRACTED" if u.extracted else ("  LEFT BEHIND (captured)" if u.left_behind else ("" if u.alive else "  DEAD"))])
	return "\n".join(lines)
