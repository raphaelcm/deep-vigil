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
			var d := Los.dist(t, goal)
			var need: int = b.pips_for_move(a, search["cost"][t])
			var score := d * 10.0 + need
			if d <= 1.5 and need < a.pips:
				score -= 1000.0  # can reach and still strike
			if score < best_score:
				best_score = score
				best = t
		if best == null or best == a.pos:
			break
		var moved: Array = b.move(a, best)
		if moved.is_empty():
			break
		ev.append_array(moved)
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
		# Hunting: advance toward the last known position, preferring cover, keep a pip for overwatch.
		var search: Dictionary = b.reachable_for(a, 2)
		var best_tile = null
		var best_score := INF
		for t in search["cost"]:
			var cov: int = CoverCalc.cover_against(b.map, t, goal)["cover"]
			var score: float = Los.dist(t, goal) - cov * 2.0 + b.rng.randf() * 0.5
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


## An alien that can see a spot where it last knew of a soldier, and finds nobody there, forgets it.
## Without this it walks to the spot and waits there for good (creator playtest: the last alien
## sat on overwatch, out of sight, for the rest of the mission).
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
