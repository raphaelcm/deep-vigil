extends Node
## Verification harness: plays a mission in the real game window, through the same view path a
## mouse click takes (main.gd's _do(battle.<command>)), so the recorder, the game-over hook and
## the end screen run exactly as they do for a player. Loaded by Playtest only with `--autoplay`.
## Reads: the running scene's battle (to choose commands). Writes: commands via the view; screenshots.
## Does NOT touch: battle state directly, or anything when --autoplay is absent.
##
## User args (after --):  --autoplay  [--autoplay-shot=/path/end.png]  [--autoplay-turns=N]
##   --autoplay-shot  saves the end screen and the feedback panel (…_feedback.png), then quits.
##   --autoplay-turns stops after N turns and quits through the window-close path (a "quit" log).

const Unit = preload("res://sim/unit.gd")

var shot := ""
var max_turns := 60


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autoplay-shot="):
			shot = arg.substr(16)
		elif arg.begins_with("--autoplay-turns="):
			max_turns = int(arg.substr(17))
	Engine.time_scale = 6.0
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	var view := get_tree().current_scene
	view.scripted = true
	var b = view.battle
	while b.winner == -1 and b.turn <= max_turns:
		for u in b.living(Unit.Side.VIGIL):
			if b.winner != -1:
				break
			var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
			if not targets.is_empty():
				view.selected = u
				await view._do(b.shoot(u, targets[0], "aimed" if u.pips >= 2 else "snap"))
				continue
			var search: Dictionary = b.reachable_for(u, 1)
			var best = u.pos
			for t in search["cost"]:
				if t.y < best.y:
					best = t
			view.selected = u
			await view._do(b.move(u, best))
		if b.winner == -1:
			await view._do(b.end_turn())
	print("autoplay: finished turn %d, winner %d, %d commands, digest %s" % [b.turn, b.winner, b.command_log.size(), Playtest.Replay.digest(b)])
	await get_tree().create_timer(1.5).timeout
	if b.winner == -1:
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		print("autoplay: quit mid-mission, log at ", ProjectSettings.globalize_path(Playtest.log_path))
		get_tree().quit()
		return
	print("autoplay: log at ", ProjectSettings.globalize_path(Playtest.log_path))
	if shot != "":
		Engine.time_scale = 1.0
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(shot)
		print("autoplay: end screen saved to ", shot)
		Playtest.open_feedback("after the mission (autoplay)")
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_feedback.png"))
		var report: String = Playtest.make_report({"context": "autoplay", "best": "(autoplay test)"})
		print("autoplay: report zip at ", report)
		get_tree().quit()
