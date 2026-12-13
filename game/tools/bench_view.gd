extends Node
## Frame-time benchmark for the real tactical view (view/main.tscn), not a mockup.
## Reads: user args (--seed=N, --bench=N frames). Writes: one VIEW_BENCH JSON line on stdout.
## Does NOT touch: sim state or the view's code; it only moves the camera of the scene it loads.
##
## Run: Godot --path game res://tools/bench_view.tscn -- --seed=3 --bench=600
## Or:  ... -- --seed=3 --look-shot=/abs/out.png [--zoom=N]  to capture the world with nothing selected
##      (no move overlay), for judging the look itself.
## Or:  ... -- --seed=3 --hidden-shot=/abs/out.png  to capture the hidden-movement tracker once it has
##      picked up movement (main's --demo-hidden captures it the moment it comes up, often still empty).
## Half the frames at the default zoom (20) sweeping across the map, half zoomed out (34) so the
## whole map, every light and every wall is on screen.

func _ready() -> void:
	var frames := 600
	var shot := ""
	var hidden_shot := ""
	var zoom := 20.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bench="):
			frames = a.substr(8).to_int()
		elif a.begins_with("--look-shot="):
			shot = a.substr(12)
		elif a.begins_with("--hidden-shot="):
			hidden_shot = a.substr(14)
		elif a.begins_with("--zoom="):
			zoom = a.substr(7).to_float()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	add_child(main)
	main.scripted = true
	if hidden_shot != "":
		await get_tree().create_timer(0.6).timeout
		main._do(main.battle.end_turn())
		while main.hidden_since < 0.0:
			await get_tree().process_frame
		var tracker = main.hidden_label.get_parent()
		var waited := 0.0
		while waited < 10.0 and main.hidden_since >= 0.0:
			if tracker._contacts.values().any(func(c): return c["pinged"] >= 0.0 and Time.get_ticks_msec() / 1000.0 - c["pinged"] < 0.3):
				break
			await get_tree().process_frame
			waited += get_process_delta_time()
		get_viewport().get_texture().get_image().save_png(hidden_shot)
		print("hidden shot saved: ", hidden_shot, " contacts: ", tracker._contacts.size(), " still hidden: ", main.hidden_since >= 0.0)
		get_tree().quit()
		return
	if shot != "":
		await get_tree().create_timer(0.8).timeout
		main.selected = null
		main._set_zoom(zoom)
		main._refresh_all()
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png(shot)
		print("look shot saved: ", shot)
		get_tree().quit()
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for i in range(60):  # warm up: shader compiles, shadow atlas
		await get_tree().process_frame
	var m = main.battle.map
	var times: Array[float] = []
	var gpu := 0.0
	var cpu := 0.0
	var draws := 0.0
	var t := Time.get_ticks_usec()
	for i in range(frames):
		var k := float(i) / frames
		if i < frames / 2:
			main.zoom = 20.0
			var a := k * 2.0 * TAU
			main.cam_pivot.position = Vector3(m.width * (0.5 + 0.3 * cos(a)), 0, m.height * (0.5 + 0.3 * sin(a)))
		else:
			main.zoom = 34.0
			main.cam_pivot.position = Vector3(m.width * 0.5, 0, m.height * 0.5)
		main.cam_yaw = 45.0 + sin(i * 0.05) * 6.0
		main.cam_target_yaw = main.cam_yaw
		main._update_camera()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - t) / 1000.0)
		t = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var half := frames / 2
	var near := times.slice(0, half)
	var far := times.slice(half)
	times.sort()
	var avg := 0.0
	for v in times:
		avg += v
	avg /= times.size()
	print("VIEW_BENCH ", JSON.stringify({
		"seed": main.battle.seed_value,
		"window_px": str(DisplayServer.window_get_size()),
		"frames": frames,
		"avg_fps": snappedf(1000.0 / avg, 0.1),
		"avg_ms": snappedf(avg, 0.01),
		"p95_ms": snappedf(times[int(times.size() * 0.95)], 0.01),
		"avg_ms_zoom20": snappedf(_mean(near), 0.01),
		"avg_ms_whole_map": snappedf(_mean(far), 0.01),
		"max_ms": snappedf(times[-1], 0.01),
		"gpu_ms": snappedf(gpu / frames, 0.01),
		"render_cpu_ms": snappedf(cpu / frames, 0.01),
		"draw_calls": int(draws / frames),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
	}))
	get_tree().quit()


func _mean(a: Array) -> float:
	var sum := 0.0
	for v in a:
		sum += v
	return sum / maxf(1.0, a.size())
