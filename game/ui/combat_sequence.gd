## Build presentation steps from resolve_attack output (no combat math).
class_name CombatSequence
extends RefCounted

static func hp_snapshot(att: CombatUnit, def: CombatUnit) -> Dictionary:
	return {
		"att_hp": att.hp,
		"def_hp": def.hp,
		"att_max": att.max_hp(),
		"def_max": def.max_hp(),
	}

static func build_steps(att: CombatUnit, def: CombatUnit, wpn_id: String, res: Dictionary, db: DataDB, snap: Dictionary) -> Array:
	var steps: Array = []
	if not res.get("ok", false):
		return steps
	steps.append(_step(att, def, wpn_id, res, snap, db))
	if res.has("counter"):
		var cr: Dictionary = res["counter"]
		if cr.get("ok", false):
			var mid := {
				"att_hp": att.hp,
				"def_hp": def.hp,
				"att_max": snap.att_max,
				"def_max": snap.def_max,
			}
			steps.append(_step(def, att, String(cr.get("weapon", "")), cr, mid, db))
	return steps

static func _step(att: CombatUnit, def: CombatUnit, wpn_id: String, res: Dictionary, snap: Dictionary, db: DataDB) -> Dictionary:
	var wpn: Dictionary = db.weapon(wpn_id) if wpn_id != "" else {}
	var morale_need := int(wpn.get("morale", 0))
	return {
		"att": att,
		"def": def,
		"weapon_id": wpn_id,
		"weapon_name": wpn.get("name", wpn_id),
		"melee": wpn.get("attr", "melee") == "melee",
		"cutin": morale_need >= 105,
		"hit": res.get("hit", false),
		"damage": int(res.get("damage", 0)),
		"crit": res.get("crit", false),
		"destroyed": res.get("destroyed", false),
		"att_hp_start": snap.att_hp,
		"att_hp_end": att.hp,
		"def_hp_start": snap.def_hp,
		"def_hp_end": def.hp,
		"att_max": snap.att_max,
		"def_max": snap.def_max,
	}