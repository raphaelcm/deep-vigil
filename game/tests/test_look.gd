extends RefCounted
## Tests for view/look/floodlight.gd's contract: fog states, destroyed cover, dead units, tile marks.
## Runs headless, off the scene tree: it checks state, not pixels.

const Look = preload("res://view/look/floodlight.gd")
const TacMap = preload("res://sim/tac_map.gd")
const Unit = preload("res://sim/unit.gd")


func run(t) -> void:
	var m := TacMap.new(12, 12)
	for x in range(12):
		m.set_wall_n(Vector2i(x, 6), TacMap.Cover.FULL)  # a long full wall: room for lamps
	m.set_wall_w(Vector2i(3, 2), TacMap.Cover.HALF)
	m.set_obj(Vector2i(8, 2), TacMap.Cover.FULL)
	var look = Look.new()
	look.build_map(m)
	var walls := {}
	for x in range(12):
		walls["%d,6,n" % x] = look.make_wall(Vector2i(x, 6), "n", TacMap.Cover.FULL)
	var low: Node3D = look.make_wall(Vector2i(3, 2), "w", TacMap.Cover.HALF)
	var box: Node3D = look.make_obj(Vector2i(8, 2), TacMap.Cover.FULL)
	look.wall_lookup = walls
	t.check(look._lamps.size() >= 1, "look: a long full wall gets at least one lamp")

	# Unexplored: nothing drawn.
	look.apply_fog({}, {})
	t.check(not low.visible and not box.visible, "look: unexplored props are hidden")
	t.check(_fog_of(look, m, Vector2i(3, 2)) == Look.Fog.UNEXPLORED, "look: unexplored floor tile state")

	# Remembered: drawn, unlit.
	var seen := {}
	for y in range(12):
		for x in range(12):
			seen[Vector2i(x, y)] = true
	look.apply_fog(seen, {})
	t.check(low.visible and box.visible, "look: remembered props are drawn")
	var mat: Material = (box.get_child(0) as MeshInstance3D).material_override
	t.check(mat is StandardMaterial3D and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"look: remembered props ignore light")
	t.check(_fog_of(look, m, Vector2i(3, 2)) == Look.Fog.REMEMBERED, "look: remembered floor tile state")

	# Visible: lit.
	look.apply_fog(seen, {Vector2i(8, 2): true, Vector2i(3, 2): true})
	mat = (box.get_child(0) as MeshInstance3D).material_override
	t.check(mat is StandardMaterial3D and mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
		"look: visible props are lit")
	t.check(_fog_of(look, m, Vector2i(8, 2)) == Look.Fog.VISIBLE, "look: visible floor tile state")

	# Cover destroyed by the view: the module copes, and a lamp on that wall goes out.
	var lamp_wall: String = look._lamps[0]["wall"]
	var lamps_before: int = look._lamps.size()
	walls[lamp_wall].free()
	walls.erase(lamp_wall)
	box.free()
	look.apply_fog(seen, {})
	t.check(look._lamps.size() == lamps_before - 1, "look: a lamp goes out with its wall")

	# Units: own soldiers carry light; the dead carry none.
	var u := Unit.new()
	u.id = 0
	u.side = Unit.Side.ALIEN
	u.kind = "whisperer"
	var body: Node3D = look.make_unit_body(u)
	var light: OmniLight3D = look._bodies[0]["lights"][0]
	t.check(light.visible, "look: a live alien glows")
	look.set_unit_alive(0, false)
	t.check(not light.visible, "look: a dead alien's glow is out")
	body.free()

	# Tile marks (evac hook).
	look.mark_tiles("evac", [Vector2i(1, 1), Vector2i(2, 1)])
	t.check(look._markers.has("evac") and look._markers["evac"].get_child_count() == 3,
		"look: evac marks are two plates and a beacon")
	look.mark_tiles("evac", [])
	t.check(not look._markers.has("evac"), "look: an empty list clears the marks")
	look.free()


## The floor's fog state as the module applied it. (Headless rendering keeps no MultiMesh data, so
## the per-tile shader input itself is checked by screenshots, not here.)
func _fog_of(look, m: TacMap, tile: Vector2i) -> int:
	return look._fog[m.idx(tile)]
