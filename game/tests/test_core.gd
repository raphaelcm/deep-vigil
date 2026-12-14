extends RefCounted
## Core sim tests: map, sight, pathing, cover, shooting, overwatch, grenades, map generation,
## determinism, full AI games and replays. Called by run_tests.gd.

const TacMap = preload("res://sim/tac_map.gd")
const Unit = preload("res://sim/unit.gd")
const Los = preload("res://sim/los.gd")
const Pathing = preload("res://sim/pathing.gd")
const CoverCalc = preload("res://sim/cover.gd")
const MapGen = preload("res://sim/map_gen.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Replay = preload("res://sim/replay.gd")
const Roster = preload("res://sim/roster.gd")

var t  # the test runner: check(cond, label)


func run(runner) -> void:
	t = runner
	test_los()
	test_pathing()
	test_cover()
	test_hit_chance()
	test_move_pips()
	test_overwatch()
	test_check_fire()
	test_contact_stops_move()
	test_banked_movement()
	test_window_shatters()
	test_stray_destroys_terrain()
	test_grenade()
	test_melee_once()
	test_alien_forgets_empty_spot()
	test_alien_leaves_dead_end()
	test_crouch()
	test_materials()
	test_bulwark()
	test_mapgen_connected()
	test_determinism()
	test_full_games()
	test_replay_round_trip()


func check(cond: bool, label: String) -> void:
	t.check(cond, label)


func soldier(b, pos: Vector2i, s: int = Unit.Side.VIGIL) -> Unit:
	var u := Unit.new()
	u.side = s
	u.kind = "soldier" if s == Unit.Side.VIGIL else "whisperer"
	u.name = "T"
	u.role = "Test"
	u.pos = pos
	u.home = pos
	u.max_hp = 8
	u.hp = 8
	u.aim = 65
	u.mobility = 4.0
	u.reactions = 50
	u.vision = 16.0
	u.weapon = Battle.WEAPONS["rifle"] if s == Unit.Side.VIGIL else Battle.WEAPONS["biolauncher"]
	u.pips = 4
	return b.add_unit(u)


## An alien that reaches (or sees) the spot where it last knew of a soldier, and finds it empty,
## forgets it instead of waiting there on overwatch for the rest of the mission.
func test_alien_forgets_empty_spot() -> void:
	var b = blank_battle(30, 30)
	var v := soldier(b, Vector2i(28, 28))
	var a := soldier(b, Vector2i(3, 3), Unit.Side.ALIEN)
	a.known[v.id] = Vector2i(5, 5)  # stale: the soldier left long ago
	b.side = Unit.Side.ALIEN
	AI.new().take_turn(b)
	check(not a.known.has(v.id), "an alien forgets a remembered spot it can see is empty")
	check(a.overwatch == 0, "with nothing known, it doesn't camp on overwatch")


## An alien hunting a soldier it heard follows the walking route, even when the way out of a walled
## pocket first leads away from the soldier (creator playtest: a Whisperer stood in such a pocket,
## out of sight and silent, for 7 turns).
func test_alien_leaves_dead_end() -> void:
	var b = blank_battle(30, 30)
	for x in range(2, 7):
		b.map.set_wall_n(Vector2i(x, 12), TacMap.Cover.FULL)  # pocket floor, between the alien and the soldier
	for y in range(5, 12):
		b.map.set_wall_w(Vector2i(2, y), TacMap.Cover.FULL)
		b.map.set_wall_w(Vector2i(7, y), TacMap.Cover.FULL)
	var v := soldier(b, Vector2i(28, 28))
	var a := soldier(b, Vector2i(4, 10), Unit.Side.ALIEN)
	a.known[v.id] = Vector2i(4, 20)
	b.side = Unit.Side.ALIEN
	var ai = AI.new()
	var start := a.pos
	for turn in 3:
		a.pips = 4
		a.overwatch = 0
		ai.take_turn(b)
	check(a.pos != start, "a hunting alien doesn't stay put in a dead end")
	check(a.pos.y >= 12 or a.pos.x < 2 or a.pos.x >= 7, "it walks out of the pocket, around the wall toward the soldier")


## Crouching (creator, 2026-12-13): a smaller target, more from cover (even half cover), steadier
## aim, and a standing squadmate fires over a crouched one. It costs pips; moving stands you up.
func test_crouch() -> void:
	var b = blank_battle(20, 20)
	b.map.set_wall_w(Vector2i(10, 5), TacMap.Cover.HALF)
	var s := soldier(b, Vector2i(10, 5))
	var a := soldier(b, Vector2i(4, 5), Unit.Side.ALIEN)
	var open_before: int = b.hit_chance(a, s, "aimed")["total"]
	var aim_before: int = b.hit_chance(s, a, "aimed")["total"]
	var ev: Array = b.crouch(s)
	check(not ev.is_empty() and s.crouched and s.pips == Unit.MAX_PIPS - Battle.CROUCH_COST, "crouch: costs its pips")
	check(b.crouch(s).is_empty(), "crouch: can't crouch twice")
	var hc: int = b.hit_chance(a, s, "aimed")["total"]
	check(hc == open_before + Battle.CROUCH_SMALLER + Battle.CROUCH_COVER[1], "crouch: smaller target, more from half cover")
	check(b.hit_chance(s, a, "aimed")["total"] == aim_before + Battle.CROUCH_AIM, "crouch: steadier aim")
	# Shooting over: a standing soldier behind a crouched one isn't blocked by it.
	var back := soldier(b, Vector2i(14, 5))
	check(b.friendlies_in_fire_line(back, a.pos).is_empty(), "crouch: a standing soldier fires over a crouched squadmate")
	s.crouched = false
	check(b.friendlies_in_fire_line(back, a.pos).has(s), "crouch: a standing squadmate still blocks the line")
	s.crouched = true
	b.move(s, Vector2i(10, 7))
	check(not s.crouched, "crouch: moving stands you up")


## Materials (creator, 2026-12-13): a wooden fence and a concrete wall don't behave the same, and
## cover shows its damage (health below 1) before it gives way.
func test_materials() -> void:
	var m := TacMap.new(6, 6)
	m.set_wall_n(Vector2i(1, 1), TacMap.Cover.HALF, TacMap.Mat.WOOD)
	m.set_wall_n(Vector2i(2, 1), TacMap.Cover.HALF, TacMap.Mat.CONCRETE)
	var wood_hits := 0
	while m.wall_n[m.idx(Vector2i(1, 1))] != TacMap.Cover.NONE and wood_hits < 99:
		m.damage_edge(Vector2i(1, 1), "n", 4)
		wood_hits += 1
	var conc_hits := 0
	while m.wall_n[m.idx(Vector2i(2, 1))] != TacMap.Cover.NONE and conc_hits < 99:
		m.damage_edge(Vector2i(2, 1), "n", 4)
		conc_hits += 1
	check(wood_hits * 3 <= conc_hits, "materials: rifle fire breaks a wooden fence far sooner than a concrete barrier (%d vs %d hits)" % [wood_hits, conc_hits])
	m.set_obj(Vector2i(3, 3), TacMap.Cover.HALF, TacMap.Mat.WOOD)
	m.damage_obj(Vector2i(3, 3), 2)
	var h := m.obj_health(Vector2i(3, 3))
	check(h > 0.0 and h < 1.0, "materials: damaged cover reports what's left")
	check(TacMap.material_damage(TacMap.Mat.WOOD, 12, true) > TacMap.material_damage(TacMap.Mat.WOOD, 12, false), "materials: blasts hurt wood more than bullets")
	var gen: Dictionary = MapGen.generate(11)
	var mats := {}
	var gm: TacMap = gen["map"]
	for i in gm.width * gm.height:
		if gm.wall_n[i] != 0: mats[gm.wall_n_mat[i]] = true
		if gm.wall_w[i] != 0: mats[gm.wall_w_mat[i]] = true
		if gm.obj[i] != 0: mats[gm.obj_mat[i]] = true
	check(mats.size() >= 4 and not mats.has(TacMap.Mat.DEFAULT), "materials: generated maps mix materials (%s)" % str(mats.keys()))


## The Bulwark (creator's pick, 2026-12-13; docs/ALIENS.md §3.3): armoured, and it smashes through
## low walls and wood, glass or brick walls toward the squad; concrete and metal stop it.
func test_bulwark() -> void:
	var b = Battle.new(9, true, [], ["bulwark", "whisperer"])
	var bw = b.units.filter(func(u): return u.kind == "bulwark")[0]
	check(bw.armor > 0 and bw.max_hp > 4, "bulwark: spawns tough and armoured")
	var hp0: int = bw.hp
	b._damage(bw, 3, null)
	check(hp0 - bw.hp == 3 - bw.armor, "bulwark: armour takes some damage off each hit")
	b._damage(bw, 1, null)
	check(hp0 - bw.hp == 3 - bw.armor + 1, "bulwark: a hit always does at least 1")
	# Smashing: a brick room with no door, the Bulwark inside, a soldier it heard outside.
	var c = blank_battle(16, 16)
	for x in range(4, 9):
		c.map.set_wall_n(Vector2i(x, 4), TacMap.Cover.FULL, TacMap.Mat.CONCRETE)
		c.map.set_wall_n(Vector2i(x, 9), TacMap.Cover.FULL, TacMap.Mat.BRICK)
	for y in range(4, 9):
		c.map.set_wall_w(Vector2i(4, y), TacMap.Cover.FULL, TacMap.Mat.CONCRETE)
		c.map.set_wall_w(Vector2i(9, y), TacMap.Cover.FULL, TacMap.Mat.CONCRETE)
	var v := soldier(c, Vector2i(6, 14))
	var a := soldier(c, Vector2i(6, 6), Unit.Side.ALIEN)
	a.kind = "bulwark"
	a.mobility = 3.0
	a.weapon = Battle.WEAPONS["spine_cannon"]
	a.known[v.id] = v.pos
	c.side = Unit.Side.ALIEN
	var ai = AI.new()
	var smashed := false
	for turn in 3:
		a.pips = 4
		for e in ai.take_turn(c):
			if e["type"] == "wall_hit" and e.get("smashed_by", -1) == a.id and e["destroyed"]:
				smashed = true
	check(smashed and a.pos.y >= 9, "bulwark: smashes through the brick wall toward a soldier it knows of")
	check(c.map.wall_n[c.map.idx(Vector2i(6, 4))] == TacMap.Cover.FULL, "bulwark: the concrete wall still stands")
	check(not Pathing.breakable(c.map, Vector2i(6, 4), Vector2i(6, 3)), "bulwark: concrete can't be smashed")
	var Data = load("res://sim/campaign_data.gd")
	check(not Data.alien_mix(1).has("bulwark") and Data.alien_mix(3).count("bulwark") == 2, "bulwark: harder missions mix in Bulwarks")


func blank_battle(w: int = 12, h: int = 12):
	var b = Battle.new(5, false)
	b.map = TacMap.new(w, h)
	return b


func test_los() -> void:
	var m := TacMap.new(10, 10)
	check(Los.has_los(m, Vector2i(0, 0), Vector2i(9, 9)), "LOS on an open map")
	for y in range(10):
		m.set_wall_w(Vector2i(5, y), TacMap.Cover.FULL)
	check(not Los.has_los(m, Vector2i(2, 5), Vector2i(8, 5)), "full wall blocks LOS")
	var m2 := TacMap.new(10, 10)
	for y in range(10):
		m2.set_wall_w(Vector2i(5, y), TacMap.Cover.HALF)
	check(Los.has_los(m2, Vector2i(2, 5), Vector2i(8, 5)), "low wall does not block LOS")
	# Peeking: soldier just behind a wall's end can see down the far side.
	var m3 := TacMap.new(10, 10)
	for y in range(0, 5):
		m3.set_wall_w(Vector2i(5, y), TacMap.Cover.FULL)
	check(Los.has_los(m3, Vector2i(4, 5), Vector2i(8, 2)), "peek around a wall end")
	var m4 := TacMap.new(10, 10)
	m4.set_obj(Vector2i(5, 5), TacMap.Cover.FULL)
	check(not Los.has_los(m4, Vector2i(5, 2), Vector2i(5, 8)), "container blocks LOS")


func test_pathing() -> void:
	var m := TacMap.new(10, 10)
	for y in range(0, 9):
		m.set_wall_w(Vector2i(5, y), TacMap.Cover.FULL)
	var s := Pathing.reachable(m, Vector2i(3, 2), 100.0, {})
	var path := Pathing.path_to(s, Vector2i(7, 2))
	check(not path.is_empty(), "path exists around wall")
	check(s["cost"][Vector2i(7, 2)] > 4.0, "detour costs more than straight line")
	var m2 := TacMap.new(5, 5)
	m2.set_obj(Vector2i(2, 1), TacMap.Cover.HALF)
	check(Pathing.step_cost(m2, Vector2i(1, 1), Vector2i(2, 2), {}) < 0.0, "no diagonal corner cutting past objects")
	var m3 := TacMap.new(5, 5)
	m3.set_wall_w(Vector2i(2, 2), TacMap.Cover.HALF)
	check(is_equal_approx(Pathing.step_cost(m3, Vector2i(1, 2), Vector2i(2, 2), {}), 2.0), "crossing low wall costs 2")
	check(Pathing.pips_for_cost(4.0, 4.0) == 1 and Pathing.pips_for_cost(4.5, 4.0) == 2, "pips per band")


func test_cover() -> void:
	var m := TacMap.new(10, 10)
	m.set_wall_n(Vector2i(5, 5), TacMap.Cover.HALF)  # low wall on the north side of (5,5)
	var c := CoverCalc.cover_against(m, Vector2i(5, 5), Vector2i(5, 0))
	check(c["cover"] == TacMap.Cover.HALF and not c["flanked"], "half cover faces attacker to the north")
	var f := CoverCalc.cover_against(m, Vector2i(5, 5), Vector2i(9, 5))
	check(f["cover"] == TacMap.Cover.NONE and f["flanked"], "attacker to the east flanks")
	m.set_obj(Vector2i(6, 5), TacMap.Cover.FULL)
	check(CoverCalc.cover_against(m, Vector2i(5, 5), Vector2i(9, 5))["cover"] == TacMap.Cover.FULL, "adjacent container gives full cover")


func test_hit_chance() -> void:
	var b = blank_battle()
	var a := soldier(b, Vector2i(5, 9))
	var e := soldier(b, Vector2i(5, 3), Unit.Side.ALIEN)
	b.map.set_wall_n(Vector2i(5, 4), TacMap.Cover.HALF)  # cover on the south side of the alien
	var hc: Dictionary = b.hit_chance(a, e, "aimed")
	var sum := 0
	for p in hc["parts"]:
		sum += p[1]
	check(hc["total"] == clampi(sum, 0, 100), "hit chance equals the sum of its parts")
	var labels: Array = hc["parts"].map(func(p): return p[0])
	check(labels.has("Half cover"), "cover appears in the breakdown")
	check(b.hit_chance(a, e, "snap")["total"] < hc["total"], "snap shot is less accurate than aimed")


func test_move_pips() -> void:
	var b = blank_battle()
	var a := soldier(b, Vector2i(0, 5))
	b._begin_side(Unit.Side.VIGIL)
	b.move(a, Vector2i(5, 5))
	check(a.pos == Vector2i(5, 5) and a.pips == 2, "5 tiles at band 4 costs 2 pips")
	b.move(a, Vector2i(11, 5))
	check(a.pos == Vector2i(5, 5), "cannot move beyond remaining pips")


func test_overwatch() -> void:
	var b = blank_battle(16, 16)
	var a := soldier(b, Vector2i(8, 14))
	var e := soldier(b, Vector2i(8, 2), Unit.Side.ALIEN)
	e.vision = 20.0
	b._begin_side(Unit.Side.VIGIL)
	b.set_overwatch(a)
	check(a.overwatch == 4, "overwatch reserves remaining pips")
	b._begin_side(Unit.Side.ALIEN)
	var ev: Array = b.move(e, Vector2i(8, 6))
	var reactions := ev.filter(func(x): return x["type"] == "reaction")
	check(not reactions.is_empty(), "moving in view triggers reaction fire")
	check(a.overwatch < 4, "reaction shot consumes an overwatch pip")


func test_check_fire() -> void:
	var b = blank_battle(16, 16)
	var a := soldier(b, Vector2i(8, 14))
	var mate := soldier(b, Vector2i(8, 4))  # beyond where the alien will step: right in the overshoot
	var e := soldier(b, Vector2i(8, 1), Unit.Side.ALIEN)
	e.vision = 20.0
	check(b.friendlies_in_fire_line(a, Vector2i(8, 6)).has(mate), "squadmate behind the target is in the line of fire")
	check(b.friendlies_in_fire_line(a, Vector2i(2, 9)).is_empty(), "a shot elsewhere is clear")
	b._begin_side(Unit.Side.VIGIL)
	b.set_overwatch(a)
	b._begin_side(Unit.Side.ALIEN)
	var ev: Array = b.move(e, Vector2i(8, 3))
	check(ev.filter(func(x): return x["type"] == "reaction").is_empty(), "overwatch holds fire with a squadmate in the line")
	check(ev.filter(func(x): return x["type"] == "check_fire").size() == 1, "held fire is reported once per move")
	check(a.overwatch == 4, "holding fire keeps the overwatch pips")
	# Full cover between the shooter's line and the mate protects them, so overwatch is free to fire.
	var b2 = blank_battle(16, 16)
	var s2 := soldier(b2, Vector2i(8, 14))
	var mate2 := soldier(b2, Vector2i(8, 4))
	for x in range(5, 12):
		b2.map.set_wall_n(Vector2i(x, 5), TacMap.Cover.FULL)
	check(not b2.friendlies_in_fire_line(s2, Vector2i(8, 7)).has(mate2), "a full wall shields a squadmate from strays")


func test_contact_stops_move() -> void:
	var b = blank_battle(20, 20)
	var a := soldier(b, Vector2i(2, 18))
	a.vision = 8.0
	var e := soldier(b, Vector2i(2, 4), Unit.Side.ALIEN)
	b._begin_side(Unit.Side.VIGIL)
	b.update_vision()
	check(not b.vigil_visible.has(e.pos), "alien starts out of sight")
	var ev: Array = b.move(a, Vector2i(2, 9))
	var spotted := ev.filter(func(x): return x["type"] == "spotted")
	check(spotted.size() == 1 and spotted[0]["interrupted"], "new contact interrupts the move")
	check(a.pos == Vector2i(2, 12), "soldier stops on the first tile with sight (8 tiles)")
	check(a.pips == 2, "pips charged only for distance travelled (6 tiles = 2 pips)")
	# Moving again with the alien already in sight does not interrupt.
	var ev2: Array = b.move(a, Vector2i(3, 11))
	check(ev2.filter(func(x): return x["type"] == "spotted").is_empty() and a.pos == Vector2i(3, 11), "known contact does not interrupt")


func test_banked_movement() -> void:
	var b = blank_battle(20, 20)
	var a := soldier(b, Vector2i(2, 10))  # mobility 4
	a.vision = 3.0
	soldier(b, Vector2i(19, 0), Unit.Side.ALIEN)  # far away, keeps the battle running
	b._begin_side(Unit.Side.VIGIL)
	b.move(a, Vector2i(4, 10))
	check(a.pips == 3 and is_equal_approx(a.move_credit, 2.0), "2 tiles costs 1 pip and banks 2 tiles")
	check(b.pips_for_move(a, 2.0) == 0, "resuming within the band is free")
	b.move(a, Vector2i(6, 10))
	check(a.pips == 3 and is_equal_approx(a.move_credit, 0.0), "second 2-tile move uses the banked tiles")
	b.move(a, Vector2i(11, 10))
	check(a.pips == 1 and is_equal_approx(a.move_credit, 3.0), "5 tiles costs 2 pips, banks 3")
	b.set_overwatch(a)
	check(a.move_credit == 0.0, "overwatch forfeits banked movement")
	# The interrupted-move case from play: stopped by contact, then finishing the same band costs nothing more.
	var b2 = blank_battle(20, 20)
	var s := soldier(b2, Vector2i(2, 18))
	s.vision = 8.0
	soldier(b2, Vector2i(2, 7), Unit.Side.ALIEN)
	b2._begin_side(Unit.Side.VIGIL)
	b2.update_vision()
	b2.move(s, Vector2i(2, 14))
	check(s.pos == Vector2i(2, 15) and s.pips == 3, "contact stops the soldier after 3 tiles for 1 pip")
	b2.move(s, Vector2i(2, 14))
	check(s.pos == Vector2i(2, 14) and s.pips == 3, "finishing the original 4-tile move costs no extra pip")


## Creator playtest, 2026-12-14: "I fired through one and it didn't break." A round through a
## window shatters the pane, hit or miss; the sill stays as low cover of the wall's material.
func test_window_shatters() -> void:
	for aim in [100, 0]:
		var b = blank_battle(16, 16)
		var a := soldier(b, Vector2i(8, 14))
		a.aim = aim
		var e := soldier(b, Vector2i(8, 6), Unit.Side.ALIEN)
		for x in range(5, 12):  # wide enough that a stray round crosses it too
			b.map.set_window(Vector2i(x, 10), "n", TacMap.Mat.CONCRETE)
		b._begin_side(Unit.Side.VIGIL)
		var shattered := false
		for x in b.shoot(a, e, "snap"):
			if x["type"] == "window_shatter":
				shattered = true
		var k: int = -1
		for x in range(5, 12):
			if b.map.wall_n_mat[b.map.idx(Vector2i(x, 10))] != TacMap.Mat.GLASS:
				k = b.map.idx(Vector2i(x, 10))
		check(shattered, "window: a %s through it shatters the pane" % ("hit" if aim == 100 else "miss"))
		check(k >= 0 and b.map.wall_n[k] == TacMap.Cover.HALF and b.map.wall_n_mat[k] == TacMap.Mat.CONCRETE, "window: the sill stays as concrete half cover")
	var g = blank_battle(16, 16)
	g.map.set_window(Vector2i(3, 3), "w", TacMap.Mat.BRICK)
	check(g._terrain_edge(Vector2i(3, 3), "w", 999, true, true)["type"] == "wall_hit" and g.map.wall_w[g.map.idx(Vector2i(3, 3))] == TacMap.Cover.NONE, "window: a Bulwark takes pane and sill together")


func test_stray_destroys_terrain() -> void:
	var b = blank_battle(16, 16)
	var a := soldier(b, Vector2i(8, 14))
	a.aim = 0  # always miss
	var e := soldier(b, Vector2i(8, 6), Unit.Side.ALIEN)
	b.map.set_wall_n(Vector2i(8, 7), TacMap.Cover.HALF)
	b.map.set_wall_n(Vector2i(8, 6), TacMap.Cover.FULL)
	var destroyed := false
	for i in range(40):
		b._begin_side(Unit.Side.VIGIL)
		for x in b.shoot(a, e, "snap"):
			if x["type"] == "wall_hit" and x["destroyed"]:
				destroyed = true
	check(destroyed, "missed shots chip away and destroy cover")
	check(e.alive, "zero-chance shots never hit the target")


func test_grenade() -> void:
	var b = blank_battle(16, 16)
	var a := soldier(b, Vector2i(8, 14))
	a.grenades = 1
	var e := soldier(b, Vector2i(8, 8), Unit.Side.ALIEN)
	b.map.set_obj(Vector2i(9, 8), TacMap.Cover.HALF)
	b._begin_side(Unit.Side.VIGIL)
	var ev: Array = b.grenade(a, Vector2i(8, 8))
	check(ev.any(func(x): return x["type"] == "damage" and x["unit"] == e.id), "grenade damages units in radius")
	check(b.map.obj_at(Vector2i(9, 8)) == TacMap.Cover.NONE, "grenade destroys a crate")
	check(a.grenades == 0, "grenade is consumed")


func test_melee_once() -> void:
	var b = blank_battle()
	var v := soldier(b, Vector2i(5, 5))
	var r := soldier(b, Vector2i(5, 6), Unit.Side.ALIEN)
	r.weapon = Battle.WEAPONS["claws"]
	b._begin_side(Unit.Side.ALIEN)
	b.shoot(r, v, "melee")
	check(r.pips == 0, "a melee strike ends the attacker's turn")
	check(b.shoot(r, v, "melee").is_empty(), "no second strike in the same turn")


func test_mapgen_connected() -> void:
	var ok := true
	for s in range(1, 21):
		var g := MapGen.generate(s)
		if g.is_empty():
			ok = false
			continue
		var reach: Dictionary = Pathing.reachable(g["map"], g["vigil_spawns"][0], 9999.0, {})["cost"]
		for t in g["alien_spawns"]:
			if not reach.has(t):
				ok = false
	check(ok, "generated maps are connected for 20 seeds")


func test_determinism() -> void:
	var b1 = Battle.new(42)
	var b2 = Battle.new(42)
	check(b1.map.wall_n == b2.map.wall_n and b1.map.obj == b2.map.obj, "same seed, same map")
	b1.ai_driver = AI.new()
	b2.ai_driver = AI.new()
	var e1: Array = []
	var e2: Array = []
	for i in range(4):
		e1.append_array(b1.end_turn())
		e2.append_array(b2.end_turn())
	check(str(e1) == str(e2), "same seed and commands, same events")


func test_full_games() -> void:
	# Soldiers advance and shoot whatever they see; aliens use the AI. Must run to completion without errors.
	var finished := 0
	var t0 := Time.get_ticks_msec()
	var slowest := 0
	for s in range(1, 6):
		var b = Battle.new(s)
		b.ai_driver = AI.new()
		for turn in range(40):
			if b.winner != -1:
				break
			for u in b.living(Unit.Side.VIGIL):
				var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
				if not targets.is_empty():
					b.shoot(u, targets[0], "aimed")
				else:
					var search: Dictionary = b.reachable_for(u, 2)
					var best = u.pos
					for t in search["cost"]:
						if t.y < best.y:
							best = t
					b.move(u, best)
					targets = b.living(Unit.Side.ALIEN).filter(func(a): return b.can_see(u, a.pos))
					if not targets.is_empty() and u.pips >= 1:
						b.shoot(u, targets[0], "snap")
			var ts := Time.get_ticks_msec()
			b.end_turn()
			slowest = max(slowest, Time.get_ticks_msec() - ts)
		if b.winner != -1:
			finished += 1
	print("full games: %d/5 finished, slowest alien turn %d ms, total %d ms" % [finished, slowest, Time.get_ticks_msec() - t0])
	check(finished >= 3, "most simulated games reach a result")
	check(slowest < 3000, "alien turns stay under the 3 s budget")


## Plays a scripted battle, writes its log the way the playtest recorder does, then replays it.
func _scripted_battle(seed: int, turns: int, squad: Array = []):
	var b = Battle.new(seed, true, squad)
	b.ai_driver = AI.new()
	for turn in range(turns):
		if b.winner != -1:
			break
		for u in b.living(Unit.Side.VIGIL):
			var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
			if not targets.is_empty():
				b.shoot(u, targets[0], "snap")
			var search: Dictionary = b.reachable_for(u, 1)
			var best = u.pos
			for t in search["cost"]:
				if t.y < best.y:
					best = t
			b.move(u, best)
			if u.alive and u.grenades > 0 and turn == 2:
				b.grenade(u, u.pos + Vector2i(0, -4))
			if u.alive and u.pips > 0 and turn % 2 == 1:
				b.set_overwatch(u)
		b.end_turn()
	return b


func _log_text(b, end := true) -> String:
	var lines: Array = [Replay.header_line(b)]
	for i in range(b.command_log.size()):
		lines.append(Replay.cmd_line(i, b.command_log[i]))
	if end:
		lines.append(JSON.stringify({"type": "end", "reason": "game_over", "digest": Replay.digest(b)}))
	return "\n".join(lines)


func test_replay_round_trip() -> void:
	var all_ok := true
	var total := 0
	for seed in [3, 11, 42]:
		var b = _scripted_battle(seed, 30)
		total += b.command_log.size()
		var r: Dictionary = Replay.verify(Replay.parse(_log_text(b)))
		if not r["ok"]:
			print("  seed %d: %s" % [seed, r["error"]])
			all_ok = false
	check(all_ok and total > 50, "replaying a recorded log reaches the identical final state (%d commands)" % total)

	var b2 = _scripted_battle(5, 6)
	var log2 := Replay.parse(_log_text(b2))
	var mid: Dictionary = Replay.play(log2, 10)
	check(mid["applied"] == 10 and mid["error"] == "", "a replay can stop at a recorded moment")
	check(Replay.verify(Replay.parse(_log_text(b2, false)))["ok"], "a log with no end record (crash) still replays")

	# Tamper with the first Vigil move: the replay must report where it stopped matching.
	for i in range(log2["commands"].size()):
		var c: Array = log2["commands"][i]
		if c[0] == "move" and b2.units[c[1]].side == Unit.Side.VIGIL:
			log2["commands"][i] = ["move", c[1], b2.units[c[1]].pos]
			break
	check(not Replay.verify(log2)["ok"], "a tampered log is reported as diverging")
	# A roster squad (ROADMAP §5 squad input) must ride in the header, or the replay rebuilds the default squad.
	var roster = Roster.new(9)
	var ids: Array = roster.available().slice(0, 4).map(func(s): return s["id"])
	var b3 = _scripted_battle(9, 30, roster.squad_for(ids))
	var log3 := Replay.parse(_log_text(b3))
	var r3: Dictionary = Replay.verify(log3)
	var names_match := true
	for i in range(ids.size()):
		names_match = names_match and r3["battle"].units[i].roster_id == ids[i] and r3["battle"].units[i].name == b3.units[i].name
	check(r3["ok"] and names_match and b3.command_log.size() > 20, "a roster-squad battle replays to the identical final state (%d commands)%s" % [b3.command_log.size(), "" if r3["ok"] else ": " + r3["error"]])
	log3["header"].erase("squad")
	check(not Replay.verify(log3)["ok"], "the same log without its squad is reported as diverging")
	var v2i = Replay.decode(JSON.parse_string(JSON.stringify(Replay.encode(["move", 2, Vector2i(3, -4)]))))
	check(v2i == ["move", 2, Vector2i(3, -4)], "commands survive the JSON encoding")
