extends Node3D
## The tactical view's look: direction A, "Floodlight" (docs/ART_DIRECTION.md §3). A dark world
## where light does the work: flat-coloured low-poly, a cold fill over the whole board, sodium wall
## lamps, a suit lamp on every soldier, low mist. Aliens are wet black with a matte role accent: they
## give off no light (creator, 2026-12-13: glowing as a rule makes them too easy to see).
##
## Contract
## - Reads: the TacMap's geometry (size, walls, objects) when building; a unit's id, kind and side
##   when making its body; the squad's fog sets (seen, visible) handed to apply_fog().
## - Writes: nodes under itself, and the nodes it hands back to the view (walls, objects, unit
##   bodies): their meshes, materials, lights and visibility.
## - Does NOT touch: sim state; the camera; the gameplay overlays (move bands, path, rings, labels,
##   tracers, beams: main.gd's, unshaded, so light never changes them); the HUD; event playback and
##   its timing; sound. The view may free a wall or object node this module made (cover destroyed):
##   that is expected, and this module checks such a node before every use. The view reports damage
##   to a wall or object node (show_damage) so cover looks damaged before it gives way.
##
## Readability rules (they win every conflict with mood):
## 1. Fog of war is a material state, never a lighting accident. Visible tiles are lit; remembered
##    tiles ignore every light (flat, cold, dim); unexplored tiles are not drawn.
## 2. Everything the squad can see gets the cold fill, so nothing important is lit only by a lamp.
## 3. Own soldiers always carry light; their lights go out when they die. Aliens carry none: a seen
##    alien is lit by the fill like everything else in sight (rule 2).
## 4. Half cover wears hazard stripes; full cover is tall and trimmed. Height and stripe read in the dark.
## 5. No light implies a rule the game doesn't have: no helmet-torch cones (units have no facing;
##    vision is line of sight, all round).

const TacMap = preload("res://sim/tac_map.gd")
const Unit = preload("res://sim/unit.gd")
const FLOOR_SHADER := preload("res://view/look/fog_floor.gdshader")
const HAZARD_SHADER := preload("res://view/look/hazard.gdshader")
const MIST_SHADER := preload("res://view/look/mist.gdshader")

enum Fog { UNEXPLORED, REMEMBERED, VISIBLE }

const CHUNK := 6  # floor tiles per chunk side: Forward Mobile lights each mesh with at most 8 omni lights
const WALL_H_FULL := 1.6
const WALL_H_HALF := 0.6
const LAMP_SPACING := 7.0
const MEMORY := 0.5  # brightness of remembered props, relative to their colour

const PALETTE := {
	"floor": Color(0.25, 0.26, 0.24),
	"floor_alt": Color(0.28, 0.285, 0.26),
	"wall": Color(0.36, 0.37, 0.35),
	"trim": Color(0.27, 0.29, 0.31),
	"low": Color(0.40, 0.40, 0.31),
	"crate": Color(0.34, 0.38, 0.19),
	"container": Color(0.21, 0.29, 0.21),
	# Materials (sim/tac_map.gd Mat): what a wall is made of should read at a glance.
	"wall_wood": Color(0.36, 0.27, 0.18),
	"wall_brick": Color(0.40, 0.26, 0.22),
	"wall_concrete": Color(0.38, 0.39, 0.38),
	"wall_metal": Color(0.27, 0.31, 0.33),
	"low_wood": Color(0.42, 0.31, 0.19),
	"low_brick": Color(0.44, 0.29, 0.24),
	"low_concrete": Color(0.42, 0.42, 0.38),
	"low_metal": Color(0.30, 0.34, 0.35),
	"glass": Color(0.42, 0.55, 0.60),
	"crate_metal": Color(0.26, 0.31, 0.30),
	"container_wood": Color(0.36, 0.27, 0.18),
	"rubble": Color(0.30, 0.29, 0.27),
	"soldier": Color(0.48, 0.56, 0.27),
	"alien": Color(0.025, 0.022, 0.03),
}
const C_SODIUM := Color(1.0, 0.55, 0.18)
const C_EMERGENCY := Color(0.9, 0.12, 0.06)
const C_SUIT := Color(1.0, 0.85, 0.6)
const C_SQUAD := Color(0.4, 1.0, 0.4)
const C_WHISPER := Color(0.25, 0.9, 1.0)
const C_RATTLER := Color(0.65, 0.28, 1.0)
const C_BULWARK := Color(0.95, 0.45, 0.15)  # matte rust plates

## The view's wall nodes by key ("x,y,n|w"), so a lamp goes out when its wall is destroyed.
## The view hands its own dictionary over; this module only reads it.
var wall_lookup: Dictionary = {}

var map: TacMap
var _mats := {}
var _chunks: Array = []      # [{mm: MultiMesh, tiles: Array[Vector2i]}]
var _fog: PackedByteArray    # Fog state per tile, as last applied
var _props: Array = []       # [{node, parts: [[MeshInstance3D, role]], tiles: [Vector2i], state}]
var _lamps: Array = []       # [{light, fixture, tiles, wall}]
var _bodies := {}            # unit id -> {lights: Array, glows: Array}
var _fog_img: Image
var _fog_tex: ImageTexture


func _ready() -> void:
	_build_environment()


# ---------------------------------------------------------------- environment and light

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.01, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.55)
	env.ambient_light_energy = 0.8
	# Linear at exposure 1: unshaded colours (the move bands, rings, labels, tracers) come out exactly
	# as main.gd picks them. Brightness lives in the lights instead.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Cold fill through a broken roof: everything the squad can see stays readable (rule 2).
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-58, 30, 0)  # from behind the default camera, so the faces it sees are lit
	moon.light_color = Color(0.5, 0.6, 0.82)
	moon.light_energy = 1.2
	moon.shadow_enabled = true
	add_child(moon)


# ---------------------------------------------------------------- materials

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


## Material for a prop role, lit (the squad sees it now) or remembered (rule 1).
func _mat(role: String, remembered := false) -> Material:
	var key := "%s/%s" % [role, remembered]
	if _mats.has(key):
		return _mats[key]
	var m: Material
	if role == "hazard":
		var s := ShaderMaterial.new()
		s.shader = HAZARD_SHADER
		s.set_shader_parameter("remembered", remembered)
		m = s
	elif remembered:
		var c: Color = PALETTE.get(role, Color(0.3, 0.3, 0.3))
		var g := c.get_luminance()
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = Color(g, g, g).lerp(c, 0.3) * Color(0.8, 0.88, 1.0) * MEMORY
		m = mm
	else:
		match role:
			"trim": m = _std(PALETTE["trim"], 0.6, 0.15)  # matte: metal has nothing to reflect here and reads as a hole
			"container": m = _std(PALETTE["container"], 0.6, 0.3)
			_: m = _std(PALETTE.get(role, Color.MAGENTA))
	_mats[key] = m
	return m


# ---------------------------------------------------------------- map

## Floor, mist and wall lamps for the map. Walls and objects come one by one from make_wall/make_obj.
func build_map(m: TacMap) -> void:
	map = m
	_fog.resize(m.width * m.height)
	_build_floor()
	_build_mist()
	_place_lamps()


func _build_floor() -> void:
	var tile := BoxMesh.new()
	tile.size = Vector3(0.97, 0.1, 0.97)
	var fm := ShaderMaterial.new()
	fm.shader = FLOOR_SHADER
	tile.material = fm
	for cy in range(0, map.height, CHUNK):
		for cx in range(0, map.width, CHUNK):
			var tiles: Array[Vector2i] = []
			for y in range(cy, mini(cy + CHUNK, map.height)):
				for x in range(cx, mini(cx + CHUNK, map.width)):
					tiles.append(Vector2i(x, y))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true  # rgb: tile colour, a: fog state (see fog_floor.gdshader)
			mm.mesh = tile
			mm.instance_count = tiles.size()
			for i in tiles.size():
				var t: Vector2i = tiles[i]
				mm.set_instance_transform(i, Transform3D(Basis(), Vector3(t.x + 0.5, -0.05, t.y + 0.5)))
				mm.set_instance_custom_data(i, Color(_floor_colour(t), 0.0))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			add_child(mmi)
			_chunks.append({"mm": mm, "tiles": tiles})


func _floor_colour(t: Vector2i) -> Color:
	var c: Color = PALETTE["floor"] if (t.x + t.y) % 2 == 0 else PALETTE["floor_alt"]
	return c.darkened(_hash01(t) * 0.12)


func _build_mist() -> void:
	_fog_img = Image.create(map.width, map.height, false, Image.FORMAT_L8)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	for sheet in [[0.12, 0.26, 0.45], [0.42, 0.14, 0.28]]:  # height, strength, noise scale
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(map.width, map.height)
		q.mesh = pm
		q.position = Vector3(map.width / 2.0, sheet[0], map.height / 2.0)
		var sm := ShaderMaterial.new()
		sm.shader = MIST_SHADER
		sm.render_priority = -10  # drawn before the move overlay, so it never veils it
		sm.set_shader_parameter("strength", sheet[1])
		sm.set_shader_parameter("scale", sheet[2])
		sm.set_shader_parameter("fog_tex", _fog_tex)
		sm.set_shader_parameter("map_size", Vector2(map.width, map.height))
		q.material_override = sm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)


## A wall on edge s ("n" or "w") of tile t. Returns its node; the view may free it later.
func make_wall(t: Vector2i, s: String, kind: int, mat: int = TacMap.Mat.DEFAULT) -> Node3D:
	mat = TacMap.resolve_mat(mat, kind, true)
	var mname: String = TacMap.MATERIALS[mat]["name"]
	var n := s == "n"
	var full := kind == TacMap.Cover.FULL
	var h := WALL_H_FULL if full else WALL_H_HALF
	var root := Node3D.new()
	root.position = Vector3(t.x + 0.5, 0, t.y) if n else Vector3(t.x, 0, t.y + 0.5)
	if not n:
		root.rotation_degrees.y = 90.0
	add_child(root)
	var parts: Array = []
	if full:
		parts.append(_part(root, Vector3(1.0, h, 0.14), Vector3(0, h / 2.0, 0), "glass" if mat == TacMap.Mat.GLASS else "wall_" + mname))
		parts.append(_part(root, Vector3(1.0, 0.1, 0.22), Vector3(0, h, 0), "trim"))
		parts.append(_part(root, Vector3(1.0, 0.16, 0.2), Vector3(0, 0.08, 0), "trim"))
	else:
		if mat == TacMap.Mat.GLASS:  # a window: a low sill with glass above it
			parts.append(_part(root, Vector3(1.0, h, 0.18), Vector3(0, h / 2.0, 0), "low_concrete"))
			parts.append(_part(root, Vector3(0.9, 0.7, 0.05), Vector3(0, h + 0.38, 0), "glass"))
		else:
			parts.append(_part(root, Vector3(1.0, h, 0.18), Vector3(0, h / 2.0, 0), "low_" + mname))
		parts.append(_part(root, Vector3(1.0, 0.07, 0.24), Vector3(0, h, 0), "hazard"))
	var other := t + (Vector2i(0, -1) if n else Vector2i(-1, 0))
	_props.append({"node": root, "parts": parts, "tiles": [t, other], "state": -1})
	return root


## A tile object (crate = half cover, container = full cover). Returns its node; the view may free it.
func make_obj(t: Vector2i, kind: int, mat: int = TacMap.Mat.DEFAULT) -> Node3D:
	mat = TacMap.resolve_mat(mat, kind, false)
	var root := Node3D.new()
	root.position = Vector3(t.x + 0.5, 0, t.y + 0.5)
	add_child(root)
	var parts: Array = []
	if kind == TacMap.Cover.FULL:
		parts.append(_part(root, Vector3(0.96, 1.4, 0.96), Vector3(0, 0.7, 0), "container" if mat == TacMap.Mat.METAL else "container_wood"))
		for i in range(3):
			parts.append(_part(root, Vector3(0.06, 1.36, 1.0), Vector3(-0.32 + i * 0.32, 0.7, 0), "trim"))
		parts.append(_part(root, Vector3(1.0, 0.06, 1.0), Vector3(0, 1.4, 0), "trim"))
	else:
		var yaw := (_hash01(t) - 0.5) * 16.0
		parts.append(_part(root, Vector3(0.74, 0.6, 0.74), Vector3(0, 0.3, 0), "crate" if mat == TacMap.Mat.WOOD else "crate_metal", yaw))
		parts.append(_part(root, Vector3(0.78, 0.07, 0.78), Vector3(0, 0.6, 0), "hazard", yaw))
		parts.append(_part(root, Vector3(0.78, 0.07, 0.78), Vector3(0, 0.04, 0), "trim", yaw))
	_props.append({"node": root, "parts": parts, "tiles": [t], "state": -1})
	return root


## Cover shows its damage before it gives way: at two thirds left it is chipped (lower, leaning,
## rubble at its foot); at one third it is badly broken. `health` is what's left, 0..1.
func show_damage(node: Node3D, health: float) -> void:
	if not is_instance_valid(node):
		return
	var stage := 0 if health > 0.66 else (1 if health > 0.33 else 2)
	for p in _props:
		if p["node"] != node:
			continue
		var was: int = p.get("damage", 0)
		if stage <= was:
			return
		p["damage"] = stage
		var lean := (_hash01(Vector2i(int(node.position.x * 7.0), int(node.position.z * 13.0))) - 0.5) * 2.0
		node.scale.y = [1.0, 0.82, 0.6][stage]
		node.rotation_degrees.z = lean * [0.0, 4.0, 9.0][stage]
		for i in range(stage * 3 - (3 if stage == 2 and was == 1 else 0)):
			var off := Vector3(-0.4 + 0.27 * (i % 4) + lean * 0.05, 0.05, (0.18 if i % 2 == 0 else -0.18))
			var part := _part(node, Vector3(0.16 + 0.05 * (i % 3), 0.1, 0.14), off, "rubble", lean * 40.0 * i)
			if p["state"] != -1:
				(part[0] as MeshInstance3D).material_override = _mat("rubble", p["state"] == Fog.REMEMBERED)
			p["parts"].append(part)
		return


func _part(parent: Node3D, size: Vector3, pos: Vector3, role: String, yaw := 0.0) -> Array:
	var mi := MeshInstance3D.new()
	mi.mesh = _box(size)
	mi.position = pos
	mi.rotation_degrees.y = yaw
	mi.material_override = _mat(role)
	parent.add_child(mi)
	return [mi, role]


## Sodium lamps (and a few dead red emergency lamps) on full walls, spaced out, chosen from the map
## alone so the same seed always lights the same way. A lamp goes out with its wall.
func _place_lamps() -> void:
	var placed: Array[Vector2] = []
	for y in range(map.height):
		for x in range(map.width):
			var t := Vector2i(x, y)
			for s in ["n", "w"]:
				var kind: int = map.wall_n[map.idx(t)] if s == "n" else map.wall_w[map.idx(t)]
				if kind != TacMap.Cover.FULL or _hash01(t * 3 + (Vector2i.ONE if s == "n" else Vector2i.ZERO)) > 0.35:
					continue
				var at := Vector2(t.x + 0.5, t.y) if s == "n" else Vector2(t.x, t.y + 0.5)
				if placed.any(func(p): return p.distance_to(at) < LAMP_SPACING):
					continue
				# Face the lamp toward an open tile: into t, or into its neighbour across the wall.
				var into := t
				var other := t + (Vector2i(0, -1) if s == "n" else Vector2i(-1, 0))
				if not map.walkable(t) and map.in_bounds(other) and map.walkable(other):
					into = other
				var normal := (Vector3(into.x + 0.5, 0, into.y + 0.5) - Vector3(at.x, 0, at.y)).normalized()
				_add_lamp(Vector3(at.x, 0, at.y), normal, placed.size() % 3 == 2, [t, other], "%d,%d,%s" % [t.x, t.y, s])
				placed.append(at)


func _add_lamp(at: Vector3, normal: Vector3, dead: bool, tiles: Array, wall_key: String) -> void:
	var fixture := Node3D.new()
	fixture.transform = Transform3D(Basis.looking_at(normal, Vector3.UP), at + normal * 0.08 + Vector3(0, 1.3, 0))
	add_child(fixture)
	var housing := MeshInstance3D.new()
	housing.mesh = _box(Vector3(0.36, 0.16, 0.12))
	housing.material_override = _mat("trim")
	fixture.add_child(housing)
	var bulb := MeshInstance3D.new()
	bulb.mesh = _box(Vector3(0.28, 0.07, 0.06))
	bulb.position = Vector3(0, -0.09, -0.04)
	bulb.material_override = _std(Color(0.1, 0.05, 0.04), 0.5, 0.0, C_EMERGENCY, 1.5) if dead \
		else _std(Color(1, 0.6, 0.2), 0.5, 0.0, Color(1.0, 0.5, 0.12), 6.0)
	fixture.add_child(bulb)
	var light := OmniLight3D.new()
	light.position = at + normal * 0.45 + Vector3(0, 1.15, 0)
	light.light_color = C_EMERGENCY if dead else C_SODIUM
	light.light_energy = 0.9 if dead else 2.6
	light.omni_range = 3.0 if dead else 6.0
	light.shadow_enabled = not dead
	add_child(light)
	# The fixture follows the fog like its wall; the light shines regardless (spill from the dark).
	_lamps.append({"light": light, "fixture": fixture, "tiles": tiles, "wall": wall_key})


# ---------------------------------------------------------------- fog of war

## Show the squad's knowledge: seen and visible_now are sets of tiles (Dictionary keys).
func apply_fog(seen: Dictionary, visible_now: Dictionary) -> void:
	var w := map.width
	for y in range(map.height):
		for x in range(w):
			var t := Vector2i(x, y)
			var f := Fog.VISIBLE if visible_now.has(t) else (Fog.REMEMBERED if seen.has(t) else Fog.UNEXPLORED)
			_fog[y * w + x] = f
			_fog_img.set_pixel(x, y, Color.WHITE if f == Fog.VISIBLE else Color.BLACK)
	_fog_tex.update(_fog_img)
	for c in _chunks:
		var mm: MultiMesh = c["mm"]
		var tiles: Array = c["tiles"]
		for i in tiles.size():
			var t: Vector2i = tiles[i]
			mm.set_instance_custom_data(i, Color(_floor_colour(t), [0.0, 0.5, 1.0][_fog[t.y * w + t.x]]))
	var keep: Array = []
	for p in _props:
		var node = p["node"]
		if not is_instance_valid(node):
			continue
		keep.append(p)
		var f := _best_fog(p["tiles"])
		node.visible = f != Fog.UNEXPLORED
		if f != Fog.UNEXPLORED and f != p["state"]:
			for part in p["parts"]:
				(part[0] as MeshInstance3D).material_override = _mat(part[1], f == Fog.REMEMBERED)
		p["state"] = f
	_props = keep
	var lit: Array = []
	for l in _lamps:
		var wall = wall_lookup.get(l["wall"])
		if not wall_lookup.is_empty() and (wall == null or not is_instance_valid(wall)):
			l["light"].queue_free()
			l["fixture"].queue_free()
			continue
		lit.append(l)
		l["fixture"].visible = _best_fog(l["tiles"]) != Fog.UNEXPLORED
	_lamps = lit


func _best_fog(tiles: Array) -> int:
	var best := Fog.UNEXPLORED
	for t in tiles:
		if map.in_bounds(t):
			best = maxi(best, _fog[map.idx(t)])
	return best


# ---------------------------------------------------------------- units

## The 3D body of a unit (placeholder shapes), with its own light. The view parents it.
func make_unit_body(u) -> Node3D:
	var body := Node3D.new()
	body.name = "Body"
	var lights: Array = []
	var glows: Array = []
	if u.side == Unit.Side.VIGIL:
		var cap := CapsuleMesh.new()
		cap.radius = 0.26
		cap.height = 1.25
		_body_part(body, cap, Vector3(0, 0.625, 0), _std(PALETTE["soldier"], 0.55, 0.1))
		# Squad tag on top: own units read as own at a glance, even zoomed out.
		glows.append(_body_part(body, _box(Vector3(0.16, 0.06, 0.16)), Vector3(0, 1.27, 0), _std(C_SQUAD, 0.5, 0.0, C_SQUAD, 2.5)))
		# Suit lamp: your own soldiers are always lit, whatever the darkness does (rule 3).
		lights.append(_light(body, C_SUIT, 1.5, 2.6, Vector3(0, 1.9, 0)))
	elif u.kind == "whisperer":
		var cap2 := CapsuleMesh.new()
		cap2.radius = 0.22
		cap2.height = 0.95
		_body_part(body, cap2, Vector3(0, 0.475, 0), _alien_skin())
		for i in range(3):  # neural crest: a fan of fins in the role colour (psionic: cyan)
			_body_part(body, _box(Vector3(0.03, 0.3, 0.1)), Vector3(-0.07 + i * 0.07, 0.98, -0.04),
				_std(C_WHISPER, 0.5), Vector3(-25, 0, -30 + i * 30))
	elif u.kind == "bulwark":  # a hunched, shield-shouldered mass (docs/ALIENS.md §3.3)
		_body_part(body, _box(Vector3(0.7, 0.95, 0.55)), Vector3(0, 0.55, 0.05), _alien_skin())
		_body_part(body, _box(Vector3(0.42, 0.3, 0.4)), Vector3(0, 1.08, -0.12), _alien_skin())
		for sx in [-1, 1]:  # shoulder plates in the role colour
			_body_part(body, _box(Vector3(0.32, 0.14, 0.6)), Vector3(0.36 * sx, 1.0, 0.0), _std(C_BULWARK, 0.6), Vector3(0, 0, -18 * sx))
		_body_part(body, _box(Vector3(0.5, 0.08, 0.06)), Vector3(0, 0.75, -0.24), _std(C_BULWARK, 0.6))
	else:
		_body_part(body, _box(Vector3(0.35, 0.35, 0.9)), Vector3(0, 0.2, 0), _alien_skin())
		for i in range(4):  # spots along the back in the role colour (Brood: violet)
			_body_part(body, _box(Vector3(0.08, 0.05, 0.08)), Vector3(0, 0.39, 0.3 - i * 0.2), _std(C_RATTLER, 0.5))
	_bodies[u.id] = {"lights": lights, "glows": glows}
	return body


## A dead soldier's lights go out (rule 3).
func set_unit_alive(id: int, alive: bool) -> void:
	if not _bodies.has(id):
		return
	for n in _bodies[id]["lights"] + _bodies[id]["glows"]:
		n.visible = alive


func _alien_skin() -> StandardMaterial3D:
	if _mats.has("alien_skin"):
		return _mats["alien_skin"]
	var a := _std(PALETTE["alien"], 0.12, 0.35)
	a.clearcoat_enabled = true
	a.clearcoat = 1.0
	a.clearcoat_roughness = 0.1
	a.rim_enabled = true
	a.rim = 1.0
	a.rim_tint = 0.3
	_mats["alien_skin"] = a
	return a


func _body_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _light(parent: Node3D, c: Color, energy: float, rng: float, pos: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	parent.add_child(l)
	return l


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _hash01(t: Vector2i) -> float:
	var h := (t.x * 73856093) ^ (t.y * 19349663)
	return float(absi(h) % 1000) / 1000.0
