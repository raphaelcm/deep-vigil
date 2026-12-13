extends Node3D
## Shared builder for the art-direction lab. Each direction extends this and only changes
## materials, lights, environment and post-processing: the geometry is identical, so the
## comparison is about style, not about who modelled more.
## Reads: section.gd (layout data) and command-line user args. Writes: its own nodes, a PNG
## when asked (--shot), benchmark numbers on stdout (--bench). Does NOT touch the game's sim or view.
##
## User args (after --):
##   --shot=/path.png   save a screenshot and quit
##   --zoom=N           orthographic camera size (default 11; the game's default is 20)
##   --bench=N          render N frames with vsync off, print frame times, quit
##   --full             tile the section to 28x30 (game map size) for the benchmark

const Section = preload("res://art_lab/section.gd")

var zoom := 11.0
var yaw := 45.0
var full := false
var world: Node3D        # parent of all 3D content (a SubViewport's child in some directions)
var cam: Camera3D
var soldier_nodes: Array = []
var copies: Array = [Vector3.ZERO]
var unit_kind := ""   # set while a unit is being built, so materials can tell aliens apart


# ------------------------------------------------------------------ overridable by directions

func direction_name() -> String:
	return "base"

func world_parent() -> Node:
	return self

func setup_environment() -> void:
	pass

func material_for(_role: String, _vis: int) -> Material:
	return StandardMaterial3D.new()

## Called for every mesh part after it is created (outlines, edge lines, extra lights...).
func decorate(_mi: MeshInstance3D, _role: String, _vis: int) -> void:
	pass

## Called once per copy of the section, with the copy's world offset.
func add_lights(_offset: Vector3) -> void:
	pass

func floor_for(_x: int, _z: int, _vis: int, _offset: Vector3) -> void:
	pass

func post_build() -> void:
	pass


# ------------------------------------------------------------------ lifecycle

func _ready() -> void:
	var shot := ""
	var bench := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--zoom="):
			zoom = a.substr(7).to_float()
		elif a.begins_with("--yaw="):
			yaw = a.substr(6).to_float()
		elif a.begins_with("--bench="):
			bench = a.substr(8).to_int()
		elif a == "--full":
			full = true
	if full:
		copies = []
		for dz in range(3):
			for dx in range(2):
				copies.append(Vector3(dx * Section.W, 0, dz * Section.H))
	world = Node3D.new()
	world.name = "World"
	world_parent().add_child(world)
	setup_environment()
	for off in copies:
		_build_section(off)
		add_lights(off)
	_build_camera()
	post_build()
	if shot != "":
		_screenshot(shot)
	elif bench > 0:
		_bench(bench)


func _build_camera() -> void:
	var pivot := Node3D.new()
	var span := Vector3(Section.W, 0, Section.H)
	if full:
		span = Vector3(Section.W * 2, 0, Section.H * 3)
	pivot.position = Vector3(span.x / 2.0 - 0.5, 0, span.z / 2.0 - 0.2)
	pivot.rotation_degrees = Vector3(0, yaw, 0)
	world.add_child(pivot)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.near = 0.1
	cam.far = 200.0
	cam.position = Vector3(0, 30, 30)
	cam.rotation_degrees = Vector3(-45, 0, 0)
	pivot.add_child(cam)
	cam.current = true


func _screenshot(path: String) -> void:
	for i in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if path.ends_with(".jpg"):
		img.save_jpg(path, 0.88)
	else:
		img.save_png(path)
	print("art_lab: saved ", path, " ", img.get_size())
	get_tree().quit()


func _bench(frames: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if self.has_method("bench_viewports"):
		for r in self.call("bench_viewports"):
			RenderingServer.viewport_set_measure_render_time(r, true)
	for i in range(30):  # warm up: shader compiles, shadow atlas
		await get_tree().process_frame
	var times: Array[float] = []
	var gpu := 0.0
	var cpu := 0.0
	var t := Time.get_ticks_usec()
	var pivot := cam.get_parent() as Node3D
	for i in range(frames):
		pivot.rotation_degrees.y = yaw + sin(i * 0.05) * 6.0  # keep the GPU honest: the view changes
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - t) / 1000.0)
		t = now
		var rids: Array = [vp]
		if self.has_method("bench_viewports"):
			rids.append_array(self.call("bench_viewports"))
		for r in rids:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(r)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(r)
	times.sort()
	var avg := 0.0
	for v in times:
		avg += v
	avg /= times.size()
	var p95: float = times[int(times.size() * 0.95)]
	var out := {
		"direction": direction_name(),
		"full_map": full,
		"viewport": str(get_viewport().get_visible_rect().size),
		"window_px": str(DisplayServer.window_get_size()),
		"frames": frames,
		"avg_ms": snappedf(avg, 0.01),
		"p95_ms": snappedf(p95, 0.01),
		"avg_fps_wall": snappedf(1000.0 / avg, 0.1),
		"gpu_ms": snappedf(gpu / frames, 0.01),
		"render_cpu_ms": snappedf(cpu / frames, 0.01),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"static_mem_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
	}
	print("ART_BENCH ", JSON.stringify(out))
	get_tree().quit()


# ------------------------------------------------------------------ building the section

func _build_section(off: Vector3) -> void:
	for z in range(Section.H):
		for x in range(Section.W):
			var v := Section.vis(x, z)
			floor_for(x, z, v, off)
	for w in Section.WALLS:
		var v := Section.wall_vis(w)
		if v == Section.UNEXPLORED:
			continue
		_wall(w, v, off)
	for o in Section.OBJECTS:
		var v := Section.vis(o[1], o[2])
		if v == Section.UNEXPLORED:
			continue
		_object(o[0], Vector3(o[1], 0, o[2]) + off, v)
	_lamp(Section.LAMP + off, true)
	_lamp(Section.DEAD_LAMP + off, false)
	unit_kind = "soldier"
	var s := _soldier(Vector3(Section.SOLDIER.x, 0, Section.SOLDIER.y) + off, Section.SOLDIER_FACING)
	soldier_nodes.append(s)
	unit_kind = "whisperer"
	_whisperer(Vector3(Section.WHISPERER.x, 0, Section.WHISPERER.y) + off)
	unit_kind = "rattler"
	_rattler(Vector3(Section.RATTLER.x, 0, Section.RATTLER.y) + off)
	unit_kind = ""


func part(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, role: String, vis: int, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = material_for(role, vis)
	parent.add_child(mi)
	decorate(mi, role, vis)
	return mi


func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func ball(r: float, seg := 8, rings := 5) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


func cyl(r_top: float, r_bot: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


## A limb (cylinder) from a to b, in the parent's space.
func limb(parent: Node3D, a: Vector3, b: Vector3, r: float, role: String, vis: int, r_end := -1.0) -> MeshInstance3D:
	var d := b - a
	var mi := part(parent, cyl(r if r_end < 0 else r_end, r, d.length(), 5), (a + b) * 0.5, Vector3.ZERO, role, vis)
	mi.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	return mi


func _wall(w: Array, v: int, off: Vector3) -> void:
	var full_h: bool = w[3] == "full"
	var h := 1.6 if full_h else 0.6
	var n: bool = w[2] == "n"
	var pos := Vector3(w[0], h / 2.0, w[1] - 0.5) if n else Vector3(w[0] - 0.5, h / 2.0, w[1])
	pos += off
	var size := Vector3(1.0, h, 0.16) if n else Vector3(0.16, h, 1.0)
	var root := Node3D.new()
	world.add_child(root)
	if full_h:
		part(root, box(size), pos, Vector3.ZERO, "wall", v)
		var trim := Vector3(1.0, 0.1, 0.24) if n else Vector3(0.24, 0.1, 1.0)
		part(root, box(trim), pos + Vector3(0, h / 2.0, 0), Vector3.ZERO, "wall_trim", v)
		part(root, box(trim * Vector3(1, 1.6, 1)), pos + Vector3(0, -h / 2.0 + 0.08, 0), Vector3.ZERO, "wall_trim", v)
	else:
		part(root, box(size * Vector3(1, 1, 1.2) if n else size * Vector3(1.2, 1, 1)), pos, Vector3.ZERO, "low", v)
		var cap := Vector3(1.0, 0.07, 0.24) if n else Vector3(0.24, 0.07, 1.0)
		part(root, box(cap), pos + Vector3(0, h / 2.0, 0), Vector3.ZERO, "hazard", v)


func _object(kind: String, p: Vector3, v: int) -> void:
	var root := Node3D.new()
	world.add_child(root)
	match kind:
		"crate":
			part(root, box(Vector3(0.74, 0.62, 0.74)), p + Vector3(0, 0.31, 0), Vector3(0, 8, 0), "crate", v)
			part(root, box(Vector3(0.78, 0.08, 0.78)), p + Vector3(0, 0.6, 0), Vector3(0, 8, 0), "wall_trim", v)
			part(root, box(Vector3(0.78, 0.08, 0.78)), p + Vector3(0, 0.05, 0), Vector3(0, 8, 0), "wall_trim", v)
		"container":
			var c := p + Vector3(0.5, 0, 0)
			part(root, box(Vector3(1.9, 1.4, 0.92)), c + Vector3(0, 0.7, 0), Vector3.ZERO, "container", v)
			for i in range(7):
				part(root, box(Vector3(0.06, 1.36, 0.98)), c + Vector3(-0.85 + i * 0.283, 0.7, 0), Vector3.ZERO, "container_rib", v)
			part(root, box(Vector3(0.5, 0.22, 0.02)), c + Vector3(-0.4, 1.05, 0.5), Vector3.ZERO, "warning_plate", v)
		"barrel":
			part(root, cyl(0.26, 0.26, 0.78, 8), p + Vector3(0, 0.39, 0), Vector3.ZERO, "barrel", v)
			part(root, cyl(0.28, 0.28, 0.06, 8), p + Vector3(0, 0.6, 0), Vector3.ZERO, "wall_trim", v)


func _lamp(p: Vector3, lit: bool) -> void:
	var root := Node3D.new()
	world.add_child(root)
	part(root, box(Vector3(0.36, 0.16, 0.14)), p, Vector3.ZERO, "wall_trim", Section.VISIBLE)
	part(root, box(Vector3(0.28, 0.08, 0.1)), p + Vector3(0, -0.1, 0.03), Vector3.ZERO, "lamp_glow" if lit else "lamp_dead", Section.VISIBLE)


## Soldier: chunky armoured marine, ~1.4 tall, facing +z before rotation.
func _soldier(p: Vector3, facing: Vector2) -> Node3D:
	var v := Section.VISIBLE
	var r := Node3D.new()
	r.position = p
	world.add_child(r)
	r.rotation.y = atan2(facing.x, facing.y)
	# crouched behind cover: legs bent
	for sx in [-0.12, 0.12]:
		limb(r, Vector3(sx, 0.02, 0.12 if sx > 0 else -0.1), Vector3(sx, 0.32, 0.02), 0.085, "soldier_cloth", v)
		limb(r, Vector3(sx, 0.32, 0.02), Vector3(sx, 0.55, -0.08), 0.1, "soldier_cloth", v)
		part(r, box(Vector3(0.16, 0.12, 0.26)), Vector3(sx, 0.06, 0.16 if sx > 0 else -0.04), Vector3.ZERO, "soldier_armor", v)
	part(r, box(Vector3(0.46, 0.46, 0.32)), Vector3(0, 0.82, 0), Vector3(12, 0, 0), "soldier_armor", v)
	part(r, box(Vector3(0.38, 0.18, 0.3)), Vector3(0, 0.56, -0.02), Vector3.ZERO, "soldier_cloth", v)
	for sx in [-0.3, 0.3]:
		part(r, box(Vector3(0.2, 0.15, 0.32)), Vector3(sx, 1.0, 0.02), Vector3(0, 0, -12 if sx > 0 else 12), "soldier_armor", v)
		limb(r, Vector3(sx * 0.95, 0.92, 0.04), Vector3(sx * 0.5, 0.78, 0.32), 0.07, "soldier_cloth", v)
	part(r, box(Vector3(0.38, 0.44, 0.2)), Vector3(0, 0.86, -0.27), Vector3(12, 0, 0), "soldier_cloth", v)   # pack
	part(r, box(Vector3(0.1, 0.1, 0.06)), Vector3(0.12, 1.0, -0.39), Vector3.ZERO, "soldier_tag", v)          # pack light
	part(r, ball(0.17, 8, 4), Vector3(0, 1.17, 0.06), Vector3.ZERO, "soldier_armor", v, Vector3(1, 0.9, 1.1))  # helmet
	part(r, box(Vector3(0.24, 0.07, 0.05)), Vector3(0, 1.15, 0.22), Vector3.ZERO, "soldier_visor", v)
	part(r, box(Vector3(0.08, 0.12, 0.78)), Vector3(0.05, 0.86, 0.42), Vector3(-6, 0, 0), "soldier_gun", v)  # rifle
	part(r, box(Vector3(0.06, 0.16, 0.1)), Vector3(0.05, 0.74, 0.3), Vector3.ZERO, "soldier_gun", v)
	return r


## Whisperer: small, hunched, frail, enlarged neural crest glowing cyan (ALIENS §3.1).
func _whisperer(p: Vector3) -> Node3D:
	var v := Section.VISIBLE
	var r := Node3D.new()
	r.position = p
	world.add_child(r)
	r.rotation.y = atan2(-1.0, 0.6)
	part(r, ball(0.26, 8, 5), Vector3(0, 0.62, 0), Vector3(35, 0, 0), "alien_skin", v, Vector3(0.9, 1.35, 0.8))
	part(r, ball(0.14, 8, 5), Vector3(0, 0.86, 0.24), Vector3(20, 0, 0), "alien_skin", v, Vector3(0.9, 0.8, 1.25))
	# crest: a fan of thin fins over the back of the skull
	for i in range(5):
		var ang := -50.0 + i * 25.0
		part(r, box(Vector3(0.025, 0.34 - absf(ang) * 0.002, 0.09)), Vector3(sin(deg_to_rad(ang)) * 0.06, 1.0, 0.12),
			Vector3(-35, 0, ang), "whisper_glow", v)
	# spindly limbs
	for sx in [-1.0, 1.0]:
		limb(r, Vector3(sx * 0.12, 0.45, 0.0), Vector3(sx * 0.2, 0.26, 0.16), 0.035, "alien_skin", v)
		limb(r, Vector3(sx * 0.2, 0.26, 0.16), Vector3(sx * 0.16, 0.0, -0.06), 0.03, "alien_skin", v)
		limb(r, Vector3(sx * 0.16, 0.74, 0.18), Vector3(sx * 0.3, 0.5, 0.34), 0.025, "alien_skin", v)
		limb(r, Vector3(sx * 0.3, 0.5, 0.34), Vector3(sx * 0.26, 0.22, 0.42), 0.02, "alien_skin", v)
	return r


## Rattler: low, long, six-legged chitin hunter with violet Brood spots (Brood Drone).
func _rattler(p: Vector3) -> Node3D:
	var v := Section.VISIBLE
	var r := Node3D.new()
	r.position = p
	world.add_child(r)
	r.rotation.y = atan2(-1.0, -0.15)
	part(r, ball(0.24, 8, 5), Vector3(0, 0.42, 0.28), Vector3(-10, 0, 0), "alien_skin", v, Vector3(1.0, 0.75, 1.3))
	part(r, ball(0.27, 8, 5), Vector3(0, 0.46, -0.12), Vector3.ZERO, "alien_skin", v, Vector3(1.05, 0.8, 1.25))
	part(r, ball(0.2, 8, 5), Vector3(0, 0.52, -0.5), Vector3(20, 0, 0), "alien_skin", v, Vector3(0.9, 0.8, 1.3))
	# head: a wedge with mandibles
	part(r, cyl(0.02, 0.16, 0.42, 5), Vector3(0, 0.38, 0.66), Vector3(80, 0, 0), "alien_skin", v)
	for sx in [-1.0, 1.0]:
		limb(r, Vector3(sx * 0.08, 0.3, 0.8), Vector3(sx * 0.18, 0.2, 0.98), 0.03, "alien_skin", v, 0.005)
	# tail spike, raised
	limb(r, Vector3(0, 0.6, -0.68), Vector3(0, 1.05, -0.95), 0.08, "alien_skin", v, 0.01)
	# six legs, each two segments: out and up, then down to the floor
	for i in range(3):
		var zz := 0.32 - i * 0.36
		for sx in [-1.0, 1.0]:
			var hip := Vector3(sx * 0.2, 0.42, zz)
			var knee := Vector3(sx * 0.52, 0.66, zz + 0.06)
			var foot := Vector3(sx * 0.66, 0.0, zz + 0.14 - i * 0.05)
			limb(r, hip, knee, 0.045, "alien_skin", v)
			limb(r, knee, foot, 0.035, "alien_skin", v, 0.008)
	# bioluminescent spots along the back
	for i in range(4):
		part(r, ball(0.045, 6, 3), Vector3(0, 0.66 - absf(i - 1.5) * 0.02, 0.36 - i * 0.28), Vector3.ZERO, "rattler_glow", v)
		part(r, ball(0.03, 6, 3), Vector3(0.14 if i % 2 == 0 else -0.14, 0.62, 0.22 - i * 0.28), Vector3.ZERO, "rattler_glow", v)
	return r
