extends RefCounted
## A scripted Vigil player for headless runs: shoot whatever is visible, else close on the nearest living alien
## (it cheats on positions: a test driver that ends battles, not a model of a player).
## Reads: a Battle with an ai_driver set for the aliens. Writes: commands through the Battle's API.
## Does NOT touch: battle internals.
##
## withdraw (off by default, so existing callers keep their numbers): once the squad is broken (half or more
## of the deployed soldiers dead, and at least as many aliens on the map as soldiers), everyone falls back to
## the craft; it takes off when all are aboard, or after 3 turns of falling back with whoever made it.

const Unit = preload("res://sim/unit.gd")


static func play(b, max_turns: int = 40, withdraw: bool = false) -> void:
	var falling_back := 0  # turns spent falling back so far; 0 while fighting
	for turn in range(max_turns):
		if b.winner != -1:
			return
		if withdraw and (falling_back > 0 or should_withdraw(b)):
			falling_back += 1
		for u in b.living(Unit.Side.VIGIL):
			if b.winner != -1:
				return
			if falling_back > 0:
				fall_back(b, u)
			else:
				_fight(b, u)
		if b.winner != -1:
			return
		if falling_back > 0 and b.can_take_off() and (falling_back > 3 or b.living(Unit.Side.VIGIL).all(func(v): return b.is_aboard(v))):
			b.take_off()
			return
		b.end_turn()


static func _fight(b, u) -> void:
	var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
	if not targets.is_empty():
		b.shoot(u, targets[0], "aimed")
		return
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


static func _nearest_alien(b, from: Vector2i) -> float:
	var best: float = INF
	for a in b.living(Unit.Side.ALIEN):
		best = min(best, Vector2(from).distance_to(Vector2(a.pos)))
	return best


static func should_withdraw(b) -> bool:
	if b.evac_zones.is_empty():
		return false
	var deployed := 0
	var dead := 0
	for v in b.units:
		if v.side == Unit.Side.VIGIL:
			deployed += 1
			if not v.alive:
				dead += 1
	return dead * 2 >= deployed and b.living(Unit.Side.ALIEN).size() >= b.living(Unit.Side.VIGIL).size()


## Aboard: shoot at whatever is in sight while waiting. Outside: walk to the cheapest craft tile in reach,
## or as close to the craft as this turn allows.
static func fall_back(b, u) -> void:
	if b.is_aboard(u):
		var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
		if not targets.is_empty():
			b.shoot(u, targets[0], "aimed")
		return
	var search: Dictionary = b.reachable_for(u)
	var best = null
	var best_key := INF
	for t in search["cost"]:
		var cost: float = search["cost"][t]
		var key: float = cost - 1000.0 if not b.evac_zone_at(t).is_empty() else _to_zone(b, t) * 10.0 + cost * 0.01
		if key < best_key:
			best_key = key
			best = t
	if best != null and best != u.pos:
		b.move(u, best)


static func _to_zone(b, from: Vector2i) -> float:
	var best: float = INF
	for z in b.evac_zones:
		if z["open"]:
			for t in z["tiles"]:
				best = min(best, Vector2(from).distance_to(Vector2(t)))
	return best
