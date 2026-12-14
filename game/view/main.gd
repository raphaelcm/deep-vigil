extends Node3D
## Presentation for the tactical prototype: 3D gray-box rendering, HUD, input, event playback.
## Reads: Battle state (read-only) and the event lists commands return.
## Writes: commands, through the Battle's public API only. Never mutates sim state directly.

const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Unit = preload("res://sim/unit.gd")
const TacMap = preload("res://sim/tac_map.gd")
const Los = preload("res://sim/los.gd")
const Pathing = preload("res://sim/pathing.gd")
const CoverCalc = preload("res://sim/cover.gd")
const Sound = preload("res://view/sound.gd")
const EndScreen = preload("res://view/end_screen.gd")
const Look = preload("res://view/look/floodlight.gd")
const TrackerScreen = preload("res://view/look/tracker_screen.gd")

const C_WHISPER := Color(0.25, 0.85, 0.95)
const C_RATTLER := Color(0.62, 0.30, 0.95)
const C_BULWARK := Color(0.95, 0.5, 0.2)
const C_PHOSPHOR := Color(0.55, 1.0, 0.55)
const C_WARN := Color(1.0, 0.62, 0.20)
const C_TARGET := Color(1.0, 0.22, 0.18)
const C_BANKED := Color(0.45, 1.0, 0.55, 0.30)  # tiles already paid for this turn (free to walk)
const C_PREVIEW := Color(1.0, 0.75, 0.25)
const C_EVAC := Color(0.95, 0.85, 0.30)  # evac zone paint
const BAND_COLORS := [Color(0.3, 0.85, 1.0, 0.26), Color(0.3, 0.85, 1.0, 0.13), Color(1.0, 0.8, 0.3, 0.09), Color(1.0, 0.6, 0.25, 0.05)]

## Campaign hooks (W-Campaign UI). Set `mission` before adding this node to the tree to fight a
## given battle: {"seed", "squad" (combat records, ROADMAP §5), "name", "region"}. The view then
## emits mission_over(MissionResult) at game over instead of opening the playtest end screen.
## With `mission` empty it plays a single mission exactly as before.
signal mission_over(result: Dictionary)
var mission: Dictionary = {}

var battle
var selected = null
var shot_mode := "aimed"
var grenade_mode := false
var takeoff_armed := false  # X pressed once: the take-off question is up; X again lifts off
var busy := false
var hover := Vector2i(-1, -1)
var search := {}
var log_lines: Array = []

var cam_pivot: Node3D
var cam: Camera3D
var cam_yaw := 45.0
var cam_target_yaw := 45.0
var zoom := 20.0
var scripted := false  # screenshot/demo mode: ignore live mouse and keyboard
var aim_target = null  # alien the camera is showing via T, fired at with F
var cam_focus = null  # Vector3 the camera is gliding to, or null
var drag_button := -1        # mouse button currently dragging the map (right or middle), or -1
var drag_moved := false
var drag_last := Vector2.ZERO
var target_marks := {}       # alien id -> MeshInstance3D ring under the alien
const EDGE_PAN_PX := 14.0
const TRACKPAD_PAN_SPEED := 0.0035  # world units per gesture unit, scaled by zoom
var _last_focused = null
var sfx  # Sound node: synthesized effects played at world positions
var hidden_layer: CanvasLayer  # "HIDDEN MOVEMENT" dread screen over the alien turn
var hidden_label: Label
var tracker  # view/look/tracker_screen.gd
var hidden_since := -1.0  # time the dread screen went up, or -1 when it is down
var alien_phase := false
## What the screen shows of each unit: id → {pos, hp, alive}. The battle resolves a whole command
## (an alien turn included) before playback, so its state is already the END state; the view draws
## from this copy instead, which only events advance, so nobody falls before the blow lands.
var shown := {}
## Playback tempo. Every beat below is multiplied by PACE: raise it to slow the whole game down.
var PACE := 1.0
const HIDDEN_MIN_SEC := 2.0  # keep the dread screen up at least this long, so it never flickers
const HIDDEN_STEP_SEC := 0.3  # pace of unseen footsteps
const STEP_SEC := 0.2  # one tile of a seen move
const SHOT_AIM_SEC := 0.35  # the camera settles on the shooter before the shot
const SHOT_SEC := 0.3  # the tracer
const AFTER_SHOT_SEC := 0.45
const HIT_SEC := 0.5  # the damage number hangs before anything else happens
const DEATH_SEC := 1.2  # the fall, and a moment with it
const CONTACT_SEC := 1.5
const TURN_SEC := 1.2


func focus_on(t: Vector2i, instant := false) -> void:
	cam_focus = _tile_pos(t)
	if instant:
		cam_pivot.position = cam_focus
		cam_focus = null

var look  # view/look/floodlight.gd: light, materials, fog of war, world geometry (its contract is in that file)
var overlay_mm: MultiMesh
var wall_nodes := {}
var obj_nodes := {}
var unit_nodes := {}
var unit_labels := {}
var select_ring: MeshInstance3D
var fx_root: Node3D

var hud_top: Label
var hud_unit: Label
var hud_hover: Label
var hud_log: Label
var hud_help: Label
var hud_banner: Label


func _ready() -> void:
	var seed: int = Playtest.next_seed if Playtest.next_seed != -1 else Playtest.FIRST_SEED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed = int(arg.substr(7))
	if mission.is_empty():
		battle = Battle.new(seed)
	else:
		battle = Battle.new(int(mission["seed"]), true, mission["squad"], mission.get("aliens", []))
	battle.ai_driver = AI.new()
	_build_env()
	_build_camera()
	_build_map()
	_build_units()
	_build_evac()
	_sync_shown()
	_build_hud()
	fx_root = Node3D.new()
	add_child(fx_root)
	sfx = Sound.new()
	add_child(sfx)
	var ear := AudioListener3D.new()
	ear.position = Vector3(0, 4, 0)
	cam_pivot.add_child(ear)
	ear.make_current()
	_select_next()
	if selected != null:
		focus_on(selected.pos, true)
		_last_focused = selected
	if mission.is_empty():
		_log("Operation Hollow Lantern. Seed %d. Clear the area." % battle.seed_value)
	else:
		_log("%s, %s. Clear the area." % [mission.get("name", "Mission"), mission.get("region_name", "")])
	_refresh_all()
	_maybe_screenshot()


# ---------------------------------------------------------------- building the scene

func _mat(c: Color, unshaded := false, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _build_env() -> void:
	look = Look.new()
	add_child(look)


func _build_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(battle.map.width / 2.0, 0, battle.map.height * 0.75)
	add_child(cam_pivot)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.near = 0.1
	cam.far = 200.0
	cam_pivot.add_child(cam)
	_update_camera()


## Ground point (y = 0) under a screen position.
func _ground_at(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if abs(n.y) < 0.0001:
		return cam_pivot.position
	return o + n * (-o.y / n.y)


func _clamp_pivot() -> void:
	var m: TacMap = battle.map
	cam_pivot.position.x = clampf(cam_pivot.position.x, -2.0, m.width + 2.0)
	cam_pivot.position.z = clampf(cam_pivot.position.z, -2.0, m.height + 2.0)
	cam_pivot.position.y = 0.0


func _update_camera() -> void:
	cam_pivot.rotation_degrees = Vector3(0, cam_yaw, 0)
	cam.position = Vector3(0, 30, 30)
	cam.rotation_degrees = Vector3(-45, 0, 0)
	cam.size = zoom


func _build_map() -> void:
	var m: TacMap = battle.map
	look.build_map(m)
	look.wall_lookup = wall_nodes

	overlay_mm = MultiMesh.new()
	overlay_mm.transform_format = MultiMesh.TRANSFORM_3D
	overlay_mm.use_colors = true
	var quad := BoxMesh.new()
	quad.size = Vector3(0.9, 0.02, 0.9)
	var om := _mat(Color.WHITE, true, true)
	om.vertex_color_use_as_albedo = true
	om.vertex_color_is_srgb = true
	quad.material = om
	overlay_mm.mesh = quad
	overlay_mm.instance_count = m.width * m.height
	for y in range(m.height):
		for x in range(m.width):
			overlay_mm.set_instance_transform(m.idx(Vector2i(x, y)), Transform3D(Basis(), Vector3(x + 0.5, 0.02, y + 0.5)))
			overlay_mm.set_instance_color(m.idx(Vector2i(x, y)), Color(0, 0, 0, 0))
	var omi := MultiMeshInstance3D.new()
	omi.multimesh = overlay_mm
	add_child(omi)

	for y in range(m.height):
		for x in range(m.width):
			var t := Vector2i(x, y)
			var i := m.idx(t)
			if m.wall_n[i] != 0:
				_add_wall(t, "n", m.wall_n[i], m.wall_n_mat[i])
			if m.wall_w[i] != 0:
				_add_wall(t, "w", m.wall_w[i], m.wall_w_mat[i])
			if m.obj[i] != 0:
				_add_obj(t, m.obj[i], m.obj_mat[i])

	select_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.44
	ring.material = _mat(Color(1.0, 0.9, 0.3), true)
	select_ring.mesh = ring
	add_child(select_ring)


func _wall_key(t: Vector2i, s: String) -> String:
	return "%d,%d,%s" % [t.x, t.y, s]


func _add_wall(t: Vector2i, s: String, kind: int, mat: int) -> void:
	wall_nodes[_wall_key(t, s)] = look.make_wall(t, s, kind, mat)


func _add_obj(t: Vector2i, kind: int, mat: int) -> void:
	obj_nodes[t] = look.make_obj(t, kind, mat)


func _build_units() -> void:
	for u in battle.units:
		var root := Node3D.new()
		root.add_child(look.make_unit_body(u))
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 40
		lbl.pixel_size = 0.006
		lbl.outline_size = 10
		lbl.position.y = 1.65
		root.add_child(lbl)
		if u.side == Unit.Side.ALIEN:
			var ring_mi := MeshInstance3D.new()
			var tr := TorusMesh.new()
			tr.inner_radius = 0.38
			tr.outer_radius = 0.47
			var rm2 := _mat(C_TARGET, true)
			tr.material = rm2
			ring_mi.mesh = tr
			ring_mi.position.y = 0.04
			ring_mi.visible = false
			root.add_child(ring_mi)
			target_marks[u.id] = ring_mi
		root.position = _tile_pos(u.pos)
		add_child(root)
		unit_nodes[u.id] = root
		unit_labels[u.id] = lbl


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_top = _hud_label(layer, Vector2(16, 12), 20)
	hud_unit = _hud_label(layer, Vector2(16, 610), 15)
	hud_hover = _hud_label(layer, Vector2(1180, 60), 16)
	hud_log = _hud_label(layer, Vector2(1180, 560), 14)
	hud_help = _hud_label(layer, Vector2(16, 866), 14)
	hud_help.text = "Click: select / move / shoot   1/2: snap/aimed   G: grenade   O: overwatch   C: crouch   X: take off (dropship)   Tab: next   Space: end turn   ·   Camera: two-finger swipe or right-drag to pan, pinch or wheel to zoom, Q/E rotate, WASD or screen edge"
	hud_banner = _hud_label(layer, Vector2(560, 120), 40)
	hud_banner.add_theme_color_override("font_color", C_WARN)
	# Dread screen: covers the board while aliens act unseen, with the tracker scope.
	hidden_layer = CanvasLayer.new()
	hidden_layer.layer = 10
	hidden_layer.visible = false
	add_child(hidden_layer)
	tracker = TrackerScreen.new(self)  # the tracker scope: view/look/tracker_screen.gd
	hidden_layer.add_child(tracker)
	hidden_label = tracker.title


func _hud_label(layer: CanvasLayer, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.02, 0.0, 0.72)
	sb.set_content_margin_all(6)
	l.add_theme_stylebox_override("normal", sb)
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", C_PHOSPHOR)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	layer.add_child(l)
	return l


func _tile_pos(t: Vector2i) -> Vector3:
	return Vector3(t.x + 0.5, 0, t.y + 0.5)


# ---------------------------------------------------------------- refresh

func _refresh_all() -> void:
	_refresh_fog()
	_refresh_units()
	_refresh_overlay()
	_refresh_hud()


func _refresh_fog() -> void:
	look.apply_fog(battle.vigil_seen, battle.vigil_visible)


func _refresh_units() -> void:
	for u in battle.units:
		var node: Node3D = unit_nodes[u.id]
		var lbl: Label3D = unit_labels[u.id]
		if not shown.has(u.id):
			shown[u.id] = {"pos": u.pos, "hp": u.hp, "alive": u.alive or u.left_behind, "out": u.extracted}
		if shown[u.id].get("out", false):
			node.visible = false
			lbl.visible = false
			continue
		var sp: Vector2i = shown[u.id]["pos"]
		look.set_unit_alive(u.id, shown[u.id]["alive"])
		if not shown[u.id]["alive"]:
			node.visible = battle.vigil_seen.has(sp)
			node.rotation_degrees = Vector3(0, 0, 90)
			node.position = _tile_pos(sp) + Vector3(0, 0.15, 0)
			lbl.visible = false
			continue
		node.visible = u.side == Unit.Side.VIGIL or battle.vigil_visible.has(sp)
		node.position = _tile_pos(sp)
		node.scale = Vector3(1.0, 0.62 if u.crouched else 1.0, 1.0)  # crouched: lower, a smaller target
		var pips := ""
		if u.side == Unit.Side.VIGIL:
			pips = " " + "●".repeat(u.pips) + "○".repeat(Unit.MAX_PIPS - u.pips)
			if u.overwatch > 0:
				pips += " OW%d" % u.overwatch
			if u.crouched:
				pips += " ⌄"
			var seen_n: int = battle.enemies_in_sight(u).size()
			if seen_n > 0:
				pips += "  ◉%d" % seen_n
		lbl.text = "%s %d/%d%s" % [_short(u) if u.side == Unit.Side.VIGIL else u.role, shown[u.id]["hp"], u.max_hp, pips]
		lbl.modulate = C_PHOSPHOR if u.side == Unit.Side.VIGIL else ({"whisperer": C_WHISPER, "bulwark": C_BULWARK}.get(u.kind, C_RATTLER) as Color)
	_refresh_marks()
	select_ring.visible = selected != null and selected.on_map()
	if select_ring.visible:
		select_ring.position = _tile_pos(selected.pos) + Vector3(0, 0.05, 0)
		if selected != _last_focused:
			_last_focused = selected
			focus_on(selected.pos)


## The tile a move preview is pointing at, or null.
func _preview_tile():
	if selected == null or not selected.on_map() or grenade_mode or search.is_empty():
		return null
	if search["cost"].has(hover) and hover != selected.pos:
		return hover
	return null


## Aliens visible to the squad that a soldier at tile t could see.
func _aliens_seen_from(t: Vector2i) -> Array:
	return battle.living(Unit.Side.ALIEN).filter(func(a): return battle.vigil_visible.has(a.pos) and battle.can_see_from(t, a.pos, selected.vision))


## Rings under aliens: red = the selected soldier can shoot it now; amber = it would be in sight from the hovered move tile.
func _refresh_marks() -> void:
	var preview = _preview_tile()
	var from_preview: Array = _aliens_seen_from(preview) if preview != null else []
	for id in target_marks:
		var a = battle.units[id]
		var ring: MeshInstance3D = target_marks[id]
		ring.visible = false
		if not a.alive or not battle.vigil_visible.has(a.pos) or selected == null or not selected.on_map():
			continue
		var col = null
		if preview != null:
			if from_preview.has(a):
				col = C_PREVIEW
		elif battle.can_see(selected, a.pos):
			col = C_TARGET
		if col != null:
			ring.visible = true
			(ring.mesh.material as StandardMaterial3D).albedo_color = col
		ring.scale = Vector3.ONE * (1.35 if a == aim_target and preview == null else 1.0)


func _refresh_overlay() -> void:
	var m: TacMap = battle.map
	for i in range(m.width * m.height):
		overlay_mm.set_instance_color(i, Color(0, 0, 0, 0))
	search = {}
	if selected == null or not selected.on_map() or busy or battle.side != Unit.Side.VIGIL or battle.winner != -1:
		return
	if grenade_mode:
		if m.in_bounds(hover) and Los.dist(selected.pos, hover) <= Battle.GRENADE["range"]:
			var r: float = Battle.GRENADE["radius"]
			for y in range(hover.y - 3, hover.y + 4):
				for x in range(hover.x - 3, hover.x + 4):
					var t := Vector2i(x, y)
					if m.in_bounds(t) and Los.dist(t, hover) <= r + 0.01:
						overlay_mm.set_instance_color(m.idx(t), Color(1.0, 0.45, 0.1, 0.45))
		return
	if selected.overwatch > 0:
		return
	if selected.pips <= 0 and selected.move_credit < 1.0:
		return
	search = battle.reachable_for(selected)
	for t in search["cost"]:
		if t == selected.pos:
			continue
		var need: int = battle.pips_for_move(selected, search["cost"][t])
		overlay_mm.set_instance_color(m.idx(t), C_BANKED if need == 0 else BAND_COLORS[min(need, 4) - 1])
	if search["cost"].has(hover) and hover != selected.pos:
		for t in Pathing.path_to(search, hover):
			overlay_mm.set_instance_color(m.idx(t), Color(1.0, 1.0, 1.0, 0.55))


func _refresh_hud() -> void:
	var side_name := "VIGIL" if battle.side == Unit.Side.VIGIL else "ALIENS"
	var alive_aliens: int = battle.living(Unit.Side.ALIEN).size()
	var seen_aliens: int = battle.living(Unit.Side.ALIEN).filter(func(a): return battle.vigil_visible.has(a.pos)).size()
	hud_top.text = "DEEP VIGIL // TACTICAL PROTOTYPE      TURN %d — %s      hostiles in sight: %d" % [battle.turn, side_name, seen_aliens]
	if battle.side == Unit.Side.VIGIL and battle.winner == -1 and battle.living(Unit.Side.VIGIL).all(func(v): return v.pips == 0 and v.move_credit < 1.0):
		hud_top.text += "      ALL PIPS SPENT — press Space to end the turn"
	if selected != null and selected.on_map():
		var u = selected
		var lines: Array = []
		lines.append("%s — %s" % [u.name, u.role])
		lines.append("HP %d/%d   Aim %d   Reactions %d   Grenades %d" % [u.hp, u.max_hp, u.aim, u.reactions, u.grenades])
		lines.append("ACTION PIPS  %s  %d of %d left%s" % ["●".repeat(u.pips) + "○".repeat(Unit.MAX_PIPS - u.pips), u.pips, Unit.MAX_PIPS,
			("   OVERWATCH x%d" % u.overwatch) if u.overwatch > 0 else ""])
		if u.move_credit >= 0.5:
			lines.append("  + %.1f tiles of movement already paid for (green tiles; lost on overwatch or end of turn)" % u.move_credit)
		lines.append("  Spend in any mix:  move %.1f tiles per pip  ·  snap shot 1  ·  aimed shot 2  ·  grenade 1" % u.mobility)
		lines.append("  Overwatch (O) saves every pip left as a reaction shot.")
		if u.crouched:
			lines.append("  CROUCHED: harder to hit, more from cover, steadier aim. Squadmates fire over you. Moving stands you up.")
		else:
			lines.append("  Crouch (C) for %d pip: harder to hit, more from cover, steadier aim. Moving stands you up." % Battle.CROUCH_COST)
		if battle.is_aboard(u):
			lines.append("  Aboard the dropship. X: take off and end the mission (anyone outside is left behind).")
		lines.append("Weapon: %s   Click-to-shoot mode: %s (%d pip%s)%s" % [u.weapon["name"], shot_mode.to_upper(), Battle.shot_cost(shot_mode),
			"s" if Battle.shot_cost(shot_mode) > 1 else "", "   [GRENADE: click a tile]" if grenade_mode else ""])
		var targets: Array = battle.enemies_in_sight(u)
		if targets.is_empty():
			lines.append("No hostiles in sight.")
		elif aim_target != null and targets.has(aim_target):
			lines.append("◉ TARGET %d/%d: %s — F to fire, T for next" % [targets.find(aim_target) + 1, targets.size(), aim_target.role])
		else:
			var parts: Array = []
			for a in targets:
				var warn := " ⚠" if not battle.friendlies_in_fire_line(u, a.pos).is_empty() else ""
				parts.append("%s %d%%%s" % [a.role, battle.hit_chance(u, a, shot_mode)["total"], warn])
			lines.append("◉ IN SIGHT: " + ",  ".join(parts) + "   (T: show)")
		hud_unit.text = "\n".join(lines)
	else:
		hud_unit.text = ""
	hud_hover.text = _hover_text()
	hud_log.text = "\n".join(log_lines.slice(max(0, log_lines.size() - 12)))
	if battle.winner == Unit.Side.VIGIL:
		hud_banner.text = "AREA SECURE"
	elif battle.winner == Unit.Side.ALIEN:
		hud_banner.text = "EVACUATED" if battle.outcome() == "evacuated" else "SQUAD LOST"
	else:
		hud_banner.text = "" if not busy or battle.side == Unit.Side.VIGIL else "ALIEN ACTIVITY"
	if takeoff_armed:
		_banner(_take_off_prompt())
	elif hud_banner.text != "":
		_banner(hud_banner.text)  # re-size and re-centre whatever the banner says now
	for l in [hud_unit, hud_hover, hud_log, hud_banner]:
		l.visible = l.text != ""


func _hover_text() -> String:
	var m: TacMap = battle.map
	if not m.in_bounds(hover) or not battle.vigil_seen.has(hover):
		return ""
	var lines: Array = []
	var occupant = battle.unit_at(hover)
	if occupant != null and occupant.side == Unit.Side.ALIEN and battle.vigil_visible.has(hover) and selected != null and selected.on_map():
		lines.append("TARGET: %s  %d/%d HP" % [occupant.role, occupant.hp, occupant.max_hp])
		if battle.can_see(selected, occupant.pos):
			for mode in ["snap", "aimed"]:
				var hc: Dictionary = battle.hit_chance(selected, occupant, mode)
				lines.append("")
				var cost := Battle.shot_cost(mode)
				var afford := "" if selected.pips >= cost else "   (not enough pips)"
				lines.append("%s — %d pip%s: %d%%   graze band +%d%s" % [mode.to_upper(), cost, "s" if cost > 1 else "", hc["total"], Battle.GRAZE_BAND, afford])
				for p in hc["parts"]:
					lines.append("   %-14s %+d" % [p[0], p[1]])
			lines.append("")
			lines.append("Damage %d–%d" % [selected.weapon["dmg"][0], selected.weapon["dmg"][1]])
			var risk: Array = battle.friendlies_in_fire_line(selected, occupant.pos)
			if not risk.is_empty():
				lines.append("")
				lines.append("⚠ IN THE LINE OF FIRE: " + ", ".join(risk.map(func(f): return _short(f))))
				lines.append("   A miss can hit them (%d%% per soldier it passes)." % int(Battle.STRAY_HIT_UNIT * 100))
		else:
			lines.append("No line of sight from %s." % _short(selected))
		return "\n".join(lines)
	if grenade_mode and selected != null:
		var d := Los.dist(selected.pos, hover)
		lines.append("GRENADE  range %.1f / %.0f  radius %.0f" % [d, Battle.GRENADE["range"], Battle.GRENADE["radius"]])
		lines.append("Destroys cover. Loud." if d <= Battle.GRENADE["range"] else "Out of range.")
		return "\n".join(lines)
	if not search.is_empty() and search["cost"].has(hover) and hover != selected.pos:
		var c: float = search["cost"][hover]
		var need: int = battle.pips_for_move(selected, c)
		if need == 0:
			lines.append("MOVE  %.1f tiles  =  free (already paid)  (%.1f banked tiles left after)" % [c, selected.move_credit - c])
		else:
			lines.append("MOVE  %.1f tiles  =  %d pip%s  (%d left after)" % [c, need, "s" if need > 1 else "", selected.pips - need])
		var from_there := _aliens_seen_from(hover)
		if from_there.is_empty():
			lines.append("From there: no known hostiles in sight")
		else:
			lines.append("From there: ◉ " + ", ".join(from_there.map(func(a): return a.role)) + " in sight")
	if m.walkable(hover):
		var sides := CoverCalc.cover_sides(m, hover)
		var names := {0: "-", 1: "HALF", 2: "FULL"}
		lines.append("Cover  N %s  E %s  S %s  W %s" % [names[sides["n"]], names[sides["e"]], names[sides["s"]], names[sides["w"]]])
	return "\n".join(lines)


func _log(s: String) -> void:
	log_lines.append(s)


# ---------------------------------------------------------------- input

func _process(delta: float) -> void:
	if hidden_since >= 0.0:
		hidden_label.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * 3.0)
	var pan := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		pan.z -= 1
	if Input.is_key_pressed(KEY_S):
		pan.z += 1
	if Input.is_key_pressed(KEY_A):
		pan.x -= 1
	if Input.is_key_pressed(KEY_D):
		pan.x += 1
	if pan == Vector3.ZERO and drag_button == -1 and not scripted and DisplayServer.window_is_focused():
		var mp := get_viewport().get_mouse_position()
		var vs := get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, vs).has_point(mp):
			if mp.x < EDGE_PAN_PX:
				pan.x -= 1
			elif mp.x > vs.x - EDGE_PAN_PX:
				pan.x += 1
			if mp.y < EDGE_PAN_PX:
				pan.z -= 1
			elif mp.y > vs.y - EDGE_PAN_PX:
				pan.z += 1
	if pan != Vector3.ZERO:
		cam_focus = null
		cam_pivot.position += pan.normalized().rotated(Vector3.UP, deg_to_rad(cam_yaw)) * delta * zoom * 0.9
		_clamp_pivot()
	elif cam_focus != null:
		cam_pivot.position = cam_pivot.position.lerp(cam_focus, min(1.0, delta * 6.0))
		if cam_pivot.position.distance_to(cam_focus) < 0.02:
			cam_focus = null
	if abs(cam_yaw - cam_target_yaw) > 0.1:
		cam_yaw = lerpf(cam_yaw, cam_target_yaw, min(1.0, delta * 10.0))
		_update_camera()


func _set_zoom(z: float) -> void:
	zoom = clampf(z, 6.0, 34.0)
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if scripted:
		return
	# Camera: trackpad two-finger swipe pans, pinch zooms; right- or middle-drag grabs the map; wheel zooms.
	if event is InputEventPanGesture:
		cam_focus = null
		var right := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(cam_yaw))
		var fwd := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(cam_yaw))
		cam_pivot.position += (right * event.delta.x + fwd * event.delta.y) * zoom * TRACKPAD_PAN_SPEED
		_clamp_pivot()
		return
	if event is InputEventMagnifyGesture:
		_set_zoom(zoom / event.factor)
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				drag_button = event.button_index
				drag_moved = false
				drag_last = event.position
			elif event.button_index == drag_button:
				drag_button = -1
				if not drag_moved and event.button_index == MOUSE_BUTTON_RIGHT:
					grenade_mode = false
					_refresh_overlay()
					_refresh_hud()
			return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(zoom - 1.0 * max(event.factor, 1.0))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(zoom + 1.0 * max(event.factor, 1.0))
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click(_mouse_tile(event.position))
	elif event is InputEventMouseMotion:
		if drag_button != -1:
			if event.position.distance_to(drag_last) > 2.0 or drag_moved:
				drag_moved = true
				cam_focus = null
				cam_pivot.position += _ground_at(drag_last) - _ground_at(event.position)
				_clamp_pivot()
				drag_last = event.position
			return
		var t := _mouse_tile(event.position)
		if t != hover:
			hover = t
			_refresh_overlay()
			_refresh_marks()
			_refresh_hud()
	elif event is InputEventKey and event.pressed and not event.echo:
		if takeoff_armed and event.keycode != KEY_X:
			takeoff_armed = false
			hud_banner.text = ""
			hud_banner.visible = false
			if event.keycode == KEY_ESCAPE:
				return
		match event.keycode:
			KEY_Q:
				cam_target_yaw -= 90.0
			KEY_E:
				cam_target_yaw += 90.0
			KEY_1:
				shot_mode = "snap"
			KEY_2:
				shot_mode = "aimed"
			KEY_G:
				if selected != null and selected.grenades > 0:
					grenade_mode = not grenade_mode
			KEY_X:
				if takeoff_armed:
					takeoff_armed = false
					hud_banner.visible = false
					_do(battle.take_off())
				elif battle.can_take_off() and not busy:
					takeoff_armed = true
					_refresh_hud()
				return
			KEY_O:
				_do(battle.set_overwatch(selected) if selected != null else [])
			KEY_C:
				_do(battle.crouch(selected) if selected != null else [])
			KEY_TAB:
				_select_next()
				aim_target = null
			KEY_T:
				_cycle_target()
			KEY_F:
				if aim_target != null and aim_target.alive and selected != null:
					var mode := shot_mode
					if mode == "aimed" and selected.pips < 2:
						mode = "snap"
					_do(battle.shoot(selected, aim_target, mode))
			KEY_SPACE:
				_end_turn()
			KEY_ESCAPE:
				grenade_mode = false
				takeoff_armed = false
		_refresh_units()  # the selection ring and camera follow the selected soldier
		_refresh_overlay()
		_refresh_hud()


func _mouse_tile(screen: Vector2) -> Vector2i:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if abs(n.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -o.y / n.y
	var p := o + n * t
	return Vector2i(floori(p.x), floori(p.z))


func _click(t: Vector2i) -> void:
	takeoff_armed = false
	if busy or battle.winner != -1 or battle.side != Unit.Side.VIGIL or not battle.map.in_bounds(t):
		return
	var occ = battle.unit_at(t)
	if grenade_mode and selected != null:
		grenade_mode = false
		_do(battle.grenade(selected, t))
		return
	if occ != null and occ.side == Unit.Side.VIGIL:
		selected = occ
		_refresh_all()
		return
	if selected == null or not selected.on_map():
		return
	if occ != null and occ.side == Unit.Side.ALIEN and battle.vigil_visible.has(t):
		var mode := shot_mode
		if mode == "aimed" and selected.pips < 2:
			mode = "snap"
		_do(battle.shoot(selected, occ, mode))
		return
	if not search.is_empty() and search["cost"].has(t) and t != selected.pos:
		_do(battle.move(selected, t))


## Cycle the camera through the enemies the selected soldier can see; the HUD shows the odds.
func _cycle_target() -> void:
	if selected == null or not selected.on_map():
		return
	var targets: Array = battle.enemies_in_sight(selected)
	if targets.is_empty():
		aim_target = null
		return
	var i := targets.find(aim_target)
	aim_target = targets[(i + 1) % targets.size()]
	hover = aim_target.pos
	focus_on(aim_target.pos)
	_refresh_overlay()
	_refresh_marks()
	_refresh_hud()


func _select_next() -> void:
	var squad: Array = battle.living(Unit.Side.VIGIL)
	if squad.is_empty():
		selected = null
		return
	var start := squad.find(selected)
	for i in range(1, squad.size() + 1):
		var cand = squad[(start + i) % squad.size()]
		if cand.pips > 0 or cand.move_credit >= 1.0:
			selected = cand
			return
	if selected == null or not selected.on_map():
		selected = squad[0]


func _end_turn() -> void:
	if busy or battle.winner != -1:
		return
	grenade_mode = false
	_do(battle.end_turn())


func _sync_shown() -> void:
	for u in battle.units:
		shown[u.id] = {"pos": u.pos, "hp": u.hp, "alive": u.alive or u.left_behind, "out": u.extracted}


func _do(events: Array) -> void:
	if events.is_empty():
		_refresh_all()
		return
	busy = true
	_refresh_overlay()
	await _play(events)
	_sync_shown()
	busy = false
	if selected != null and (not selected.on_map() or selected.pips == 0):
		_select_next()
	_refresh_all()


# ---------------------------------------------------------------- event playback

## What a soldier is called in battle: the callsign (Surname "Callsign"), or the surname until one is earned.
func _short(u) -> String:
	var parts: PackedStringArray = u.name.split("\"")
	return parts[1] if parts.size() >= 3 and parts[1] != "" else u.name.get_slice(" ", 0)


func _name_of(id: int) -> String:
	var u = battle.units[id]
	return _short(u) if u.side == Unit.Side.VIGIL else u.role


func _shown(id: int) -> bool:
	var u = battle.units[id]
	return u.side == Unit.Side.VIGIL or battle.vigil_visible.has(shown[id]["pos"] if shown.has(id) else u.pos)


## Whether the player gets to watch this event. Hidden events play under the dread screen;
## null means the event doesn't decide either way (keep whatever is showing).
func _event_seen(e: Dictionary):
	match e["type"]:
		"move":
			if battle.units[e["unit"]].side == Unit.Side.VIGIL:
				return true
			for t in e["path"]:
				if battle.vigil_visible.has(t):
					return true
			return false
		"spotted", "revealed", "check_fire", "reaction", "game_over":
			return true
		"shot":
			return _shown(e["unit"]) or _shown(e["target"])
		"grenade":
			return battle.vigil_visible.has(e["tile"])
		"damage", "death", "stray_hit":
			return true if _shown(e["unit"]) else null
	return null


func _beat(sec: float) -> void:
	await get_tree().create_timer(sec * PACE).timeout


func _show_hidden() -> void:
	if hidden_since >= 0.0:
		return
	hidden_since = Time.get_ticks_msec() / 1000.0
	hidden_layer.visible = true
	sfx.drone(true)


func _hide_hidden() -> void:
	if hidden_since < 0.0:
		return
	var shown_for: float = (Time.get_ticks_msec() / 1000.0 - hidden_since) / PACE
	if shown_for < HIDDEN_MIN_SEC:
		await _beat(HIDDEN_MIN_SEC - shown_for)
	var hold: float = tracker.hold_left()  # every blip gets a full sweep before the screen goes
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	hidden_since = -1.0
	hidden_layer.visible = false
	sfx.drone(false)


func _step_sound(u) -> String:
	if u.side == Unit.Side.VIGIL:
		return "step_boot"
	if u.kind == "bulwark":
		return "step_heavy"
	return "step_rattle" if u.kind == "rattler" else "step_skitter"


func _voice(u, pain := false) -> void:
	if u.side != Unit.Side.ALIEN:
		return
	var at := _tile_pos(u.pos) + Vector3(0, 1, 0)
	if u.kind == "rattler":
		sfx.play("rattler_voice", at, -3.0 if pain else 0.0, 0.12)
	elif u.kind == "bulwark":
		sfx.play("bulwark_voice", at, 0.0 if pain else -2.0, 0.1)
	else:
		sfx.play("whisper_pain" if pain else "whisper_voice", at, 0.0, 0.12)


func _gun_sound(u) -> String:
	if u.weapon.get("melee", false):
		return "claws"
	match u.weapon["name"]:
		"VG-3 machine gun":
			return "shot_lmg"
		"VM-9 marksman rifle":
			return "shot_marksman"
		"bio-launcher", "spine cannon":
			return "shot_bio"
	return "shot_rifle"


func _shot_sound(e: Dictionary) -> void:
	var u = battle.units[e["unit"]]
	var from := _tile_pos(e["from"]) + Vector3(0, 1, 0)
	var snd := _gun_sound(u)
	if u.side == Unit.Side.ALIEN and sfx.rng.randf() < 0.6:
		_voice(u)
	sfx.play(snd, from)
	if snd == "shot_lmg":
		for k in 2:
			get_tree().create_timer(0.08 * (k + 1)).timeout.connect(func(): sfx.play(snd, from))
	var imp: Vector2 = e["impact"]
	var at := Vector3(imp.x, 0.8, imp.y)
	var delay := 0.12
	if e["result"] == "miss":
		get_tree().create_timer(delay).timeout.connect(func(): sfx.play("ricochet", at, 0.0, 0.2))
	else:
		get_tree().create_timer(delay).timeout.connect(func(): sfx.play("hit_flesh", at))


func _play(events: Array) -> void:
	for e in events:
		if alien_phase:
			var seen = _event_seen(e)
			if typeof(seen) == TYPE_BOOL and seen:
				if hidden_since >= 0.0 and e["type"] == "move":
					# Coming out of the dark: point the camera at what the squad is about to see.
					var vis: Array = e["path"].filter(func(t): return battle.vigil_visible.has(t))
					focus_on(vis[0] if not vis.is_empty() else e["path"][-1], true)
				await _hide_hidden()
			elif typeof(seen) == TYPE_BOOL:
				_show_hidden()
		match e["type"]:
			"move":
				var node: Node3D = unit_nodes[e["unit"]]
				var u = battle.units[e["unit"]]
				var any_seen: bool = _event_seen(e)
				var step := _step_sound(u)
				if u.side == Unit.Side.ALIEN and sfx.rng.randf() < (0.45 if u.kind == "rattler" else 0.3):
					sfx.play("rattler_voice" if u.kind == "rattler" else "whisper_voice", _tile_pos(e["path"][0]) + Vector3(0, 1, 0), 0.0, 0.12)
				if any_seen:
					for t in e["path"]:
						node.visible = u.side == Unit.Side.VIGIL or battle.vigil_visible.has(t)
						sfx.play(step, _tile_pos(t))
						shown[u.id]["pos"] = t
						var tw := create_tween()
						tw.tween_property(node, "position", _tile_pos(t), STEP_SEC * PACE)
						await tw.finished
				else:
					# Unseen: the board stays dark, but the footsteps are still heard, from where they are.
					for t in e["path"]:
						sfx.play(step, _tile_pos(t))
						shown[u.id]["pos"] = t  # the tracker follows the movement as it happens
						await _beat(HIDDEN_STEP_SEC)
					node.position = _tile_pos(e["path"][-1])
				if u.side == Unit.Side.VIGIL:
					_refresh_fog()
			"spotted":
				var mover = battle.units[e["unit"]]
				if mover.side == Unit.Side.VIGIL:
					var names: Array = e["enemies"].map(func(id): return _name_of(id))
					_log("CONTACT! %s spots %s.%s" % [_name_of(e["unit"]), ", ".join(names), " Move halted." if e["interrupted"] else ""])
					sfx.play_ui("contact")
					_voice(battle.units[e["enemies"][0]])
					await _contact(mover.pos, battle.units[e["enemies"][0]].pos)
			"revealed":
				var al = battle.units[e["unit"]]
				_log("CONTACT! %s sighted, moving." % al.role)
				sfx.play_ui("contact")
				_voice(al)
				await _contact(al.pos, al.pos)
			"check_fire":
				await _hold_fire(e)
			"reaction":
				_log("%s takes a reaction shot." % _name_of(e["unit"]))
			"shot":
				var seen := _shown(e["unit"]) or _shown(e["target"])
				if seen and battle.units[e["unit"]].side == Unit.Side.ALIEN:
					focus_on(Vector2i((e["from"] + e["to"]) / 2))
				if seen:
					await _beat(SHOT_AIM_SEC)
				_shot_sound(e)
				if seen:
					var label: String = e["mode"].to_upper()
					_log("%s → %s: %s %d%%, rolled %d: %s" % [_name_of(e["unit"]), _name_of(e["target"]), label, e["chance"], e["roll"], e["result"].to_upper()])
					await _tracer(e)
				elif battle.units[e["target"]].side == Unit.Side.VIGIL:
					_log("Something fires on %s from the dark!" % _name_of(e["target"]))
					await _tracer(e)
				else:
					await _beat(SHOT_SEC)
				await _beat(AFTER_SHOT_SEC)
			"stray_hit":
				_log("Stray round hits %s!" % _name_of(e["unit"]))
			"damage":
				var hurt = battle.units[e["unit"]]
				shown[hurt.id]["hp"] = maxi(0, e["hp"])
				if e["hp"] > 0:
					_voice(hurt, true)
				_refresh_units()
				if _shown(e["unit"]):
					_float_text(shown[hurt.id]["pos"], "-%d" % e["amount"], C_WARN)
					await _beat(HIT_SEC)
			"death":
				var dead = battle.units[e["unit"]]
				shown[dead.id]["alive"] = false
				if dead.side == Unit.Side.ALIEN:
					sfx.play("alien_death", _tile_pos(dead.pos) + Vector3(0, 1, 0), 0.0, 0.1)
				else:
					sfx.play_ui("signal_lost")
				_log("%s is down." % _name_of(e["unit"]) if dead.side == Unit.Side.ALIEN else "%s has gone on the long watch." % _name_of(e["unit"]))
				if _shown(e["unit"]):
					unit_labels[dead.id].visible = false
					var fall := create_tween().set_parallel()
					fall.tween_property(unit_nodes[dead.id], "rotation_degrees", Vector3(0, 0, 90), 0.5 * PACE).set_ease(Tween.EASE_IN)
					fall.tween_property(unit_nodes[dead.id], "position", _tile_pos(shown[dead.id]["pos"]) + Vector3(0, 0.15, 0), 0.5 * PACE).set_ease(Tween.EASE_IN)
					await _beat(DEATH_SEC)
				_refresh_units()
			"wall_hit":
				var key := _wall_key(e["tile"], e["side"])
				if e["destroyed"]:
					sfx.play("crumble", _tile_pos(e["tile"]) + Vector3(0, 0.6, 0))
				if e.has("smashed_by") and battle.vigil_visible.has(e["tile"]):
					_log("A Bulwark smashes through a wall.")
				if e["destroyed"] and wall_nodes.has(key):
					wall_nodes[key].queue_free()
					wall_nodes.erase(key)
					_log("Cover destroyed.")
				elif wall_nodes.has(key):
					look.show_damage(wall_nodes[key], e["health"])
			"window_shatter":
				var wkey := _wall_key(e["tile"], e["side"])
				sfx.play("shatter", _tile_pos(e["tile"]) + Vector3(0, 0.9, 0))
				if wall_nodes.has(wkey):
					wall_nodes[wkey].queue_free()
				_add_wall(e["tile"], e["side"], TacMap.Cover.HALF, e["mat"])
			"obj_hit":
				if e["destroyed"]:
					sfx.play("crumble", _tile_pos(e["tile"]) + Vector3(0, 0.4, 0))
				if e["destroyed"] and obj_nodes.has(e["tile"]):
					obj_nodes[e["tile"]].queue_free()
					obj_nodes.erase(e["tile"])
					_log("Cover destroyed.")
				elif obj_nodes.has(e["tile"]):
					look.show_damage(obj_nodes[e["tile"]], e["health"])
			"grenade":
				_log("%s throws a grenade." % _name_of(e["unit"]))
				sfx.play("explosion", _tile_pos(e["tile"]) + Vector3(0, 0.5, 0), 0.0, 0.05)
				await _explosion(e["tile"], e["radius"])
			"crouch":
				_log("%s crouches." % _name_of(e["unit"]))
			"overwatch":
				if _shown(e["unit"]):
					_log("%s on overwatch (%d shots)." % [_name_of(e["unit"]), e["shots"]])
			"turn":
				_log("— %s TURN %d —" % ["VIGIL" if e["side"] == Unit.Side.VIGIL else "ALIEN", e["turn"]])
				alien_phase = e["side"] == Unit.Side.ALIEN
				if alien_phase:
					tracker.begin_alien_turn()
				if not alien_phase:
					await _hide_hidden()
				# The dread screen comes up with the first thing the squad can't see, not before:
				# a turn where every alien is in view never shows it.
				_refresh_hud()
				_banner("ALIEN ACTIVITY" if alien_phase else "VIGIL — TURN %d" % e["turn"])
				await _beat(TURN_SEC)
				hud_banner.text = ""
				hud_banner.visible = false
			"take_off":
				await _take_off_fx(e)
			"game_over":
				await _hide_hidden()
				alien_phase = false
				_log(_game_over_line(e.get("outcome", "")))
				_refresh_hud()
				if mission.is_empty():
					add_child(EndScreen.new())  # playtest kit: mission summary, play again, feedback
				else:
					mission_over.emit(battle.mission_result())  # the campaign shows the debrief
		_refresh_hud()


func _game_over_line(outcome: String) -> String:
	if outcome == "victory":
		return "AREA SECURE."
	if outcome == "evacuated":
		var out: Array = battle.units.filter(func(u): return u.side == Unit.Side.VIGIL and u.extracted)
		return "The dropship is away. %d made it out." % out.size()
	return "The squad is gone. Until the dark ends."


## The dropship lifts off: everyone aboard rises with it; whoever is outside stays on the map, left behind.
func _take_off_fx(e: Dictionary) -> void:
	var aboard: Array = e["aboard"]
	focus_on(battle.units[aboard[0]].pos if not aboard.is_empty() else selected.pos)
	_log("The dropship lifts off with %s." % ", ".join(aboard.map(func(id): return _name_of(id))))
	var tw := create_tween().set_parallel(true)
	for id in aboard:
		unit_labels[id].visible = false
		tw.tween_property(unit_nodes[id], "position", unit_nodes[id].position + Vector3(0, 3.0, 0), 1.2 * PACE).set_ease(Tween.EASE_IN)
	await tw.finished
	for id in aboard:
		shown[id]["out"] = true
		unit_nodes[id].visible = false
	for id in e["left_behind"]:
		_log("%s is left behind. The aliens take them." % _name_of(id))
	if not e["recovered"].is_empty():
		_log("Recovered from the hold: %s." % ", ".join(e["recovered"].map(func(r): return r.replace("_", " "))))
	await _beat(0.6)


## The take-off question, asked on the first X: who goes, who stays. X again lifts off; anything else cancels.
func _take_off_prompt() -> String:
	var aboard: Array = battle.living(Unit.Side.VIGIL).filter(func(u): return battle.is_aboard(u))
	var outside: Array = battle.living(Unit.Side.VIGIL).filter(func(u): return not battle.is_aboard(u))
	var text := "TAKE OFF?\nAboard: %s" % ", ".join(aboard.map(func(u): return _name_of(u.id)))
	if not outside.is_empty():
		text += "\nLEFT BEHIND: %s" % ", ".join(outside.map(func(u): return _name_of(u.id)))
	return text + "\nX again to lift off · Esc to stay"


## Evac tiles: painted on the ground like a landing pad (a faint fill, a solid border, the word EVAC).
## Part of the map, not an overlay: drawn once, under fog like the floor.
func _build_evac() -> void:
	var root := Node3D.new()
	root.name = "Evac"
	add_child(root)
	var fill := _mat(Color(C_EVAC, 0.16), true, true)
	var edge := _mat(C_EVAC, true)
	for z in battle.evac_zones:
		var set := {}
		for t in z["tiles"]:
			set[t] = true
		var centre := Vector3.ZERO
		for t in z["tiles"]:
			centre += _tile_pos(t)
			var q := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(0.96, 0.96)
			q.mesh = pm
			q.material_override = fill
			q.position = _tile_pos(t) + Vector3(0, 0.015, 0)
			root.add_child(q)
			for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if set.has(t + d):
					continue
				var b := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.0 if d.y != 0 else 0.07, 0.02, 0.07 if d.y != 0 else 1.0)
				b.mesh = bm
				b.material_override = edge
				b.position = _tile_pos(t) + Vector3(d.x * 0.47, 0.02, d.y * 0.47)
				root.add_child(b)
		if z["tiles"].is_empty():
			continue
		var word := Label3D.new()
		word.text = "EVAC"
		word.font_size = 96
		word.pixel_size = 0.006
		word.modulate = Color(C_EVAC, 0.55)
		word.rotation_degrees = Vector3(-90, 0, 0)
		word.position = centre / z["tiles"].size() + Vector3(0, 0.03, 0)
		root.add_child(word)


func _banner(text: String) -> void:
	hud_banner.text = text
	hud_banner.add_theme_font_size_override("font_size", 26 if "\n" in text else 40)  # a question gets smaller lines
	hud_banner.visible = true
	hud_banner.reset_size()
	hud_banner.position.x = (get_viewport().get_visible_rect().size.x - hud_banner.get_combined_minimum_size().x) / 2.0


## Overwatch held fire: the shot it would have taken (amber) and who was in the way (red).
func _hold_fire(e: Dictionary) -> void:
	var w = battle.units[e["unit"]]
	var names: Array = e["friendlies"].map(func(id): return _name_of(id))
	_log("%s holds fire — %s in the line." % [_name_of(e["unit"]), ", ".join(names)])
	var at: Vector2i = e["at"]
	var wp: Vector2i = shown[w.id]["pos"]
	var fx := Node3D.new()
	fx_root.add_child(fx)
	var from := _tile_pos(wp) + Vector3(0, 0.9, 0)
	_beam(fx, from, _tile_pos(at) + Vector3(0, 0.9, 0), C_PREVIEW, 0.12)
	for id in e["friendlies"]:
		_beam(fx, from + Vector3(0, 0.25, 0), _tile_pos(shown[id]["pos"]) + Vector3(0, 1.15, 0), C_TARGET, 0.12)
	_banner("%s HOLDS FIRE — %s in the line" % [_name_of(w.id).to_upper(), ", ".join(names)])
	focus_on(Vector2i((wp + at) / 2))
	await _beat(1.8)
	hud_banner.text = ""
	hud_banner.visible = false
	fx.queue_free()


func _beam(parent: Node3D, a: Vector3, b: Vector3, col: Color, width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	var length := a.distance_to(b)
	box.size = Vector3(width, width, length)
	box.material = _mat(col, true, col.a < 1.0)
	mi.mesh = box
	parent.add_child(mi)
	mi.position = (a + b) / 2.0
	if length > 0.01:
		mi.look_at(b, Vector3.UP)
	return mi


## Contact alert: banner, "!" over the spotter, camera glides to the contact, short beat.
func _contact(spotter: Vector2i, enemy: Vector2i) -> void:
	_refresh_fog()
	_refresh_units()
	_float_text(spotter, "!", C_TARGET)
	_banner("CONTACT")
	focus_on(enemy)
	await _beat(CONTACT_SEC)
	hud_banner.text = ""
	hud_banner.visible = false


func _tracer(e: Dictionary) -> void:
	var a := _tile_pos(e["from"]) + Vector3(0, 0.9, 0)
	var imp: Vector2 = e["impact"]
	var b := Vector3(imp.x, 0.8, imp.y)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	var length := a.distance_to(b)
	box.size = Vector3(0.05, 0.05, length)
	var col := C_WARN if e["result"] == "miss" else Color(1, 1, 0.6)
	if battle.units[e["unit"]].side == Unit.Side.ALIEN:
		col = C_WHISPER if battle.units[e["unit"]].kind == "whisperer" else C_RATTLER
	box.material = _mat(col, true)
	mi.mesh = box
	fx_root.add_child(mi)
	mi.position = (a + b) / 2.0
	if length > 0.01:
		mi.look_at(b, Vector3.UP)
	await _beat(SHOT_SEC)
	mi.queue_free()


func _explosion(t: Vector2i, r: float) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	var m := _mat(Color(1.0, 0.55, 0.15, 0.7), true, true)
	s.material = m
	mi.mesh = s
	mi.position = _tile_pos(t) + Vector3(0, 0.4, 0)
	fx_root.add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * (r * 2.0 + 1.0), 0.45 * PACE)
	await tw.finished
	await _beat(0.4)
	mi.queue_free()


func _float_text(t: Vector2i, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64
	l.pixel_size = 0.006
	l.outline_size = 12
	l.modulate = col
	l.position = _tile_pos(t) + Vector3(0, 1.4, 0)
	fx_root.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", 2.4, 0.8)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- screenshot mode (verification)

func _maybe_screenshot() -> void:
	var path := ""
	var demo := false
	var demo_ow := false
	var demo_hidden := false
	var demo_evac := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			path = arg.substr(7)
		if arg == "--demo":
			demo = true
		if arg == "--demo-overwatch":
			demo_ow = true
		if arg == "--demo-hidden":
			demo_hidden = true
		if arg == "--demo-evac":
			demo_evac = true
	if path == "":
		return
	scripted = true
	await get_tree().create_timer(0.6).timeout
	if demo_hidden:
		# End the turn and capture the dread screen while unseen aliens move.
		_do(battle.end_turn())
		while busy and hidden_since < 0.0:
			await get_tree().process_frame
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(path)
		print("screenshot saved: ", path, " hidden screen up: ", hidden_since >= 0.0)
		while busy:
			await get_tree().process_frame
		print("alien turn played back; hidden screen up: ", hidden_since >= 0.0)
		get_tree().quit()
		return
	if demo_evac:
		# One soldier steps out of the dropship; X asks, X again lifts off with the rest; the last frame shows who stayed.
		var squad: Array = battle.living(Unit.Side.VIGIL)
		var out = squad[0]
		var s1: Dictionary = battle.reachable_for(out, 1)
		var best = out.pos
		for t in s1["cost"]:
			if t.y < best.y:
				best = t
		await _do(battle.move(out, best))
		selected = squad[1]
		takeoff_armed = true
		_refresh_all()
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		takeoff_armed = false
		hud_banner.visible = false
		_do(battle.take_off())
		await get_tree().create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_lift.png"))
		while busy:
			await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
		for c in get_children():
			if c is CanvasLayer and c.layer == 50:
				c.visible = false  # the end screen: hide it for the playfield frame, then show it for its own
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_after.png"))
		for c in get_children():
			if c is CanvasLayer and c.layer == 50:
				c.visible = true
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_end.png"))
		print("screenshots saved: ", path, " outcome: ", battle.outcome(), " recovered: ", battle.mission_result()["recovered"])
		get_tree().quit()
		return
	if demo_ow:
		# One soldier steps forward, the one behind goes on overwatch: shows held-fire lanes and the ⚠ warning.
		var squad: Array = battle.living(Unit.Side.VIGIL)
		var front = squad[0]
		var s2: Dictionary = battle.reachable_for(front, 1)
		var best = front.pos
		for t in s2["cost"]:
			if t.y < best.y:
				best = t
		await _do(battle.move(front, best))
		selected = squad[1]
		await _do(battle.set_overwatch(squad[1]))
		selected = squad[1]
		_refresh_all()
		await get_tree().create_timer(0.8).timeout
		get_viewport().get_texture().get_image().save_png(path)
		print("screenshot saved: ", path)
		# Replay what a held shot looks like: an alien just past the front soldier.
		var past: Vector2i = front.pos + (front.pos - squad[1].pos).sign() * 3
		_hold_fire({"unit": squad[1].id, "at": past, "friendlies": [front.id]})
		await get_tree().create_timer(0.8).timeout
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_hold.png"))
		get_tree().quit()
		return
	if demo:
		# Hover the farthest reachable tile toward the enemy to show rings, path and HUD.
		var best = selected.pos
		for t in search.get("cost", {}):
			if t.y < best.y:
				best = t
		hover = best
		_refresh_overlay()
		_refresh_hud()
		await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png(path)
	print("screenshot saved: ", path)
	if demo:
		# Advance: move, end turn twice, then screenshot again.
		var mover = selected
		await _do(battle.move(selected, hover))
		if mover.alive:
			selected = mover
			hover = Vector2i(-1, -1)
			_refresh_all()
			await get_tree().create_timer(1.0).timeout
			get_viewport().get_texture().get_image().save_png(path.replace(".png", "_moved.png"))
			print("screenshot saved: ", path.replace(".png", "_moved.png"))
			print("after move: pips %d, banked %.1f tiles at %s" % [mover.pips, mover.move_credit, mover.pos])
			focus_on(mover.pos, true)
			await get_tree().create_timer(0.3).timeout
			get_viewport().get_texture().get_image().save_png(path.replace(".png", "_moved_squad.png"))
		await _do(battle.end_turn())
		for u in battle.living(Unit.Side.VIGIL):
			var targets: Array = battle.living(Unit.Side.ALIEN).filter(func(a): return battle.vigil_visible.has(a.pos) and battle.can_see(u, a.pos))
			if not targets.is_empty():
				selected = u
				_refresh_all()
				_cycle_target()
				break
		await get_tree().create_timer(1.2).timeout
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_2.png"))
		print("screenshot saved: ", path.replace(".png", "_2.png"))
	get_tree().quit()
