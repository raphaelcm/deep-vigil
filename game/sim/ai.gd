extends RefCounted
## Alien AI.
## Reads: the map, the alien's own state and its `known` table (filled by Battle.perceive from its senses),
##        and the Vigil units it can currently see with its own eyes (Battle.seen_by).
## Writes: commands only, through the Battle's public API.
## Does NOT touch: the true positions of soldiers it has not perceived.

const Unit = preload("res://sim/unit.gd")
const Los = preload("res://sim/los.gd")
const Pathing = preload("res://sim/pathing.gd")
const CoverCalc = preload("res://sim/cover.gd")
const TacMap = preload("res://sim/tac_map.gd")


func take_turn(b) -> Array:
	var ev: Array = []
	for a in b.living(Unit.Side.ALIEN):
		if b.winner != -1:
			break
		if not a.alive:
			continue
		b.perceive(a)
		_forget_empty(b, a)
		if a.kind == "rattler":
			ev.append_array(_rattler(b, a))
		elif a.kind == "bulwark":
			ev.append_array(_bulwark(b, a))
		else:
			ev.append_array(_whisperer(b, a))
	return ev


# Rattlers: fast melee hunters. Close on the nearest known soldier and strike.
func _rattler(b, a: Unit) -> Array:
	var ev: Array = []
	var guard := 0
	while a.alive and a.pips > 0 and b.winner == -1 and guard < 6:
		guard += 1
		b.perceive(a)
		_forget_empty(b, a)
		var seen: Array = b.seen_by(a)
		var adj := seen.filter(func(v): return Los.dist(a.pos, v.pos) <= 1.5)
		if not adj.is_empty():
			ev.append_array(b.shoot(a, adj[0], "melee"))
			continue
		var goal = _nearest_known(a)
		if goal == null:
			ev.append_array(_wander(b, a))
			break
		var search: Dictionary = b.reachable_for(a)
		var best = null
		var best_score := INF
		for t in search["cost"]:
			var need: int = b.pips_for_move(a, search["cost"][t])
			if Los.dist(t, goal) <= 1.5 and need < a.pips and need < best_score:
				best_score = need  # can reach and still strike
				best = t
		if best == null:
			best = _route_step(b, a, goal, a.pips)
		if best == null or best == a.pos:
			break
		var moved: Array = b.move(a, best)
		if moved.is_empty():
			break
		ev.append_array(moved)
	return ev


# Bulwarks: relentless (docs/ALIENS.md §3.3). They don't look for cover: they shoot what they see,
# and otherwise walk straight at the nearest soldier they know of, through any wall they can smash.
func _bulwark(b, a: Unit) -> Array:
	var ev: Array = []
	var guard := 0
	var moved := false
	while a.alive and a.pips > 0 and b.winner == -1 and guard < 6:
		guard += 1
		b.perceive(a)
		_forget_empty(b, a)
		var seen: Array = b.seen_by(a)
		if not seen.is_empty():
			var mode := "aimed" if a.pips >= 2 else "snap"
			ev.append_array(b.shoot(a, _best_target(b, a, seen, a.pos, mode)["target"], mode))
			continue
		var goal = _nearest_known(a)
		if goal == null or moved:
			if goal == null:
				ev.append_array(_wander(b, a))
			break
		moved = true
		var step = _route_step(b, a, goal, maxi(1, a.pips - 2))  # keep two pips for an aimed shot
		if step == null:
			break
		var mv: Array = b.move(a, step)
		if mv.is_empty():
			break
		ev.append_array(mv)
	return ev


# Whisperers: ranged and cautious. Take cover with a sight line, then shoot. Otherwise close in or hold overwatch.
func _whisperer(b, a: Unit) -> Array:
	var ev: Array = []
	var seen: Array = b.seen_by(a)
	if not seen.is_empty():
		var here := _best_target(b, a, seen, a.pos, "aimed")
		var here_cover: int = CoverCalc.cover_against(b.map, a.pos, here["target"].pos)["cover"]
		if here_cover != TacMap.Cover.NONE and here["chance"] >= 35:
			return b.shoot(a, here["target"], "aimed")
		# Look for a better firing position within one pip.
		var search: Dictionary = b.reachable_for(a, 1)
		var best_tile = null
		var best_score := -INF
		for t in search["cost"]:
			var score := 0.0
			var any_sight := false
			for v in seen:
				if b.can_see_from(t, v.pos, a.vision):
					any_sight = true
					score = max(score, b.hit_chance(a, v, "snap", false, t)["total"])
			if not any_sight:
				continue
			var worst_cover := 2
			for v in seen:
				worst_cover = min(worst_cover, CoverCalc.cover_against(b.map, t, v.pos)["cover"])
			score += worst_cover * 25.0 + b.rng.randf()
			if score > best_score:
				best_score = score
				best_tile = t
		if best_tile != null and best_tile != a.pos:
			ev.append_array(b.move(a, best_tile))
		if a.alive and a.pips >= 1 and b.winner == -1:
			var vis: Array = b.seen_by(a)
			if not vis.is_empty():
				var mode := "aimed" if a.pips >= 2 else "snap"
				var bt := _best_target(b, a, vis, a.pos, mode)
				ev.append_array(b.shoot(a, bt["target"], mode))
			elif a.pips >= 1:
				ev.append_array(b.set_overwatch(a))
		return ev
	var goal = _nearest_known(a)
	if goal != null:
		# Hunting: advance along the walking route toward the last known position, ending next to the
		# route in the best cover; keep a pip for overwatch.
		var search: Dictionary = b.reachable_for(a, 2)
		var step = _route_step(b, a, goal, 2)
		var best_tile = null
		var best_score := INF
		if step != null:
			for t in search["cost"]:
				if Los.dist(t, step) > 1.5:
					continue
				var cov: int = CoverCalc.cover_against(b.map, t, goal)["cover"]
				var score: float = Los.dist(t, step) - cov * 2.0 + b.rng.randf() * 0.5
				if score < best_score:
					best_score = score
					best_tile = t
		if best_tile != null and best_tile != a.pos:
			ev.append_array(b.move(a, best_tile))
		if a.alive and a.pips > 0 and b.winner == -1:
			var vis: Array = b.seen_by(a)
			if not vis.is_empty():
				var bt := _best_target(b, a, vis, a.pos, "snap")
				ev.append_array(b.shoot(a, bt["target"], "snap"))
			else:
				ev.append_array(b.set_overwatch(a))
		return ev
	return _wander(b, a)


func _wander(b, a: Unit) -> Array:
	var search: Dictionary = b.reachable_for(a, 1)
	var options: Array = []
	for t in search["cost"]:
		if Los.dist(t, a.home) <= 4.0:
			options.append(t)
	if options.is_empty():
		return []
	options.sort()
	return b.move(a, options[b.rng.randi_range(0, options.size() - 1)])


## The farthest tile, within this many pips, along the walking route toward goal (or toward the
## reachable tile nearest it). Null if no move gets closer. Following the route, not the straight
## line, keeps aliens from sticking in dead ends: in the creator's playtest a Whisperer stood in a
## walled pocket for 7 turns because every way out first led away from the squad.
func _route_step(b, a: Unit, goal: Vector2i, pips: int):
	var full: Dictionary = Pathing.reachable(b.map, a.pos, 1.0e9, b.occupied_except(a), a.kind == "bulwark")
	var target := a.pos
	var best_d := Los.dist(a.pos, goal)
	for t in full["cost"]:
		var d := Los.dist(t, goal)
		if d < best_d - 0.001 or (absf(d - best_d) < 0.001 and full["cost"][t] < full["cost"].get(target, INF)):
			best_d = d
			target = t
	if target == a.pos:
		return null
	var budget: float = pips * a.mobility + a.move_credit
	var step = null
	for t in Pathing.path_to(full, target):
		if full["cost"][t] <= budget:
			step = t
	return step


## An alien that can see a spot where it last knew of a soldier, and finds nobody there, forgets it,
## so it never waits for good at a spot that has gone cold.
func _forget_empty(b, a: Unit) -> void:
	for id in a.known.keys():
		var p: Vector2i = a.known[id]
		var there = b.units[id]
		if there.alive and there.pos == p:
			continue
		if p == a.pos or b.can_see_from(a.pos, p, a.vision):
			a.known.erase(id)


func _nearest_known(a: Unit):
	var best = null
	var bd := INF
	for id in a.known:
		var p: Vector2i = a.known[id]
		var d := Los.dist(a.pos, p)
		if d < bd:
			bd = d
			best = p
	return best


func _best_target(b, a: Unit, seen: Array, from_tile: Vector2i, mode: String) -> Dictionary:
	var best = seen[0]
	var bc := -1
	for v in seen:
		var c: int = b.hit_chance(a, v, mode, false, from_tile)["total"]
		if c > bc:
			bc = c
			best = v
	return {"target": best, "chance": bc}
