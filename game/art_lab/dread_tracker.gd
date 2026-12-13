extends Node
## Mockups: the hidden-movement screen in the simple tracker style (docs/ART_DIRECTION.md, decision).
## Plays the real alien turn of a seed, and when the hidden-movement screen comes up, replaces it with
## one of three tracker variants and saves a still. Original design: no film-prop layout or labels.
## Reads: the running view's state (battle, camera, hidden_since). Writes: its own CanvasLayer, the
## view's hidden_layer visibility, a PNG. Does NOT touch sim state or any game code.
##
## Run: Godot --path game res://art_lab/dread_tracker.tscn -- --seed=3 --variant=A --out=/abs/a.png
##   A  full-screen tracker: the board is gone; a single-colour scope centred on the squad
##   B  handheld inset: the board stays, darkened; a small scope in the corner
##   C  sweep on the floor: the scope's arcs and wedge are painted on the darkened board itself

const INK := Color(0.62, 1.0, 0.72)   # the one colour of the display
const RANGE_TILES := 24.0             # outer arc: most of a 30x30 map
var sweep_deg := 300.0                # where the wedge is in this still: just past the nearest contact

var main: Node3D
var variant := "A"
var blips: Array = []                 # [{at: Vector3, age: float 0..1}]
var centre := Vector3.ZERO            # squad centre on the ground
var nearest_m := 0


func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--variant="):
			variant = a.substr(10)
		elif a.begins_with("--out="):
			out = a.substr(6)
	main = load("res://view/main.tscn").instantiate()
	add_child(main)
	main.scripted = true
	await get_tree().create_timer(0.6).timeout
	main._do(main.battle.end_turn())
	while main.hidden_since < 0.0:
		await get_tree().process_frame
	_gather()
	main.hidden_layer.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, {"A": 1.0, "B": 0.72, "C": 0.6}[variant])
	layer.add_child(dim)
	var scope := Scope.new()
	scope.owner_lab = self
	scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(scope)
	if variant == "C":
		main._set_zoom(30.0)
		main.focus_on(Vector2i(int(centre.x), int(centre.z)), true)
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("tracker mockup saved: ", out)
	get_tree().quit()


## What the scope shows: aliens out of sight, at their positions jittered by up to a tile
## (a tracker senses movement, not exact positions), each at a different age since its ping.
func _gather() -> void:
	var b = main.battle
	var squad: Array = b.living(0)
	for s in squad:
		centre += main._tile_pos(s.pos)
	centre /= maxf(1, squad.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var best := 1e9
	for a in b.living(1):
		if b.vigil_visible.has(a.pos):
			continue
		var p: Vector3 = main._tile_pos(a.pos) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
		blips.append({"at": p, "age": rng.randf_range(0.35, 0.8)})
		if p.distance_to(centre) < best:
			best = p.distance_to(centre)
			# The sweep has just passed the nearest contact: it is the freshest ping.
			blips[-1]["age"] = 0.0
			sweep_deg = rad_to_deg(to_scope(p).angle()) + 14.0
	nearest_m = int(round(best * 2.0)) if best < 1e8 else 0  # 1 tile = 2 m


## Ground offset from the squad centre to scope coordinates (up on the scope = up on the screen).
func to_scope(p: Vector3) -> Vector2:
	var d := p - centre
	var r: Vector3 = main.cam.global_basis.x
	var f: Vector3 = -main.cam.global_basis.z
	f.y = 0.0
	f = f.normalized()
	r.y = 0.0
	r = r.normalized()
	return Vector2(d.dot(r), -d.dot(f))


class Scope extends Control:
	var owner_lab

	func _draw() -> void:
		var lab = owner_lab
		var vs := get_viewport_rect().size
		match lab.variant:
			"A":
				_scope(Vector2(vs.x / 2.0, vs.y / 2.0 - 10), minf(vs.x, vs.y) * 0.34, true)
			"B":
				_scope(Vector2(vs.x - 230, vs.y - 250), 190.0, false)
				_label(Vector2(vs.x / 2.0, 120), "HIDDEN MOVEMENT", 34, 0.75)
			"C":
				_floor_scope()

	## A round scope: range arcs, the sweep wedge with its fading tail, soft blips, the big number.
	func _scope(c: Vector2, radius: float, big: bool) -> void:
		var lab = owner_lab
		var k: float = radius / lab.RANGE_TILES
		draw_circle(c, radius + 14, Color(0.02, 0.05, 0.03, 0.92))
		for i in range(1, 4):
			draw_arc(c, radius * i / 3.0, 0, TAU, 96, Color(lab.INK, 0.22 if i < 3 else 0.45), 1.5 if i < 3 else 2.5, true)
		for a in range(0, 360, 30):  # faint bearing ticks on the outer arc
			var u := Vector2.from_angle(deg_to_rad(a))
			draw_line(c + u * (radius - 8), c + u * radius, Color(lab.INK, 0.35), 1.5)
		_wedge(c, radius)
		for b in lab.blips:
			var p: Vector2 = c + lab.to_scope(b["at"]) * k
			if p.distance_to(c) <= radius:
				_blip(p, (26.0 if big else 15.0), 1.0 - b["age"])
		draw_circle(c, 4.0, lab.INK)  # the carrier: the squad
		var n: String = ("%02d" % lab.nearest_m) if lab.nearest_m > 0 else "--"
		if big:
			_label(c + Vector2(0, radius + 84), n, 80, 1.0)
			_label(c + Vector2(0, radius + 112), "METRES TO NEAREST MOVEMENT", 16, 0.6)
			_label(Vector2(c.x, 60), "HIDDEN MOVEMENT", 30, 0.7)
		else:
			_label(c + Vector2(radius * 0.62, radius * 0.95), n, 54, 1.0)
			_label(c + Vector2(radius * 0.62, radius * 0.95 + 24), "m", 16, 0.6)

	func _wedge(c: Vector2, radius: float) -> void:
		var lab = owner_lab
		var head: float = deg_to_rad(lab.sweep_deg)
		var tail := deg_to_rad(70.0)
		var slices := 28
		for i in slices:
			var a0 := head - tail * float(i) / slices
			var a1 := head - tail * float(i + 1) / slices
			var alpha := 0.32 * pow(1.0 - float(i) / slices, 2.0)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a0) * radius, c + Vector2.from_angle(a1) * radius]), Color(lab.INK, alpha))
		draw_line(c, c + Vector2.from_angle(head) * radius, Color(lab.INK, 0.9), 2.0, true)

	## A soft, blurred blip; fresher pings are brighter and tighter.
	func _blip(p: Vector2, r: float, fresh: float) -> void:
		var lab = owner_lab
		for i in range(10, 0, -1):
			var t := float(i) / 10.0
			draw_circle(p, r * t * (1.6 - 0.6 * fresh), Color(lab.INK, 0.11 * fresh * (1.0 - t * 0.7)))
		draw_circle(p, r * 0.22, Color(lab.INK, 0.85 * fresh))

	func _label(at: Vector2, text: String, size: int, alpha: float) -> void:
		var lab = owner_lab
		var f := ThemeDB.fallback_font
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string(f, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(lab.INK, alpha))

	## Variant C: the arcs and the wedge projected onto the floor around the squad.
	func _floor_scope() -> void:
		var lab = owner_lab
		var cam: Camera3D = lab.main.cam
		var c := cam.unproject_position(lab.centre)
		for i in range(1, 4):
			var pts := PackedVector2Array()
			for a in range(0, 361, 6):
				var w: Vector3 = lab.centre + Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a))) * lab.RANGE_TILES * i / 3.0
				pts.append(cam.unproject_position(w))
			draw_polyline(pts, Color(lab.INK, 0.25 if i < 3 else 0.5), 1.5 if i < 3 else 2.5, true)
		# On the floor, angles are world angles: turn the scope angle back into the world.
		var head: float = _world_angle(deg_to_rad(lab.sweep_deg))
		var slices := 28
		for i in slices:
			var a0 := head - deg_to_rad(70.0) * float(i) / slices
			var a1 := head - deg_to_rad(70.0) * float(i + 1) / slices
			var p0 := cam.unproject_position(lab.centre + Vector3(cos(a0), 0, sin(a0)) * lab.RANGE_TILES)
			var p1 := cam.unproject_position(lab.centre + Vector3(cos(a1), 0, sin(a1)) * lab.RANGE_TILES)
			draw_colored_polygon(PackedVector2Array([c, p0, p1]), Color(lab.INK, 0.28 * pow(1.0 - float(i) / slices, 2.0)))
		for b in lab.blips:
			_blip(cam.unproject_position(b["at"]), 26.0, 1.0 - b["age"])
		draw_circle(c, 5.0, lab.INK)
		var n: String = ("%02d m" % lab.nearest_m) if lab.nearest_m > 0 else "--"
		_label(c + Vector2(0, -60), n, 64, 1.0)
		var vs := get_viewport_rect().size
		_label(Vector2(vs.x / 2.0, 120), "HIDDEN MOVEMENT", 34, 0.75)

	## Scope angle (screen-up based) to the world angle on the ground, for variant C.
	func _world_angle(scope_angle: float) -> float:
		var lab = owner_lab
		var v := Vector2.from_angle(scope_angle)
		var r: Vector3 = lab.main.cam.global_basis.x
		var f: Vector3 = -lab.main.cam.global_basis.z
		r.y = 0.0
		f.y = 0.0
		var w := r.normalized() * v.x - f.normalized() * v.y
		return atan2(w.z, w.x)
