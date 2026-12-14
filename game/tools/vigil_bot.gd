extends RefCounted
## A careful Vigil player for balance runs: the stand-in for a cautious human.
## Unlike tests/autoplay.gd it plays on what the squad can know: aliens it can see now, where it last
## saw them, and the map it has explored. It takes cover, spends all its pips, holds overwatch when
## it has nothing to shoot, keeps its grenade for groups, and respects fire discipline. When the squad is
## broken it falls back to the craft and takes off (the same rule as tests/autoplay.gd's withdraw, judged on
## the aliens the squad knows of, not on the true count).
## Reads: a Battle (public state and queries). Writes: commands through the Battle's API.
## Does NOT touch: battle internals, or the true positions of aliens the squad has not seen.

const Unit = preload("res://sim/unit.gd")
const Los = preload("res://sim/los.gd")
const CoverCalc = preload("res://sim/cover.gd")
const TacMap = preload("res://sim/tac_map.gd")
const Battle = preload("res://sim/battle.gd")
const Autoplay = preload("res://tests/autoplay.gd")
const Pathing = preload("res://sim/pathing.gd")

const KEEP_FOR_SHOT := 2     # pips kept for an aimed shot when moving up to an alien the squad sees
const ADVANCE_PIPS := 2      # pips spent advancing with no contact; the rest go on overwatch

var last_seen: Dictionary = {}   # alien id -> last tile the squad saw it on
var falling_back := 0            # turns spent falling back to the craft; 0 while fighting


## Plays until the battle ends or max_turns Vigil turns have passed.
func play(b, max_turns: int = 40) -> void:
	for turn in range(max_turns):
		if b.winner != -1:
			return
		take_turn(b)
		b.end_turn()


func take_turn(b) -> void:
	_remember(b)
	if falling_back > 0 or _broken(b):
		falling_back += 1
		for u in b.living(Unit.Side.VIGIL):
			if b.winner == -1:
				Autoplay.fall_back(b, u)
		if b.winner == -1 and b.can_take_off() and (falling_back > 3 or b.living(Unit.Side.VIGIL).all(func(v): return b.is_aboard(v))):
			b.take_off()
		return
	# Soldiers who can already shoot act first; the rest move up behind them.
	var order: Array = b.living(Unit.Side.VIGIL)
	order.sort_custom(func(x, y): return _shootable(b, x).size() > _shootable(b, y).size())
	for u in order:
		if b.winner != -1:
			return
		_act(b, u)


func _act(b, u) -> void:
	var guard := 0
	var advanced := false
	while u.alive and u.pips > 0 and b.winner == -1 and guard < 8:
		guard += 1
		_remember(b)
		var shootable := _shootable(b, u)
		if not shootable.is_empty():
			if _try_grenade(b, u):
				continue
			if u.pips >= 3 and _exposed(b, u, _seen(b)):
				var t = _firing_position(b, u, 1)
				if t != null and t != u.pos and not b.move(u, t).is_empty():
					continue
			var pick := _best_target(b, u, shootable, "aimed" if u.pips >= 2 else "snap")
			if pick.is_empty():
				b.set_overwatch(u)   # every target has a squadmate in the line of fire
				break
			b.shoot(u, pick["target"], pick["mode"])
			continue
		var seen := _seen(b)
		if not seen.is_empty():
			# The squad sees aliens this soldier can't: move to cover with a sight line, keep pips to shoot.
			if not advanced:
				advanced = true
				var t = _firing_position(b, u, maxi(1, u.pips - KEEP_FOR_SHOT))
				if t != null and t != u.pos and not b.move(u, t).is_empty():
					continue
			_crouch_in_cover(b, u, seen)
			b.set_overwatch(u)
			break
		if advanced:
			b.set_overwatch(u)
			break
		advanced = true
		var goal = _goal(b)
		if goal != null:
			var t = _advance_tile(b, u, goal, mini(ADVANCE_PIPS, u.pips))
			if t != null and t != u.pos and not b.move(u, t).is_empty():
				continue
		b.set_overwatch(u)
		break


## Waiting on aliens it can't shoot: crouch first if it has cover against them and a pip to spare.
func _crouch_in_cover(b, u, seen: Array) -> void:
	if u.pips < 2 or u.crouched:
		return
	for a in seen:
		if CoverCalc.cover_against(b.map, u.pos, a.pos)["cover"] != 0:
			b.crouch(u)
			return


# ---------------------------------------------------------------- what the squad knows

func _remember(b) -> void:
	for a in b.living(Unit.Side.ALIEN):
		if b.vigil_visible.has(a.pos):
			last_seen[a.id] = a.pos
	for id in last_seen.keys():
		var a = b.units[id]
		# Dead (the squad saw it fall, or would find the body), or its remembered tile is in view and empty.
		if not a.alive or (b.vigil_visible.has(last_seen[id]) and not b.vigil_visible.has(a.pos)):
			last_seen.erase(id)


## Half or more of the squad dead, and at least as many aliens known (in sight or remembered) as soldiers left.
func _broken(b) -> bool:
	if b.evac_zones.is_empty():
		return false
	var deployed: Array = b.units.filter(func(v): return v.side == Unit.Side.VIGIL)
	var dead: int = deployed.filter(func(v): return not v.alive).size()
	var known := {}
	for a in _seen(b):
		known[a.id] = true
	for id in last_seen:
		known[id] = true
	return dead * 2 >= deployed.size() and known.size() >= b.living(Unit.Side.VIGIL).size()


func _seen(b) -> Array:
	return b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos))


func _shootable(b, u) -> Array:
	return _seen(b).filter(func(a): return b.can_see(u, a.pos))


## Where to head with no contact: the nearest remembered alien, else the nearest unexplored ground.
func _goal(b):
	var c := _centroid(b)
	var best = null
	var bd := INF
	for id in last_seen:
		var d := Vector2(last_seen[id]).distance_to(c)
		if d < bd:
			bd = d
			best = last_seen[id]
	if best != null:
		return best
	# Unexplored ground the squad can walk to, nearest by path. Tiles a soldier stands next to and
	# still can't see (behind a wall) don't count, or the squad would camp beside them.
	var squad: Array = b.living(Unit.Side.VIGIL)
	var lead = squad[0]
	for v in squad:
		if Vector2(v.pos).distance_to(c) < Vector2(lead.pos).distance_to(c):
			lead = v
	var walk: Dictionary = Pathing.reachable(b.map, lead.pos, 200.0, {})
	for t in walk["cost"]:
		if b.vigil_seen.has(t) or float(walk["cost"][t]) >= bd:
			continue
		if squad.any(func(v): return Los.dist(v.pos, t) <= 3.0):
			continue
		bd = walk["cost"][t]
		best = t
	return best


func _centroid(b) -> Vector2:
	var squad: Array = b.living(Unit.Side.VIGIL)
	var s := Vector2.ZERO
	for v in squad:
		s += Vector2(v.pos)
	return s / maxf(1.0, squad.size())


# ---------------------------------------------------------------- choices

func _exposed(b, u, threats: Array) -> bool:
	for a in threats:
		if not a.is_melee() and CoverCalc.cover_against(b.map, u.pos, a.pos)["cover"] == TacMap.Cover.NONE:
			return true
	return false


## A tile within `pips` that sees an alien the squad sees, scored by the best aimed shot from it and
## the worst cover it has against the ranged aliens in view.
func _firing_position(b, u, pips: int):
	var seen := _seen(b)
	var search: Dictionary = b.reachable_for(u, pips)
	var best = null
	var best_score := -INF
	for t in search["cost"]:
		var shot := 0
		for a in seen:
			if b.can_see_from(t, a.pos, u.vision):
				shot = maxi(shot, b.hit_chance(u, a, "aimed", false, t)["total"])
		if shot == 0:
			continue
		var worst := 2
		for a in seen:
			if not a.is_melee():
				worst = mini(worst, CoverCalc.cover_against(b.map, t, a.pos)["cover"])
		var score: float = shot + worst * 30.0 - float(search["cost"][t]) * 0.5
		if score > best_score:
			best_score = score
			best = t
	return best


## A tile within `pips` closer to the goal by walking distance, preferring cover facing it and
## staying near the squad.
func _advance_tile(b, u, goal: Vector2i, pips: int):
	var search: Dictionary = b.reachable_for(u, pips)
	var to_goal: Dictionary = Pathing.reachable(b.map, goal, 200.0, {})["cost"]
	var c := _centroid(b)
	var best = null
	var best_score := INF
	for t in search["cost"]:
		if not to_goal.has(t):
			continue
		var cov: int = CoverCalc.cover_against(b.map, t, goal)["cover"]
		var spread := maxf(0.0, Vector2(t).distance_to(c) - 6.0)
		var score: float = float(to_goal[t]) - cov * 1.5 + spread * 1.5
		if score < best_score:
			best_score = score
			best = t
	return best


## Best target by chance to hit, doubled for a likely kill; Rattlers first among equals.
## Skips targets with a squadmate in the line of fire.
func _best_target(b, u, targets: Array, mode: String) -> Dictionary:
	var best := {}
	var best_score := -INF
	var avg: float = (u.weapon["dmg"][0] + u.weapon["dmg"][1]) / 2.0
	for a in targets:
		if not b.friendlies_in_fire_line(u, a.pos).is_empty():
			continue
		var p: float = b.hit_chance(u, a, mode)["total"] / 100.0
		var score := p * (2.0 if a.hp <= avg else 1.0) + (0.3 if a.is_melee() else 0.0)
		if score > best_score:
			best_score = score
			best = {"target": a, "mode": mode}
	return best


## Throws the grenade when two or more seen aliens are in the blast and no squadmate is near it.
func _try_grenade(b, u) -> bool:
	if u.grenades <= 0 or u.pips < 1:
		return false
	var seen := _seen(b)
	if seen.size() < 2:
		return false
	var r: float = Battle.GRENADE["radius"]
	for a in seen:
		var t: Vector2i = a.pos
		if Los.dist(u.pos, t) > Battle.GRENADE["range"] or not b.los(u.pos, t):
			continue
		var caught: int = seen.filter(func(o): return Los.dist(o.pos, t) <= r + 0.01).size()
		var risk: int = b.living(Unit.Side.VIGIL).filter(func(v): return Los.dist(v.pos, t) <= r + 1.0).size()
		if caught >= 2 and risk == 0:
			return not b.grenade(u, t).is_empty()
	return false
