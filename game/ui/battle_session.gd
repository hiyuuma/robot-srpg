## UI-facing wrapper around engine types. No duplicate combat math.
class_name BattleSession
extends RefCounted

var db: DataDB
var battle: Battle
var party: Party
var rng: Srng
var spirits: Spirits
var ai: EnemyAI

static func bootstrap_map01(seed: int = 42) -> BattleSession:
	var s := BattleSession.new()
	s.db = DataDB.load_all()
	s.battle = Battle.create(s.db.maps["map_01"], s.db)
	s.party = Party.new(s.db)
	s.rng = Srng.new()
	s.rng.seed_rng(seed)
	s.spirits = Spirits.new(s.db)
	s.ai = EnemyAI.new(s.rng)
	_deploy_map01(s)
	return s

static func _deploy_map01(s: BattleSession) -> void:
	var b := s.battle
	var db := s.db
	var mods := s.party.mods
	var u1 := CombatUnit.create("u1", "magrade", "hiura_tetta", "player", db, mods.get("magrade", {}))
	var u2 := CombatUnit.create("u2", "kestrel_07", "sena_wataru", "player", db, mods.get("kestrel_07", {}))
	var e1 := CombatUnit.create("e1", "enemy_crust_walker", "", "enemy", db)
	var boss := CombatUnit.create("boss1", "enemy_dolomite", "", "enemy", db)
	boss.is_boss = true
	b.add_unit(u1, Vector2i(3, 3))
	b.add_unit(u2, Vector2i(4, 3))
	b.add_unit(e1, Vector2i(8, 3))
	b.add_unit(boss, Vector2i(10, 3))

func selected_reachable(unit: CombatUnit) -> Dictionary:
	return battle.map.reachable(unit.pos, unit.move_range(), unit.ratings(), battle.occupied(unit))

func weapons_on_target_at(unit: CombatUnit, from: Vector2i, target_pos: Vector2i) -> Array:
	var out: Array = []
	for wid in unit.weapon_ids():
		var w: Dictionary = db.weapon(wid)
		if Weapons.check_use_on_at(unit, w, from, target_pos, battle.map) == "":
			out.append(wid)
	return out

func attackable_from(unit: CombatUnit, from: Vector2i) -> Dictionary:
	var cells := {}
	for u in battle.alive_units("enemy" if unit.side == "player" else "player"):
		if weapons_on_target_at(unit, from, u.pos).size() > 0:
			cells[u.pos] = true
	return cells

func combat_preview(att: CombatUnit, def: CombatUnit, wpn_id: String, stance: String) -> Dictionary:
	var wpn: Dictionary = db.weapon(wpn_id)
	return {
		"att_hp": att.hp,
		"att_hp_max": att.max_hp(),
		"def_hp": def.hp,
		"def_hp_max": def.max_hp(),
		"hit_pct": Combat.hit_rate(att, def, wpn, battle.map, stance),
		"crit_pct": Combat.crit_pct(att, def, wpn),
		"damage_est": Combat.base_damage(att, def, wpn, battle.map, stance),
		"weapon_name": wpn.get("name", wpn_id),
	}
