extends RefCounted
## A scripted Vigil player for headless runs: shoot whatever is visible, else close on the nearest living alien
## (it cheats on positions: a test driver that ends battles, not a model of a player).
## Reads: a Battle with an ai_driver set for the aliens. Writes: commands through the Battle's API.
## Does NOT touch: battle internals.

const Unit = preload("res://sim/unit.gd")


static func play(b, max_turns: int = 40) -> void:
	for turn in range(max_turns):
		if b.winner != -1:
			return
		for u in b.living(Unit.Side.VIGIL):
			if b.winner != -1:
				return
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
