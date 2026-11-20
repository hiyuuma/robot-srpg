## Combat calculation, DESIGN §8. All randomness goes through injected Srng.
class_name Combat
extends RefCounted

const ADAPT_MOD := {"S": 1.1, "A": 1.0, "B": 0.9, "C": 0.8, "D": 0.5}
const SIZE_MOD_PER_RANK := 0.10

## Q02 adopted option B: pilot melee/ranged adds (stat - 100) * 0.5 to the
## attack side of base_damage. Var (not const) so the balance harness can
## still A/B/C without editing code.
static var offense_coef := 0.5

## defender stance: "none" | "counter" | "defend" | "evade"
static func hit_rate(att: CombatUnit, def: CombatUnit, wpn: Dictionary, map: GameMap, def_stance := "none") -> float:
	if att.has_flag("hicchuu"):
		return 100.0
	if def.has_flag("hirameki"):
		return 0.0
	var a_aim := att.aim() + int(att.pilot().get("hit", 0))
	var d_mob := def.mobility() + int(def.pilot().get("evade", 0))
	var r := float(wpn.get("hit", 0)) + (a_aim - d_mob) * 0.5
	r += 5.0 * (att.size_rank() - def.size_rank())  # bigger defender is easier to hit
	r -= float(map.terrain_at(def.pos).get("evade", 0))
	if att.has_flag("shuutyuu"):
		r += 30.0
	if def.has_flag("shuutyuu"):
		r -= 30.0
	if def_stance == "evade":
		r *= 0.5
	return clampf(r, 0.0, 100.0)

static func crit_pct(att: CombatUnit, def: CombatUnit, wpn: Dictionary) -> float:
	var a := int(att.pilot().get("skill", 0))
	var d := int(def.pilot().get("skill", 0))
	return clampf(10.0 + (a - d) * 0.3 + float(wpn.get("ct", 0)), 0.0, 100.0)

static func base_damage(att: CombatUnit, def: CombatUnit, wpn: Dictionary, map: GameMap, def_stance := "none") -> int:
	var domain: String = map.terrain_at(def.pos).get("domain", "land")
	var adapt: float = ADAPT_MOD[String(att.ratings().get(domain, "A"))]
	var size_mod := 1.0 + SIZE_MOD_PER_RANK * (att.size_rank() - def.size_rank())
	var wpn_mod := 1.0 + 0.05 * int(att.mods.get("weapon", 0))
	var attr: String = wpn.get("attr", "melee")
	var p_stat := float(att.pilot().get(attr, 100))
	var raw: float = float(wpn["power"]) * wpn_mod * (att.morale / 100.0) * size_mod * adapt \
		+ (p_stat - 100.0) * offense_coef \
		- float(def.armor()) * (def.morale / 100.0)
	if att.has_flag("nekketsu"):
		raw *= 2.0
	if def.has_flag("tekppai"):
		raw *= 0.25
	if def_stance == "defend":
		raw *= 0.5
	return maxi(0, int(round(raw)))

## resolve one attack. opts: {"stance": "none|counter|defend|evade", "counter_weapon": wid}
static func resolve_attack(att: CombatUnit, def: CombatUnit, wpn_id: String, battle: Battle, rng: Srng, opts := {}) -> Dictionary:
	var db := battle.db
	var wpn: Dictionary = db.weapon(wpn_id)
	var res := {"att": att.id, "def": def.id, "weapon": wpn_id, "ok": false}
	var reason := Weapons.check_use(att, wpn, def.pos)
	if reason != "":
		res["reason"] = reason
		return res
	Weapons.consume(att, wpn)
	att.acted = true
	res["ok"] = true
	var stance: String = opts.get("stance", "counter")
	var pct := hit_rate(att, def, wpn, battle.map, stance)
	res["hit_pct"] = pct
	var hit := true
	if def.has_flag("hirameki"):
		hit = false
		def.consume_flag("hirameki")
	elif not att.has_flag("hicchuu"):
		hit = rng.chance(pct)
	att.consume_flag("hicchuu")
	res["hit"] = hit
	if hit:
		var crit := rng.chance(crit_pct(att, def, wpn))
		var dmg := base_damage(att, def, wpn, battle.map, stance)
		dmg = int(dmg * rng.next_f_range(0.9, 1.1))
		if crit:
			dmg = int(dmg * 1.25)
		res["crit"] = crit
		res["damage"] = dmg
		def.hp = maxi(0, def.hp - dmg)
		Morale.on_hit(att)
		if def.alive():
			Morale.on_damaged(def)
		else:
			res["destroyed"] = true
			Morale.on_kill(att)
			Morale.on_unit_destroyed(battle, def)
		att.consume_flag("nekketsu")
	else:
		Morale.on_evade(def)
	# counterattack
	if stance == "counter" and def.alive():
		var cw := _pick_counter(def, att, db)
		if cw != "":
			res["counter"] = resolve_attack(def, att, cw, battle, rng, {"stance": "none"})
	return res

static func _pick_counter(def: CombatUnit, att: CombatUnit, db: DataDB) -> String:
	var best := ""
	var best_pow := -1
	for wid in def.weapon_ids():
		var w: Dictionary = db.weapon(wid)
		if Weapons.can_use(def, w, att.pos) and int(w["power"]) > best_pow:
			best = wid
			best_pow = int(w["power"])
	return best

