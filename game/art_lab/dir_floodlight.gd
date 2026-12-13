extends "res://art_lab/lab_base.gd"
## Direction A, "Floodlight": dark, flat-coloured low-poly. Lighting does the work:
## sodium lamps, the soldier's helmet torch, the aliens' own bioluminescence, low mist.
## Reads/Writes/Does NOT touch: as lab_base.gd.

const HAZARD := preload("res://art_lab/shaders/hazard.gdshader")
const MIST := preload("res://art_lab/shaders/mist.gdshader")

var _cache := {}


func direction_name() -> String:
	return "A_floodlight"


func _std(c: Color, rough := 0.85, metal := 0.0, emit := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = e
	return m


func material_for(role: String, vis: int) -> Material:
	var key := "%s/%d" % [role, vis]
	if _cache.has(key):
		return _cache[key]
	var m: Material
	var mem := vis == Section.REMEMBERED
	match role:
		"floor": m = _std(Color(0.15, 0.16, 0.14))
		"floor_alt": m = _std(Color(0.18, 0.185, 0.16))
		"wall": m = _std(Color(0.31, 0.32, 0.30))
		"wall_trim", "container_rib": m = _std(Color(0.2, 0.22, 0.24), 0.45, 0.6)
		"low": m = _std(Color(0.34, 0.35, 0.27))
		"crate": m = _std(Color(0.30, 0.34, 0.17))
		"container": m = _std(Color(0.19, 0.25, 0.19), 0.6, 0.3)
		"barrel": m = _std(Color(0.55, 0.40, 0.08), 0.6, 0.2)
		"hazard", "warning_plate":
			var s := ShaderMaterial.new()
			s.shader = HAZARD
			s.set_shader_parameter("dim", 0.3 if mem else 1.0)
			m = s
		"lamp_glow": m = _std(Color(1, 0.6, 0.2), 0.5, 0.0, Color(1.0, 0.5, 0.12), 6.0)
		"lamp_dead": m = _std(Color(0.1, 0.05, 0.04), 0.5, 0.0, Color(0.8, 0.08, 0.04), 1.5)
		"soldier_armor": m = _std(Color(0.36, 0.42, 0.2), 0.55, 0.1)
		"soldier_cloth": m = _std(Color(0.13, 0.14, 0.12))
		"soldier_visor": m = _std(Color(1, 0.6, 0.2), 0.3, 0.0, Color(1.0, 0.55, 0.15), 3.0)
		"soldier_gun": m = _std(Color(0.12, 0.13, 0.14), 0.4, 0.7)
		"soldier_tag": m = _std(Color(0.4, 1, 0.4), 0.5, 0.0, Color(0.4, 1.0, 0.4), 2.5)
		"alien_skin":
			var a := _std(Color(0.025, 0.022, 0.03), 0.12, 0.35)
			a.clearcoat_enabled = true
			a.clearcoat = 1.0
			a.clearcoat_roughness = 0.1
			a.rim_enabled = true
			a.rim = 1.0
			a.rim_tint = 0.3
			m = a
		"whisper_glow": m = _std(Color(0.2, 0.9, 1), 0.3, 0.0, Color(0.25, 0.9, 1.0), 5.0)
		"rattler_glow": m = _std(Color(0.7, 0.3, 1), 0.3, 0.0, Color(0.65, 0.28, 1.0), 5.0)
		_: m = _std(Color.MAGENTA)
	if mem and m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		var c := sm.albedo_color
		var g := c.get_luminance()
		sm.albedo_color = Color(g, g, g).lerp(c, 0.3) * 0.45
		sm.emission_enabled = false
	_cache[key] = m
	return m


func floor_for(x: int, z: int, vis: int, off: Vector3) -> void:
	if vis == Section.UNEXPLORED:
		return
	var role := "floor" if (x + z) % 2 == 0 else "floor_alt"
	if Vector2i(x, z) in Section.HAZARD_TILES:
		role = "hazard"
	part(world, box(Vector3(0.97, 0.1, 0.97)), Vector3(x, -0.05, z) + off, Vector3.ZERO, role, vis)


func setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.01, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.36, 0.48)
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	# Cold fill through a broken roof: keeps what the squad can see readable in the dark.
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-62, -30, 0)
	moon.light_color = Color(0.45, 0.55, 0.78)
	moon.light_energy = 0.32
	moon.shadow_enabled = true
	world.add_child(moon)


func add_lights(off: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = Section.LAMP + off + Vector3(0, -0.15, 0.35)
	lamp.light_color = Color(1.0, 0.55, 0.18)
	lamp.light_energy = 3.2
	lamp.omni_range = 6.5
	lamp.shadow_enabled = true
	world.add_child(lamp)
	var emergency := OmniLight3D.new()
	emergency.position = Section.DEAD_LAMP + off + Vector3(0, -0.2, 0.4)
	emergency.light_color = Color(0.9, 0.12, 0.06)
	emergency.light_energy = 0.9
	emergency.omni_range = 3.0
	world.add_child(emergency)
	# The soldier's helmet torch: the cone is literally what they can see.
	var s := Vector3(Section.SOLDIER.x, 0, Section.SOLDIER.y) + off
	var f := Vector3(Section.SOLDIER_FACING.x, 0, Section.SOLDIER_FACING.y).normalized()
	var torch := SpotLight3D.new()
	world.add_child(torch)
	torch.position = s + Vector3(0, 1.2, 0) + f * 0.3
	torch.look_at(Vector3(Section.WHISPERER.x - 1.2, 0.0, Section.WHISPERER.y + 0.6) + off, Vector3.UP)
	torch.light_color = Color(0.85, 0.93, 1.0)
	torch.light_energy = 7.0
	torch.spot_range = 12.0
	torch.spot_angle = 28.0
	torch.spot_attenuation = 0.8
	torch.shadow_enabled = true
	# Suit lamp: your own soldiers are always lit, whatever the darkness does.
	var suit := OmniLight3D.new()
	suit.position = s + Vector3(-0.3, 1.7, 0.5)
	suit.light_color = Color(1.0, 0.85, 0.6)
	suit.light_energy = 1.4
	suit.omni_range = 2.4
	world.add_child(suit)
	# Bioluminescence: the aliens light themselves, which is how you see them in the dark.
	var w := OmniLight3D.new()
	w.position = Vector3(Section.WHISPERER.x, 1.0, Section.WHISPERER.y) + off
	w.light_color = Color(0.25, 0.9, 1.0)
	w.light_energy = 1.6
	w.omni_range = 2.2
	world.add_child(w)
	var r := OmniLight3D.new()
	r.position = Vector3(Section.RATTLER.x, 0.8, Section.RATTLER.y) + off
	r.light_color = Color(0.65, 0.28, 1.0)
	r.light_energy = 1.2
	r.omni_range = 1.8
	world.add_child(r)
	# Ground mist, two drifting sheets.
	for h in [0.12, 0.42]:
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(Section.W + 2, Section.H + 2)
		q.mesh = pm
		q.position = Vector3(Section.W / 2.0 - 0.5, h, Section.H / 2.0 - 0.5) + off
		var sm := ShaderMaterial.new()
		sm.shader = MIST
		sm.set_shader_parameter("strength", 0.32 if h < 0.2 else 0.18)
		sm.set_shader_parameter("scale", 0.45 if h < 0.2 else 0.28)
		q.material_override = sm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(q)
