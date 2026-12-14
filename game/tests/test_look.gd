extends RefCounted
## Tests for view/look/floodlight.gd's contract: fog states, destroyed cover, unit lights.
## Runs headless, off the scene tree: it checks state, not pixels.

const Look = preload("res://view/look/floodlight.gd")
const TacMap = preload("res://sim/tac_map.gd")
const Unit = preload("res://sim/unit.gd")
const TrackerScreen = preload("res://view/look/tracker_screen.gd")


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

	# Units: own soldiers carry light and lose it when they die; aliens carry none.
	var al := Unit.new()
	al.id = 1
	al.side = Unit.Side.ALIEN
	al.kind = "whisperer"
	var abody: Node3D = look.make_unit_body(al)
	t.check(abody.find_children("*", "Light3D", true, false).is_empty(), "look: aliens give off no light")
	abody.free()
	var u := Unit.new()
	u.id = 0
	u.side = Unit.Side.VIGIL
	u.kind = "soldier"
	var body: Node3D = look.make_unit_body(u)
	var light: OmniLight3D = look._bodies[0]["lights"][0]
	t.check(light.visible, "look: a live soldier carries light")
	look.set_unit_alive(0, false)
	t.check(not light.visible, "look: a dead soldier's light is out")
	body.free()

	look.free()
	_tracker(t)


## The tracker senses movement only: an alien that moves while the screen is up becomes a contact;
## one that stays still does not; a dead one drops off.
func _tracker(t) -> void:
	var view := FakeView.new()
	for i in 3:
		var u := Unit.new()
		u.id = i
		u.side = Unit.Side.VIGIL if i == 0 else Unit.Side.ALIEN
		view.battle.units.append(u)
		view.shown[i] = {"pos": Vector2i(i * 5, 5), "alive": true}
	var tr = TrackerScreen.new(view)
	tr._start()
	tr._sense()
	t.check(tr._contacts.is_empty(), "tracker: nothing moved, nothing shows")
	view.shown[1]["pos"] = Vector2i(9, 9)
	tr._sense()
	t.check(tr._contacts.has(1) and not tr._contacts.has(2), "tracker: the alien that moved shows; the still one doesn't")
	t.check(tr._contacts[1]["at"].distance_to(Vector3(9.5, 0, 9.5)) <= 1.5, "tracker: a contact is within a tile of the alien")
	t.check(tr._contacts[1]["pinged"] >= 0.0, "tracker: a blip lights the moment its movement is sensed, not when the sweep comes round")
	t.check(tr.hold_left() > tr.SWEEP_SEC - 0.5, "tracker: after a movement it asks for a full sweep before the screen goes")
	view.shown[2]["pos"] = Vector2i(12, 12)
	t.check(tr.hold_left() > 0.0 and tr._contacts.has(2), "tracker: movement shown just before the screen goes is still sensed and held")
	view.shown[1]["alive"] = false
	tr._sense()
	t.check(not tr._contacts.has(1) and tr._contacts.has(2), "tracker: a dead alien drops off")
	tr.free()


class FakeView extends RefCounted:
	var battle := FakeBattle.new()
	var shown := {}

	func _tile_pos(tile: Vector2i) -> Vector3:
		return Vector3(tile.x + 0.5, 0, tile.y + 0.5)


class FakeBattle extends RefCounted:
	var units: Array = []


## The floor's fog state as the module applied it. (Headless rendering keeps no MultiMesh data, so
## the per-tile shader input itself is checked by screenshots, not here.)
func _fog_of(look, m: TacMap, tile: Vector2i) -> int:
	return look._fog[m.idx(tile)]
