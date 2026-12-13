extends "res://art_lab/lab_base.gd"
## Direction B, "Phosphor": the battlefield is drawn by the tactical console itself.
## Black solids with glowing vector edges (hidden lines removed), outlined silhouettes,
## a tracker grid, scanlines. Colour is meaning only: green = Vigil and terrain,
## cyan / violet = Concord, amber = danger.
## Reads/Writes/Does NOT touch: as lab_base.gd.

const OUTLINE := preload("res://art_lab/shaders/outline.gdshader")
const CRT := preload("res://art_lab/shaders/crt.gdshader")

const GREEN := Color(0.35, 1.0, 0.45)
const SOLDIER_C := Color(0.75, 1.0, 0.7)
const CYAN := Color(0.25, 0.9, 1.0)
const VIOLET := Color(0.7, 0.35, 1.0)
const AMBER := Color(1.0, 0.6, 0.15)

const ARCH := ["wall", "wall_trim", "low", "crate", "container", "barrel", "hazard", "warning_plate"]
const EDGE := 0.022

var _cache := {}


func direction_name() -> String:
	return "B_phosphor"


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var key := "glow/%s/%f" % [c.to_html(), e]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * e
	_cache[key] = m
	return m


func _black(outline_c := Color.BLACK, w := 0.0) -> StandardMaterial3D:
	var key := "black/%s/%f" % [outline_c.to_html(), w]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.0, 0.012, 0.006)
	if w > 0.0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("color", outline_c)
		o.set_shader_parameter("width", w)
		o.set_shader_parameter("energy", 1.8)
		m.next_pass = o
	_cache[key] = m
	return m


func _bright(vis: int) -> float:
	return 1.6 if vis == Section.VISIBLE else 0.35


func material_for(role: String, vis: int) -> Material:
	match role:
		"soldier_armor", "soldier_cloth", "soldier_gun":
			return _black(SOLDIER_C, 0.03)
		"soldier_visor", "soldier_tag":
			return _glow(SOLDIER_C, 2.5)
		"alien_skin":
			return _black(VIOLET if unit_kind == "rattler" else CYAN, 0.03)
		"whisper_glow":
			return _glow(CYAN, 3.0)
		"rattler_glow":
			return _glow(VIOLET, 3.0)
		"lamp_glow":
			return _glow(AMBER, 2.5)
		"lamp_dead":
			return _glow(AMBER, 0.3)
		"container_rib":
			return _black()
	return _black()


## Vector edges on every architectural box: the "hidden-line" wireframe look.
func decorate(mi: MeshInstance3D, role: String, vis: int) -> void:
	if not (role in ARCH) or not (mi.mesh is BoxMesh):
		if role == "barrel":
			_ring_edges(mi, vis)
		return
	var s: Vector3 = (mi.mesh as BoxMesh).size
	var c := GREEN
	var b := _bright(vis)
	if role == "warning_plate":
		c = AMBER  # amber means danger; cover caps stay green
	var m := _glow(c, b)
	var h := s / 2.0
	for sy in [-1, 1]:
		for sz in [-1, 1]:
			_edge(mi, Vector3(s.x + EDGE, EDGE, EDGE), Vector3(0, sy * h.y, sz * h.z), m)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_edge(mi, Vector3(EDGE, s.y + EDGE, EDGE), Vector3(sx * h.x, 0, sz * h.z), m)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			_edge(mi, Vector3(EDGE, EDGE, s.z + EDGE), Vector3(sx * h.x, sy * h.y, 0), m)
	# Half cover gets a cross on its long faces, so it never reads as a full wall.
	if role == "low" or role == "crate":
		var long_x := s.x >= s.z
		var face_len := s.x if long_x else s.z
		var diag := sqrt(face_len * face_len + s.y * s.y)
		var ang := rad_to_deg(atan2(s.y, face_len))
		for side in [-1, 1]:
			for sign in [-1, 1]:
				var e := MeshInstance3D.new()
				e.mesh = box(Vector3(diag, EDGE, EDGE) if long_x else Vector3(EDGE, EDGE, diag))
				e.material_override = _glow(GREEN, b * 0.6)
				if long_x:
					e.position = Vector3(0, 0, side * h.z)
					e.rotation_degrees = Vector3(0, 0, sign * ang)
				else:
					e.position = Vector3(side * h.x, 0, 0)
					e.rotation_degrees = Vector3(sign * ang, 0, 0)
				mi.add_child(e)


func _edge(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var e := MeshInstance3D.new()
	e.mesh = box(size)
	e.position = pos
	e.material_override = m
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(e)


func _ring_edges(mi: MeshInstance3D, vis: int) -> void:
	var c := mi.mesh as CylinderMesh
	if c == null:
		return
	for y in [-c.height / 2.0, c.height / 2.0]:
		var t := TorusMesh.new()
		t.inner_radius = c.top_radius - EDGE / 2.0
		t.outer_radius = c.top_radius + EDGE / 2.0
		t.rings = 16
		t.ring_segments = 3
		var e := MeshInstance3D.new()
		e.mesh = t
		e.position = Vector3(0, y, 0)
		e.material_override = _glow(AMBER, _bright(vis))
		mi.add_child(e)


func floor_for(x: int, z: int, vis: int, off: Vector3) -> void:
	if vis == Section.UNEXPLORED:
		return
	var b := 0.55 if vis == Section.VISIBLE else 0.18
	var c := AMBER if Vector2i(x, z) in Section.HAZARD_TILES else GREEN
	var m := _glow(c, b)
	var p := Vector3(x, 0.005, z) + off
	# corner ticks only: a sparse grid reads as a console, not graph paper
	var t := 0.22
	for cx in [-0.5, 0.5]:
		for cz in [-0.5, 0.5]:
			_edge(world, Vector3(t, 0.01, EDGE * 0.8), p + Vector3(cx - signf(cx) * t / 2.0, 0, cz), m)
			_edge(world, Vector3(EDGE * 0.8, 0.01, t), p + Vector3(cx, 0, cz - signf(cz) * t / 2.0), m)
	if vis == Section.VISIBLE:
		var dot := MeshInstance3D.new()
		dot.mesh = box(Vector3(0.04, 0.01, 0.04))
		dot.position = p
		dot.material_override = _glow(c, 0.4)
		world.add_child(dot)


func setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.018, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 1.2
	env.glow_strength = 1.1
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)


func add_lights(off: Vector3) -> void:
	# Tracker range rings around the soldier: 3, 6, 9 tiles.
	var s := Vector3(Section.SOLDIER.x, 0.01, Section.SOLDIER.y) + off
	for r in [3.0, 6.0, 9.0]:
		var t := TorusMesh.new()
		t.inner_radius = r - 0.012
		t.outer_radius = r + 0.012
		t.rings = 96
		t.ring_segments = 3
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.position = s
		mi.scale = Vector3(1, 0.05, 1)
		mi.material_override = _glow(GREEN, 0.35)
		world.add_child(mi)


func post_build() -> void:
	var layer := CanvasLayer.new()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = CRT
	rect.material = sm
	layer.add_child(rect)
	add_child(layer)
