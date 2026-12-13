extends RefCounted
## A scripted Vigil player for headless runs: shoot whatever is visible, else close on the nearest living alien
## (it cheats on positions: a test driver that ends battles, not a model of a player).
## Reads: a Battle with an ai_driver set for the aliens. Writes: commands through the Battle's API.
## Does NOT touch: battle internals.
##
## withdraw (off by default, so existing callers keep their numbers): a soldier falls back to the nearest open
## evac tile and extracts on arrival when the squad is broken (half or more of the deployed soldiers dead and
## at least as many aliens on the map as soldiers) or when that soldier is down to a third of their health.

const Unit = preload("res://sim/unit.gd")


static func play(b, max_turns: int = 40, withdraw: bool = false) -> void:
	for turn in range(max_turns):
		if b.winner != -1:
			return
		for u in b.living(Unit.Side.VIGIL):
			if b.winner != -1:
				return
			if withdraw and should_withdraw(b, u):
				fall_back(b, u)
				continue
			var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
			if not targets.is_empty():
				b.shoot(u, targets[0], "aimed")
			else:
				var search: Dictionary = b.reachable_for(u, 2)
				var best: Vector2i = u.pos
				var best_d: float = _nearest_alien(b, u.pos)
				for t in search["cost"]:
					var d: float = _nearest_alien(b, t)
					if d < best_d:
						best = t
						best_d = d
				b.move(u, best)
				targets = b.living(Unit.Side.ALIEN).filter(func(a): return b.can_see(u, a.pos))
				if not targets.is_empty() and u.pips >= 1 and u.alive:
					b.shoot(u, targets[0], "snap")
		b.end_turn()


static func _nearest_alien(b, from: Vector2i) -> float:
	var best: float = INF
	for a in b.living(Unit.Side.ALIEN):
		best = min(best, Vector2(from).distance_to(Vector2(a.pos)))
	return best


static func should_withdraw(b, u) -> bool:
	if b.evac_zones.is_empty():
		return false
	if u.hp * 3 <= u.max_hp:
		return true
	var deployed := 0
	var dead := 0
	for v in b.units:
		if v.side == Unit.Side.VIGIL:
			deployed += 1
			if not v.alive:
				dead += 1
	return dead * 2 >= deployed and b.living(Unit.Side.ALIEN).size() >= b.living(Unit.Side.VIGIL).size()


## Extract if standing in an open zone; else walk to the cheapest zone tile that leaves a pip to extract,
## or as close to the zone as this turn allows.
static func fall_back(b, u) -> void:
	if b.can_extract(u):
		b.extract(u)
		return
	var search: Dictionary = b.reachable_for(u)
	var best = null
	var best_key := INF
	for t in search["cost"]:
		var cost: float = search["cost"][t]
		var key: float
		if not b.evac_zone_at(t).is_empty() and b.pips_for_move(u, cost) < u.pips:
			key = cost - 1000.0
		else:
			key = _to_zone(b, t) * 10.0 + cost * 0.01
		if key < best_key:
			best_key = key
			best = t
	if best != null and best != u.pos:
		b.move(u, best)
	if u.on_map() and b.can_extract(u):
		b.extract(u)


static func _to_zone(b, from: Vector2i) -> float:
	var best: float = INF
	for z in b.evac_zones:
		if z["open"]:
			for t in z["tiles"]:
				best = min(best, Vector2(from).distance_to(Vector2(t)))
	return best
