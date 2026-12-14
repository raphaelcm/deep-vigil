extends RefCounted
## The tactical simulation.
## Reads: commands (move, shoot, grenade, overwatch, take_off, end_turn).
## Writes: battle state, and returns an ordered event list for each command.
## Does NOT touch: rendering, input, or the scene tree.

const TacMap = preload("res://sim/tac_map.gd")
const Unit = preload("res://sim/unit.gd")
const Los = preload("res://sim/los.gd")
const Pathing = preload("res://sim/pathing.gd")
const CoverCalc = preload("res://sim/cover.gd")
const MapGen = preload("res://sim/map_gen.gd")

const COVER_PENALTY := {0: 0, 1: -20, 2: -40}
const RANGE_PENALTY_PER_TILE := 3
const GRAZE_BAND := 10
const FLANK_BONUS := 10
const STRAY_HIT_UNIT := 0.35
const STRAY_SPREAD := 1.0       # a miss deviates up to this many tiles sideways at the target
const STRAY_OVERSHOOT := 8.0    # and flies this far past it
const FIRE_LINE_RAYS := 9       # rays sampled across the spread when asking "who could a miss hit?"
const STRAY_HIT_HALF := 0.5
# Crouching (creator, 2026-12-13). Playtest numbers: first guesses, to be judged in play.
const CROUCH_COST := 1                     # pips to crouch; standing up is part of moving
const CROUCH_SMALLER := -10                # shooting at a crouched target
const CROUCH_COVER := {1: -15, 2: -10}     # extra protection a crouched target gets from cover
const CROUCH_AIM := 10                     # a crouched shooter's steadier aim

const WEAPONS := {
	"rifle": {"name": "VR-7 rifle", "dmg": [3, 5], "optimal": 10, "snap": -10, "aimed": 10, "noise": 12, "terrain": 4},
	"lmg": {"name": "VG-3 machine gun", "dmg": [4, 6], "optimal": 8, "snap": -15, "aimed": 5, "noise": 14, "terrain": 6},
	"marksman": {"name": "VM-9 marksman rifle", "dmg": [4, 6], "optimal": 16, "snap": -20, "aimed": 20, "noise": 12, "terrain": 4},
	"biolauncher": {"name": "bio-launcher", "dmg": [2, 4], "optimal": 9, "snap": -5, "aimed": 10, "noise": 6, "terrain": 3},
	"spine_cannon": {"name": "spine cannon", "dmg": [4, 6], "optimal": 8, "snap": -10, "aimed": 5, "noise": 16, "terrain": 8},
	"claws": {"name": "claws", "dmg": [3, 5], "melee": true, "acc": 80, "noise": 2, "terrain": 0},
}
const GRENADE := {"name": "frag grenade", "dmg": [3, 5], "radius": 2.0, "range": 10.0, "noise": 20, "terrain": 12}

const DEFAULT_ALIENS := ["whisperer", "whisperer", "rattler", "whisperer", "rattler", "whisperer"]

const SOLDIER_NAMES := ["Okafor", "Lindqvist", "Reyes", "Tanaka", "Moreau", "Kowalski", "Haddad", "Novak",
	"Mbeki", "Sato", "Ferreira", "Ivanova", "Brennan", "Castillo", "Adeyemi", "Larsen"]
const CALLSIGNS := ["Moth", "Deacon", "Sparrow", "Tinker", "Ghost", "Brick", "Halo", "Saint", "Rook", "Wick"]

var map: TacMap
var units: Array = []
var rng := RandomNumberGenerator.new()
var seed_value: int
var turn: int = 1
var side: int = Unit.Side.VIGIL
var winner: int = -1
var command_log: Array = []
var squad_records: Array = []        # the squad input as given (copy); [] for the default squad. Replay headers record it.
var alien_kinds: Array = []          # the alien input as given (copy); [] for the default six. Replay headers record it.
## Evac zones, as data. Each: {"id": String, "kind": String, "tiles": Array[Vector2i], "open": bool}.
## kind says how the zone extracts. Today the only kind is "craft": a landed Vigil craft whose tiles are its
## inside; take_off() extracts whatever is inside and ends the mission (creator, 2026-12-13). The one zone is
## the dropship the squad landed in (id "dropship", around the spawns). A later "rope" kind (a hovering ship
## pulling soldiers up one at a time) would extract per soldier. Where a zone is (at the start, distant) and
## whether it is usable yet (`open`: a zone to clear or create) are separate from its kind.
var evac_zones: Array = []
var vigil_visible: Dictionary = {}   # tiles currently seen by Vigil
var vigil_seen: Dictionary = {}      # tiles ever seen by Vigil (remembered)
var ai_driver = null                 # set by the owner: object with take_turn(battle) -> Array
var _los_cache: Dictionary = {}      # tile-pair key -> bool, valid for _los_rev
var _los_rev: int = -1
var _vis_cache: Dictionary = {}      # unit id -> [pos, revision, tiles]


## squad: optional combat records from Roster.squad_for (ROADMAP §5). Empty spawns the default squad.
## aliens: optional alien kinds to spawn, in spawn order ("whisperer" | "rattler"), at most 8 (the map's
## alien spawn points). Empty spawns DEFAULT_ALIENS. The caller (campaign/balance) decides what a tier means.
func _init(seed: int = 1, setup_units: bool = true, squad: Array = [], aliens: Array = []) -> void:
	seed_value = seed
	rng.seed = seed
	squad_records = squad.duplicate(true)
	alien_kinds = aliens.duplicate()
	if setup_units:
		var gen := MapGen.generate(seed)
		map = gen["map"]
		if squad.is_empty():
			_spawn_squad(gen["vigil_spawns"])
		else:
			_spawn_roster_squad(gen["vigil_spawns"], squad)
		_spawn_aliens(gen["alien_spawns"], DEFAULT_ALIENS if aliens.is_empty() else aliens)
		evac_zones = [dropship_zone(map, gen["vigil_spawns"])]
		_begin_side(Unit.Side.VIGIL)
		update_vision()


# ---------------------------------------------------------------- setup

func add_unit(u: Unit) -> Unit:
	u.id = units.size()
	u.hp_start = u.hp
	units.append(u)
	return u


func _spawn_squad(spawns: Array) -> void:
	var roles := [["Rifleman", "rifle"], ["Rifleman", "rifle"], ["Gunner", "lmg"], ["Marksman", "marksman"]]
	var names := SOLDIER_NAMES.duplicate()
	for i in range(4):
		var u := Unit.new()
		u.side = Unit.Side.VIGIL
		u.kind = "soldier"
		u.role = roles[i][0]
		var surname: String = names.pop_at(rng.randi_range(0, names.size() - 1))
		u.name = "%s \"%s\"" % [surname, CALLSIGNS[rng.randi_range(0, CALLSIGNS.size() - 1)]]
		u.pos = spawns[i]
		u.max_hp = rng.randi_range(7, 9)
		u.hp = u.max_hp
		u.aim = rng.randi_range(60, 72) + (6 if u.role == "Marksman" else 0) - (4 if u.role == "Gunner" else 0)
		u.mobility = 4.0 + rng.randi_range(0, 2) * 0.5
		u.reactions = rng.randi_range(35, 60)
		u.vision = 16.0
		u.weapon = WEAPONS[roles[i][1]]
		u.grenades = 1
		add_unit(u)


## Builds soldiers from roster combat records. Reads only the fields Roster.squad_for writes; draws no RNG.
func _spawn_roster_squad(spawns: Array, squad: Array) -> void:
	assert(squad.size() <= spawns.size(), "squad larger than the map's spawn points")
	for i in range(squad.size()):
		var r: Dictionary = squad[i]
		var u := Unit.new()
		u.side = Unit.Side.VIGIL
		u.kind = "soldier"
		u.roster_id = r["roster_id"]
		u.name = r["name"]
		u.role = r["role"]
		u.pos = spawns[i]
		u.max_hp = r["max_hp"]
		u.hp = u.max_hp
		u.aim = r["aim"]
		u.mobility = r["mobility"]
		u.reactions = r["reactions"]
		u.vision = 16.0
		u.weapon = WEAPONS[r["weapon"]]
		u.grenades = 1
		add_unit(u)


func _spawn_aliens(spawns: Array, kinds: Array) -> void:
	assert(kinds.size() <= spawns.size(), "more aliens than the map's alien spawn points")
	for i in range(kinds.size()):
		var u := Unit.new()
		u.side = Unit.Side.ALIEN
		u.kind = kinds[i]
		u.pos = spawns[i]
		u.home = spawns[i]
		if u.kind == "whisperer":
			u.role = "Whisperer"
			u.name = "Whisperer"
			u.max_hp = 4
			u.aim = 58
			u.mobility = 4.0
			u.reactions = 40
			u.vision = 16.0
			u.weapon = WEAPONS["biolauncher"]
		elif u.kind == "bulwark":  # docs/ALIENS.md §3.3. Playtest numbers.
			u.role = "Bulwark"
			u.name = "Bulwark"
			u.max_hp = 12
			u.armor = 2
			u.aim = 55
			u.mobility = 3.0
			u.reactions = 35
			u.vision = 14.0
			u.weapon = WEAPONS["spine_cannon"]
		else:
			u.role = "Rattler"
			u.name = "Rattler"
			u.max_hp = 7
			u.aim = 0
			u.mobility = 6.0
			u.reactions = 60
			u.vision = 10.0
			u.weapon = WEAPONS["claws"]
		u.hp = u.max_hp
		add_unit(u)


## The craft the squad landed in: every walkable tile in the box around the spawn points, grown by one.
## Draws no RNG, so adding it changed no existing battle.
static func dropship_zone(m: TacMap, spawns: Array) -> Dictionary:
	var lo: Vector2i = spawns[0]
	var hi: Vector2i = spawns[0]
	for t in spawns:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	var tiles: Array = []
	for y in range(lo.y - 1, hi.y + 2):
		for x in range(lo.x - 1, hi.x + 2):
			var t := Vector2i(x, y)
			if m.in_bounds(t) and m.walkable(t):
				tiles.append(t)
	return {"id": "dropship", "kind": "craft", "tiles": tiles, "open": true}


# ---------------------------------------------------------------- queries

## The open evac zone containing this tile, or {} if none.
func evac_zone_at(t: Vector2i) -> Dictionary:
	for z in evac_zones:
		if z["open"] and z["tiles"].has(t):
			return z
	return {}


## Whether this soldier is inside an open craft (would leave with it).
func is_aboard(u: Unit) -> bool:
	if not u.on_map() or u.side != Unit.Side.VIGIL:
		return false
	var z := evac_zone_at(u.pos)
	return not z.is_empty() and z["kind"] == "craft"


## Whether the craft can take off now: Vigil's turn, mission running, at least one soldier aboard.
## Costs no pips: it is the craft's act, not a soldier's.
func can_take_off() -> bool:
	return winner == -1 and side == Unit.Side.VIGIL and living(Unit.Side.VIGIL).any(func(u): return is_aboard(u))


func unit_at(t: Vector2i) -> Unit:
	for u in units:
		if u.on_map() and u.pos == t:
			return u
	return null


func living(s: int) -> Array:
	return units.filter(func(u): return u.on_map() and u.side == s)


func occupied_except(u: Unit) -> Dictionary:
	var out := {}
	for o in units:
		if o.on_map() and o != u:
			out[o.pos] = true
	return out


## Tiles reachable with the given number of pips (default: all remaining) plus any banked movement.
func reachable_for(u: Unit, pips: int = -1) -> Dictionary:
	var p := u.pips if pips < 0 else pips
	return Pathing.reachable(map, u.pos, p * u.mobility + u.move_credit, occupied_except(u), u.kind == "bulwark")


## Pips a move of this many tiles would cost. Each movement pip buys a full band (Mobility tiles);
## tiles already bought but not walked (move_credit) are used first.
func pips_for_move(u: Unit, cost: float) -> int:
	return Pathing.pips_for_cost(maxf(0.0, cost - u.move_credit), u.mobility)


## Charges a walked distance: spends banked tiles first, then whole pips, and banks the remainder.
func _charge_move(u: Unit, walked: float) -> void:
	if walked <= u.move_credit + 0.0001:
		u.move_credit = maxf(0.0, u.move_credit - walked)
		return
	var need := pips_for_move(u, walked)
	u.move_credit = need * u.mobility - (walked - u.move_credit)
	u.pips = max(0, u.pips - need)


## Cached line of sight between two tiles. The cache is dropped whenever map geometry changes.
func los(a: Vector2i, b: Vector2i) -> bool:
	if _los_rev != map.revision:
		_los_cache.clear()
		_los_rev = map.revision
	var ia := map.idx(a)
	var ib := map.idx(b)
	var key := (mini(ia, ib) << 16) | maxi(ia, ib)
	if _los_cache.has(key):
		return _los_cache[key]
	var r := Los.has_los(map, a, b) or Los.has_los(map, b, a)
	_los_cache[key] = r
	return r


func can_see_from(from: Vector2i, t: Vector2i, vision: float) -> bool:
	return map.in_bounds(t) and Los.dist(from, t) <= vision and los(from, t)


func can_see(viewer: Unit, t: Vector2i) -> bool:
	return can_see_from(viewer.pos, t, viewer.vision)


func visible_from(u: Unit) -> Array:
	var c = _vis_cache.get(u.id)
	if c != null and c[0] == u.pos and c[1] == map.revision:
		return c[2]
	var out: Array = []
	var r := int(ceil(u.vision))
	for y in range(u.pos.y - r, u.pos.y + r + 1):
		for x in range(u.pos.x - r, u.pos.x + r + 1):
			var t := Vector2i(x, y)
			if can_see_from(u.pos, t, u.vision):
				out.append(t)
	_vis_cache[u.id] = [u.pos, map.revision, out]
	return out


func visible_to_vigil(u: Unit) -> bool:
	return u.side == Unit.Side.VIGIL or vigil_visible.has(u.pos)


## Honest hit chance with its full breakdown: {"total": int, "parts": [[label, value], ...], "cover": int, "flanked": bool}
func hit_chance(shooter: Unit, target: Unit, mode: String = "aimed", reaction: bool = false, from_tile = null) -> Dictionary:
	var src: Vector2i = shooter.pos if from_tile == null else from_tile
	var parts: Array = []
	var w := shooter.weapon
	if w.get("melee", false):
		parts.append(["Claws", w["acc"]])
	else:
		parts.append(["Aim", shooter.aim])
		parts.append(["Snap shot" if mode == "snap" else "Aimed shot", w["snap"] if mode == "snap" else w["aimed"]])
		var d := Los.dist(src, target.pos)
		if d > w["optimal"]:
			parts.append(["Range", -int(round((d - w["optimal"]) * RANGE_PENALTY_PER_TILE))])
	var cov := CoverCalc.cover_against(map, target.pos, src)
	if cov["cover"] != TacMap.Cover.NONE and not w.get("melee", false):
		parts.append(["Full cover" if cov["cover"] == TacMap.Cover.FULL else "Half cover", COVER_PENALTY[cov["cover"]]])
		if target.crouched:
			parts.append(["Crouched in cover", CROUCH_COVER[cov["cover"]]])
	if target.crouched and not w.get("melee", false):
		parts.append(["Crouched target", CROUCH_SMALLER])
	if shooter.crouched and not w.get("melee", false):
		parts.append(["Crouched, steady aim", CROUCH_AIM])
	if cov["flanked"] and not w.get("melee", false):
		parts.append(["Flanked", FLANK_BONUS])
	if reaction:
		parts.append(["Reaction shot", -(25 - shooter.reactions / 4)])
	var total := 0
	for p in parts:
		total += p[1]
	return {"total": clampi(total, 0, 100), "parts": parts, "cover": cov["cover"], "flanked": cov["flanked"]}


static func shot_cost(mode: String) -> int:
	return 1 if mode == "snap" else 2


# ---------------------------------------------------------------- commands

## Moves a unit along the cheapest path. Pips are charged for the distance actually travelled.
## The move stops early when the mover makes NEW contact: for Vigil, an alien the squad could not
## see when the move began; for aliens, a soldier this alien neither saw nor knew about.
## Events: "move" segments, "spotted" (mover saw new enemies), "revealed" (an alien came into Vigil's view),
## and any reaction fire.
func move(u: Unit, dest: Vector2i) -> Array:
	var ev: Array = []
	if not _can_act(u):
		return ev
	var search := reachable_for(u)
	var path := Pathing.path_to(search, dest)
	if path.is_empty():
		return ev
	var cost: float = search["cost"][dest]
	if pips_for_move(u, cost) > u.pips:
		return ev
	command_log.append(["move", u.id, dest])
	u.crouched = false
	var start := u.pos
	var known_enemies := _enemies_known_to(u)
	var was_revealed := u.side == Unit.Side.ALIEN and vigil_visible.has(u.pos)
	var segment: Array = [u.pos]
	var held_logged := {}
	for step in path:
		if absi(step.x - u.pos.x) + absi(step.y - u.pos.y) == 1 and map.edge_between(u.pos, step) != TacMap.Cover.NONE:
			# A Bulwark smashes through the wall in its way (only a breaker's path crosses one it can't step over).
			if map.edge_between(u.pos, step) == TacMap.Cover.FULL or u.kind == "bulwark":
				if segment.size() > 1:
					ev.append({"type": "move", "unit": u.id, "path": segment.duplicate()})
					segment = [u.pos]
				var k := map.edge_key(u.pos, step)
				var smash := _terrain_edge(k[0], k[1], 999, true, true)
				smash["smashed_by"] = u.id
				ev.append(smash)
		u.pos = step
		segment.append(step)
		if u.side == Unit.Side.VIGIL:
			update_vision()
		elif not was_revealed and vigil_visible.has(u.pos):
			was_revealed = true
			ev.append({"type": "move", "unit": u.id, "path": segment.duplicate()})
			segment = [u.pos]
			ev.append({"type": "revealed", "unit": u.id})
		var rw := _reaction_watchers(u)
		var watchers: Array = rw[0]
		for h in rw[1]:
			var key := "%d>%d" % [h[0].id, u.id]
			if not held_logged.has(key):
				held_logged[key] = true
				if segment.size() > 1:
					ev.append({"type": "move", "unit": u.id, "path": segment.duplicate()})
					segment = [u.pos]
				ev.append({"type": "check_fire", "unit": h[0].id, "target": u.id, "at": u.pos, "friendlies": h[1].map(func(f): return f.id)})
		if not watchers.is_empty():
			ev.append({"type": "move", "unit": u.id, "path": segment.duplicate()})
			segment = [u.pos]
			for w in watchers:
				if not u.on_map():
					break
				w.overwatch -= 1
				ev.append({"type": "reaction", "unit": w.id, "target": u.id})
				ev.append_array(_resolve_shot(w, u, "snap", true))
			if not u.on_map():
				break
		var fresh := _new_contacts(u, known_enemies)
		if not fresh.is_empty():
			if segment.size() > 1:
				ev.append({"type": "move", "unit": u.id, "path": segment.duplicate()})
			segment = [u.pos]
			ev.append({"type": "spotted", "unit": u.id, "enemies": fresh, "interrupted": step != dest})
			if u.side == Unit.Side.ALIEN:
				for id in fresh:
					u.known[id] = units[id].pos
				u.awareness = Unit.Awareness.ENGAGED
			break
	if segment.size() > 1:
		ev.append({"type": "move", "unit": u.id, "path": segment})
	if u.pos != start:
		_charge_move(u, search["cost"].get(u.pos, cost))
	if u.on_map():
		ev.append_array(_noise(u.pos, 3, u))
	update_vision()
	ev.append_array(_check_winner())
	return ev


## Enemy ids this unit's side already has contact with (for Vigil: squad sight; for an alien: its own sight and memory).
func _enemies_known_to(u: Unit) -> Dictionary:
	var out := {}
	for e in units:
		if not e.on_map() or e.side == u.side:
			continue
		if u.side == Unit.Side.VIGIL:
			if vigil_visible.has(e.pos):
				out[e.id] = true
		elif u.known.has(e.id) or can_see(u, e.pos):
			out[e.id] = true
	return out


func _new_contacts(u: Unit, known_enemies: Dictionary) -> Array:
	var out: Array = []
	for e in units:
		if e.on_map() and e.side != u.side and not known_enemies.has(e.id) and can_see(u, e.pos):
			out.append(e.id)
	return out


## Enemies this unit can currently see (for Vigil, only aliens the squad can see).
func enemies_in_sight(u: Unit) -> Array:
	return units.filter(func(e): return e.on_map() and e.side != u.side and can_see(u, e.pos))


func shoot(u: Unit, target: Unit, mode: String = "aimed") -> Array:
	var ev: Array = []
	if not _can_act(u) or not target.on_map() or target.side == u.side:
		return ev
	if u.is_melee():
		if Los.dist(u.pos, target.pos) > 1.5 or u.pips < 1:
			return ev
		command_log.append(["melee", u.id, target.id])
		u.pips = 0  # a melee strike ends the attacker's turn
		u.move_credit = 0.0
		ev.append_array(_resolve_shot(u, target, "melee", false))
	else:
		var cost := shot_cost(mode)
		if u.pips < cost or not can_see(u, target.pos):
			return ev
		command_log.append(["shoot", u.id, target.id, mode])
		u.pips -= cost
		ev.append_array(_resolve_shot(u, target, mode, false))
	update_vision()
	ev.append_array(_check_winner())
	return ev


func grenade(u: Unit, t: Vector2i) -> Array:
	var ev: Array = []
	if not _can_act(u) or u.grenades <= 0 or u.pips < 1:
		return ev
	if Los.dist(u.pos, t) > GRENADE["range"] or not los(u.pos, t):
		return ev
	command_log.append(["grenade", u.id, t])
	u.pips -= 1
	u.grenades -= 1
	ev.append({"type": "grenade", "unit": u.id, "tile": t, "radius": GRENADE["radius"]})
	var r: float = GRENADE["radius"]
	for o in units.duplicate():
		if o.on_map() and Los.dist(o.pos, t) <= r + 0.01:
			ev.append_array(_damage(o, rng.randi_range(GRENADE["dmg"][0], GRENADE["dmg"][1]), u))
	var ri := int(ceil(r)) + 1
	for y in range(t.y - ri, t.y + ri + 1):
		for x in range(t.x - ri, t.x + ri + 1):
			var s := Vector2i(x, y)
			if not map.in_bounds(s):
				continue
			var d := Los.dist(s, t)
			if d <= r + 0.01 and map.obj_at(s) != TacMap.Cover.NONE:
				ev.append(_terrain_obj(s, GRENADE["terrain"], true))
			# Edges owned by this tile: north edge sits half a tile north, west edge half a tile west.
			if Vector2(s.x + 0.5, s.y).distance_to(Vector2(t.x + 0.5, t.y + 0.5)) <= r + 0.5 and map.wall_n[map.idx(s)] != 0:
				ev.append(_terrain_edge(s, "n", GRENADE["terrain"], true))
			if Vector2(s.x, s.y + 0.5).distance_to(Vector2(t.x + 0.5, t.y + 0.5)) <= r + 0.5 and map.wall_w[map.idx(s)] != 0:
				ev.append(_terrain_edge(s, "w", GRENADE["terrain"], true))
	ev.append_array(_noise(t, GRENADE["noise"], u))
	update_vision()
	ev.append_array(_check_winner())
	return ev


## Take-off: the landed craft lifts off and the mission ends at once. Whatever is inside the craft (the
## tiles of an open "craft" evac zone) is extracted; whoever is outside is left behind: captured, which is
## effectively dead (creator, 2026-12-13; a rescue mission may come later, keyed on left_behind).
## Reads: soldier positions, evac_zones, where dead aliens lie. Writes: extracted / alive / left_behind /
## killed_by on soldiers, winner, command_log. Does NOT touch: the RNG, the map, alien state.
## Events: one "take_off" {zone, aboard: [ids], left_behind: [ids], recovered: ["<kind>_corpse"]}, then "game_over".
func take_off() -> Array:
	if not can_take_off():
		return []
	command_log.append(["take_off"])
	var aboard_ids: Array = []
	var left_ids: Array = []
	var zone: Dictionary = {}
	for u in living(Unit.Side.VIGIL):
		if is_aboard(u):
			zone = evac_zone_at(u.pos)
			u.extracted = true
			aboard_ids.append(u.id)
		else:
			u.alive = false
			u.left_behind = true
			u.killed_by = "left_behind"
			u.overwatch = 0
			left_ids.append(u.id)
		u.pips = 0
		u.move_credit = 0.0
	winner = Unit.Side.ALIEN  # the field is the aliens'; outcome() says "evacuated"
	update_vision()
	return [{"type": "take_off", "zone": zone["id"], "aboard": aboard_ids, "left_behind": left_ids,
		"recovered": _recovered()}, {"type": "game_over", "winner": winner, "outcome": outcome()}]


## Crouches a unit in place for CROUCH_COST pips: a smaller target that gets more from cover, with
## steadier aim, and a standing squadmate can shoot over it. Moving stands it up.
func crouch(u: Unit) -> Array:
	if not _can_act(u) or u.crouched or u.pips < CROUCH_COST:
		return []
	command_log.append(["crouch", u.id])
	u.crouched = true
	u.pips -= CROUCH_COST
	u.move_credit = 0.0
	return [{"type": "crouch", "unit": u.id}]


func set_overwatch(u: Unit) -> Array:
	if not _can_act(u) or u.pips <= 0 or u.is_melee():
		return []
	command_log.append(["overwatch", u.id])
	u.overwatch = u.pips
	u.pips = 0
	u.move_credit = 0.0
	return [{"type": "overwatch", "unit": u.id, "shots": u.overwatch}]


## Ends the current side's turn. If it was Vigil's, the alien turn runs (through ai_driver) and Vigil's next turn begins.
func end_turn() -> Array:
	var ev: Array = []
	if winner != -1:
		return ev
	command_log.append(["end_turn"])
	if side == Unit.Side.VIGIL:
		_begin_side(Unit.Side.ALIEN)
		ev.append({"type": "turn", "side": side, "turn": turn})
		if ai_driver != null:
			ev.append_array(ai_driver.take_turn(self))
		if winner == -1:
			turn += 1
			_begin_side(Unit.Side.VIGIL)
			ev.append({"type": "turn", "side": side, "turn": turn})
	else:
		turn += 1
		_begin_side(Unit.Side.VIGIL)
		ev.append({"type": "turn", "side": side, "turn": turn})
	update_vision()
	return ev


# ---------------------------------------------------------------- perception

func update_vision() -> void:
	vigil_visible.clear()
	for u in living(Unit.Side.VIGIL):
		for t in visible_from(u):
			vigil_visible[t] = true
			vigil_seen[t] = true


## Updates an alien's knowledge from its own senses (and shared Whisperer sight). Called by the AI.
func perceive(alien: Unit) -> void:
	var sharers: Array = [alien]
	if alien.kind == "whisperer":
		sharers = living(Unit.Side.ALIEN).filter(func(a): return a.kind == "whisperer" and Los.dist(a.pos, alien.pos) <= 20.0)
	var saw_any := false
	for v in living(Unit.Side.VIGIL):
		for s in sharers:
			if can_see(s, v.pos):
				alien.known[v.id] = v.pos
				saw_any = true
				break
	for id in alien.known.keys():
		if not units[id].on_map():
			alien.known.erase(id)
	if saw_any:
		alien.awareness = Unit.Awareness.ENGAGED
	elif not alien.known.is_empty():
		alien.awareness = Unit.Awareness.HUNTING


## Vigil units this alien can currently see with its own eyes.
func seen_by(alien: Unit) -> Array:
	return living(Unit.Side.VIGIL).filter(func(v): return can_see(alien, v.pos))


# ---------------------------------------------------------------- internals

func _can_act(u: Unit) -> bool:
	return winner == -1 and u.on_map() and u.side == side


func _begin_side(s: int) -> void:
	side = s
	for u in units:
		if u.side == s and u.on_map():
			u.pips = Unit.MAX_PIPS
			u.move_credit = 0.0
			u.overwatch = 0


## Tiles a missed shot from `from` at `target` could pass through: the stray wedge, sampled with
## several rays, each stopped by full cover (as a real stray would be). Excludes both end tiles.
func fire_line_tiles(from: Vector2i, target: Vector2i) -> Dictionary:
	var out := {}
	var a := Los.center(from)
	var b := Los.center(target)
	if a.distance_to(b) < 0.01:
		return out
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	for i in range(FIRE_LINE_RAYS):
		var off := lerpf(-STRAY_SPREAD, STRAY_SPREAD, float(i) / (FIRE_LINE_RAYS - 1))
		var far := a + ((b + perp * off) - a).normalized() * (a.distance_to(b) + STRAY_OVERSHOOT)
		for c in Los.trace(map, a, far):
			if c["kind"] == "edge":
				if c["cover"] == TacMap.Cover.FULL:
					break
			else:
				var t: Vector2i = c["tile"]
				if not map.in_bounds(t) or map.obj_at(t) == TacMap.Cover.FULL:
					break
				if t != target:
					out[t] = true
	return out


## The shooter's own side standing where a miss at that tile could hit them. A standing shooter
## fires over crouched squadmates.
func friendlies_in_fire_line(shooter: Unit, target: Vector2i) -> Array:
	var tiles := fire_line_tiles(shooter.pos, target)
	return units.filter(func(f): return f.on_map() and f != shooter and f.side == shooter.side and tiles.has(f.pos) and not _fires_over(shooter, f))


## A standing shooter's shots pass over a crouched unit of its own side.
func _fires_over(shooter: Unit, other: Unit) -> bool:
	return other.crouched and not shooter.crouched and other.side == shooter.side


## Units on overwatch that would react to this mover. Vigil soldiers practise fire discipline:
## they hold fire if a squadmate is in the line of fire. Aliens do not care.
## Returns [watchers that fire, [watcher, friendlies] pairs that held fire].
func _reaction_watchers(mover: Unit) -> Array:
	var fire: Array = []
	var held: Array = []
	for w in units:
		if w.on_map() and w.side != mover.side and w.overwatch > 0 and can_see(w, mover.pos):
			var blocking: Array = friendlies_in_fire_line(w, mover.pos) if w.side == Unit.Side.VIGIL else []
			if blocking.is_empty():
				fire.append(w)
			else:
				held.append([w, blocking])
	return [fire, held]


func _resolve_shot(u: Unit, target: Unit, mode: String, reaction: bool) -> Array:
	var ev: Array = []
	var hc := hit_chance(u, target, mode, reaction)
	var chance: int = hc["total"]
	var roll := rng.randi_range(0, 99)
	var result := "miss"
	if roll < chance:
		result = "hit"
	elif chance > 0 and roll < chance + GRAZE_BAND and not u.is_melee():
		result = "graze"
	u.shots += 1
	if result != "miss":
		u.hits += 1
	var shot := {"type": "shot", "unit": u.id, "target": target.id, "mode": mode, "chance": chance,
		"roll": roll, "result": result, "from": u.pos, "to": target.pos, "impact": Los.center(target.pos)}
	ev.append(shot)
	var w := u.weapon
	if result != "miss" and not u.is_melee():
		ev.append_array(_shatter_on_path(Los.center(u.pos), Los.center(target.pos)))
	if result == "hit":
		ev.append_array(_damage(target, rng.randi_range(w["dmg"][0], w["dmg"][1]), u))
	elif result == "graze":
		ev.append_array(_damage(target, max(1, rng.randi_range(w["dmg"][0], w["dmg"][1]) / 2), u))
	elif not u.is_melee():
		ev.append_array(_stray(u, target, shot))
	if not u.is_melee():
		ev.append_array(_noise(u.pos, w["noise"], u))
	return ev


## A missed projectile keeps flying past the target and may hit cover, terrain or another unit.
func _stray(u: Unit, target: Unit, shot: Dictionary) -> Array:
	var ev: Array = []
	var a := Los.center(u.pos)
	var b := Los.center(target.pos)
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var aim_pt := b + perp * rng.randf_range(-STRAY_SPREAD, STRAY_SPREAD)
	var far := a + (aim_pt - a).normalized() * (a.distance_to(b) + STRAY_OVERSHOOT)
	for c in Los.trace(map, a, far):
		if c["kind"] == "edge":
			var pane := _shatter(c["tile"], c["side"])
			if not pane.is_empty():
				ev.append(pane)  # the pane doesn't stop the round; the sill below still might
			var cov: int = c["cover"]
			if cov == TacMap.Cover.FULL or (cov == TacMap.Cover.HALF and rng.randf() < STRAY_HIT_HALF):
				shot["impact"] = _edge_mid(c["tile"], c["side"])
				ev.append(_terrain_edge(c["tile"], c["side"], u.weapon["terrain"]))
				return ev
		else:
			var t: Vector2i = c["tile"]
			if not map.in_bounds(t):
				shot["impact"] = Los.center(t)
				return ev
			var o := map.obj_at(t)
			if o == TacMap.Cover.FULL or (o == TacMap.Cover.HALF and rng.randf() < STRAY_HIT_HALF):
				shot["impact"] = Los.center(t)
				ev.append(_terrain_obj(t, u.weapon["terrain"]))
				return ev
			var other := unit_at(t)
			if other != null and other != u and other != target and not _fires_over(u, other) and rng.randf() < STRAY_HIT_UNIT:
				shot["impact"] = Los.center(t)
				ev.append({"type": "stray_hit", "unit": other.id})
				ev.append_array(_damage(other, rng.randi_range(u.weapon["dmg"][0], u.weapon["dmg"][1]), u))
				return ev
	shot["impact"] = far
	return ev


func _damage(target: Unit, amount: int, source: Unit) -> Array:
	var ev: Array = []
	if not target.on_map():
		return ev
	if target.armor > 0 and amount > 0:
		amount = maxi(1, amount - target.armor)
	target.hp -= amount
	ev.append({"type": "damage", "unit": target.id, "amount": amount, "hp": max(target.hp, 0)})
	if target.hp <= 0:
		target.alive = false
		target.overwatch = 0
		target.killed_by = source.kind if source != null else "unknown"
		if source != null and source.side != target.side:
			source.kills += 1
		ev.append({"type": "death", "unit": target.id})
	elif target.side == Unit.Side.ALIEN and source != null:
		target.known[source.id] = source.pos
		target.awareness = Unit.Awareness.ENGAGED
	return ev


# ---------------------------------------------------------------- mission result

## "" while the battle runs; then "victory" (no alien left on the map), "evacuated" (the craft took off
## with at least one soldier aboard) or "defeat" (every soldier dead).
func outcome() -> String:
	if winner == -1:
		return ""
	if winner == Unit.Side.VIGIL:
		return "victory"
	for u in units:
		if u.side == Unit.Side.VIGIL and u.extracted:
			return "evacuated"
	return "defeat"


## The MissionResult contract (ROADMAP §5). Reads finished battle state; writes nothing.
## Empty until the battle has a winner.
func mission_result() -> Dictionary:
	if winner == -1:
		return {}
	var soldiers: Array = []
	var killed: Dictionary = {}
	for u in units:
		if u.side == Unit.Side.VIGIL:
			soldiers.append({"roster_id": u.roster_id, "alive": u.alive, "hp_start": u.hp_start,
				"hp_end": max(u.hp, 0), "kills": u.kills, "shots": u.shots, "hits": u.hits,
				"killed_by": u.killed_by, "extracted": u.extracted, "left_behind": u.left_behind})
		elif not u.alive:
			killed[u.kind] = int(killed.get(u.kind, 0)) + 1
	return {"outcome": outcome(), "turns": turn,
		"soldiers": soldiers, "aliens_killed": killed, "recovered": _recovered(),
		"aliens": units.filter(func(u): return u.side == Unit.Side.ALIEN).map(func(u): return u.kind)}


## What comes home: every dead alien on a won field; after a take-off, only those lying inside the craft;
## nothing on a defeat.
func _recovered() -> Array:
	var out: Array = []
	var o := outcome()
	for u in units:
		if u.side == Unit.Side.ALIEN and not u.alive:
			if o == "victory" or (o == "evacuated" and not evac_zone_at(u.pos).is_empty()):
				out.append(u.kind + "_corpse")
	return out


## A round crossing an intact window shatters its pane, whether it hits or not.
func _shatter_on_path(a: Vector2, b: Vector2) -> Array:
	var ev: Array = []
	for c in Los.trace(map, a, b):
		if c["kind"] == "edge":
			var pane := _shatter(c["tile"], c["side"])
			if not pane.is_empty():
				ev.append(pane)
	return ev


func _shatter(tile: Vector2i, s: String) -> Dictionary:
	var sill := map.shatter_window(tile, s)
	if sill < 0:
		return {}
	return {"type": "window_shatter", "tile": tile, "side": s, "mat": sill}


## Events carry what's left ("health", 0..1) so the view can show damage before cover gives way.
## Anything that hits an intact window shatters its pane first and leaves the sill; `whole` (a
## Bulwark walking through) takes pane and sill together.
func _terrain_edge(tile: Vector2i, s: String, amount: int, blast: bool = false, whole: bool = false) -> Dictionary:
	if not whole:
		var pane := _shatter(tile, s)
		if not pane.is_empty():
			return pane
	var mat := map.edge_mat(tile, s)
	var destroyed := map.damage_edge(tile, s, amount, blast)
	return {"type": "wall_hit", "tile": tile, "side": s, "destroyed": destroyed, "health": map.edge_health(tile, s), "mat": mat}


func _terrain_obj(t: Vector2i, amount: int, blast: bool = false) -> Dictionary:
	var mat: int = map.obj_mat[map.idx(t)]
	var destroyed := map.damage_obj(t, amount, blast)
	return {"type": "obj_hit", "tile": t, "destroyed": destroyed, "health": map.obj_health(t), "mat": mat}


func _edge_mid(tile: Vector2i, s: String) -> Vector2:
	return Vector2(tile.x + 0.5, tile.y) if s == "n" else Vector2(tile.x, tile.y + 0.5)


## Aliens within the radius hear the source and learn its position.
func _noise(at: Vector2i, radius: float, source: Unit) -> Array:
	if source == null or source.side != Unit.Side.VIGIL:
		return []
	for a in living(Unit.Side.ALIEN):
		if Los.dist(a.pos, at) <= radius:
			a.known[source.id] = source.pos
			if a.awareness == Unit.Awareness.UNAWARE:
				a.awareness = Unit.Awareness.HUNTING
	return []


func _check_winner() -> Array:
	if winner != -1:
		return []
	if living(Unit.Side.ALIEN).is_empty():
		winner = Unit.Side.VIGIL
	elif living(Unit.Side.VIGIL).is_empty():
		winner = Unit.Side.ALIEN  # the field is the aliens'; outcome() tells a wipe from an evacuation
	else:
		return []
	return [{"type": "game_over", "winner": winner, "outcome": outcome()}]
