## Basic enemy AI, DESIGN §9. Deterministic via injected Srng (tie-breaks only).
## decide() -> {"move": Vector2i, "attack": {"target": CombatUnit, "weapon": wid} | null}
class_name EnemyAI
extends RefCounted

const RETREAT_HP := 0.30  # below 30% HP non-boss units withdraw

var rng: Srng

func _init(_rng: Srng) -> void:
	rng = _rng

## score a (unit, weapon, target) attack option; higher is better
func _score(att: CombatUnit, def: CombatUnit, wpn: Dictionary, map: GameMap) -> float:
	var dmg := float(Combat.base_damage(att, def, wpn, map))
	var pct := Combat.hit_rate(att, def, wpn, map, "counter") / 100.0
	var score := dmg * pct
	if dmg >= def.hp:
		score += 5000.0  # kill bonus
	score -= pct * float(def.hp) * 0.0
	return score

## pick move destination + attack for one unit (targets = opposing side)
func decide(u: CombatUnit, b: Battle, db: DataDB) -> Dictionary:
	var out := {"move": u.pos, "attack": null}
	var targets := b.alive_units("enemy" if u.side == "player" else "player")
	if targets.is_empty():
		return out

	# low HP non-boss: retreat (maximize distance to nearest enemy), no attack
	if not u.is_boss and u.hp < u.max_hp() * RETREAT_HP:
		out["move"] = _retreat_cell(u, b)
		return out

	var reach := b.map.reachable(u.pos, u.move_range(), u.ratings(), b.occupied(u))
	var best := {"score": -1.0}
	for cell in reach.keys():
		for tgt in targets:
			for wid in u.weapon_ids():
				var w: Dictionary = db.weapon(wid)
				if cell != u.pos and not w.get("p", false):
					continue  # non-P weapons can't fire after moving
				if Weapons.check_use_on_at(u, w, cell, tgt.pos, b.map) != "":
					continue
				var s := _score(u, tgt, w, b.map)
				if s > best["score"]:
					best = {"score": s, "cell": cell, "target": tgt, "wid": wid}
	if best["score"] >= 0.0:
		out["move"] = best["cell"]
		out["attack"] = {"target": best["target"], "weapon": best["wid"]}
		return out

	# no attack possible: advance toward nearest target
	var near := _nearest(u.pos, targets)
	out["move"] = _approach(u, near.pos, reach, b)
	return out

func _nearest(p: Vector2i, targets: Array) -> CombatUnit:
	var best: CombatUnit = null
	var bd := 1 << 30
	for t in targets:
		var d: int = absi(p.x - t.pos.x) + absi(p.y - t.pos.y)
		if d < bd:
			bd = d
			best = t
	return best

func _approach(u: CombatUnit, goal: Vector2i, reach: Dictionary, b: Battle) -> Vector2i:
	var best := u.pos
	var bd: int = absi(u.pos.x - goal.x) + absi(u.pos.y - goal.y)
	var keys := reach.keys()
	# deterministic shuffle for tie-breaks
	for i in range(keys.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = keys[i]; keys[i] = keys[j]; keys[j] = tmp
	for cell in keys:
		var d: int = absi(cell.x - goal.x) + absi(cell.y - goal.y)
		if d < bd:
			bd = d
			best = cell
	return best

func _retreat_cell(u: CombatUnit, b: Battle) -> Vector2i:
	var threats := b.alive_units("enemy" if u.side == "player" else "player")
	var reach := b.map.reachable(u.pos, u.move_range(), u.ratings(), b.occupied(u))
	var best := u.pos
	var best_d := -1.0
	for cell in reach.keys():
		var d: int = 1 << 30
		for t in threats:
			d = mini(d, absi(cell.x - t.pos.x) + absi(cell.y - t.pos.y))
		if threats.is_empty():
			d = 0
		if d > best_d:
			best_d = d
			best = cell
	return best
