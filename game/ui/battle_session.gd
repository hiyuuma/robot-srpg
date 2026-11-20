## UI-facing wrapper around engine types. No duplicate combat math.
class_name BattleSession
extends RefCounted

var db: DataDB
var battle: Battle
var party: Party
var rng: Srng
var spirits: Spirits
var ai: EnemyAI

var episode: Dictionary = {}

## scenario JSON path for a talk id ("" if absent; parallel production safe)
static func scenario_path(talk: String) -> String:
	if talk == "":
		return ""
	var p := "res://data/scenarios/%s.json" % talk
	return p if FileAccess.file_exists(p) else ""

static func bootstrap_episode(ep: Dictionary, db: DataDB, party: Party, rng: Srng) -> BattleSession:
	var s := BattleSession.new()
	s.db = db
	s.episode = ep
	s.battle = Battle.create(db.maps[ep["map"]], db)
	s.battle.spawn_mods = party.mods
	s.battle.spawn_unlocks = party.unlocks
	s.party = party
	s.rng = rng
	s.spirits = Spirits.new(db)
	s.ai = EnemyAI.new(rng)
	Spawner.deploy_initial(s.battle, db)
	return s

static func bootstrap_map01(seed: int = 42) -> BattleSession:
	var s := BattleSession.new()
	s.db = DataDB.load_all()
	s.party = Party.new(s.db)
	s.rng = Srng.new()
	s.rng.seed_rng(seed)
	s.spirits = Spirits.new(s.db)
	s.ai = EnemyAI.new(s.rng)
	var ep: Dictionary = s.db.episodes[0] if s.db.episodes.size() > 0 else {"map": "map_01"}
	s.episode = ep
	s.battle = Battle.create(s.db.maps[ep["map"]], s.db)
	s.battle.spawn_mods = s.party.mods
	s.battle.spawn_unlocks = s.party.unlocks
	Spawner.deploy_initial(s.battle, s.db)
	return s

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
