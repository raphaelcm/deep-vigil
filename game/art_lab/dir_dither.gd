extends "res://art_lab/dir_floodlight.gd"
## Direction C, "Dither": the same lit low-poly scene, rendered at a third of the resolution
## and forced through a fixed 16-colour palette (SPEC §9 colours) with ordered dithering.
## The output stage, not the models, sets the look: any asset that goes in comes out
## matching, and darkness turns into crawling dither noise.
## Reads/Writes/Does NOT touch: as lab_base.gd.

const DITHER := preload("res://art_lab/shaders/dither.gdshader")
const PIXEL_DIV := 3.0

var sv: SubViewport


func direction_name() -> String:
	return "C_dither"


func world_parent() -> Node:
	var full_size := get_viewport().get_visible_rect().size
	sv = SubViewport.new()
	sv.size = Vector2i(full_size / PIXEL_DIV)
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var layer := CanvasLayer.new()
	var rect := TextureRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.texture = sv.get_texture()
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	var sm := ShaderMaterial.new()
	sm.shader = DITHER
	sm.set_shader_parameter("low_res", sv.get_texture())
	sm.set_shader_parameter("src_size", Vector2(sv.size))
	sm.set_shader_parameter("gamma_lift", 0.8)
	rect.material = sm
	layer.add_child(rect)
	add_child(layer)
	return sv


func material_for(role: String, vis: int) -> Material:
	var m := super.material_for(role, vis)
	# The palette needs clear value steps: push the human side's colours apart a little.
	if m is StandardMaterial3D and vis == Section.VISIBLE and role in ["crate", "low", "wall"]:
		var sm := (m as StandardMaterial3D)
		if not sm.has_meta("c_boost"):  # materials are cached and shared: boost once
			sm.set_meta("c_boost", true)
			sm.albedo_color = sm.albedo_color * 1.35
	return m


func setup_environment() -> void:
	super.setup_environment()
	for c in world.get_children():
		if c is WorldEnvironment:
			var env: Environment = c.environment
			env.ambient_light_energy = 0.5
			env.glow_enabled = false  # bloom clips glows to white, which the palette turns to bone
			env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			env.adjustment_saturation = 1.2
		if c is DirectionalLight3D:
			c.light_energy = 0.45


func add_lights(off: Vector3) -> void:
	super.add_lights(off)
	# No mist: at this resolution the dither does the job, and mist only adds mud.
	for c in world.get_children():
		if c is MeshInstance3D and c.mesh is PlaneMesh:
			c.queue_free()


func bench_viewports() -> Array:
	return [sv.get_viewport_rid()]
