## Creates CombatUnit instances from map "spawns" data and deploys them.
## battle.spawn_mods / battle.spawn_unlocks carry Party-side persistent data.
class_name Spawner
extends RefCounted

static func spawn(battle: Battle, def: Dictionary, db: DataDB) -> CombatUnit:
	var uid: String = def.get("unit", "")
	var u := CombatUnit.create(
		def.get("id", "x%d" % battle.units.size()),
		uid,
		def.get("pilot", ""),
		def.get("side", "enemy"),
		db,
		battle.spawn_mods.get(uid, {}))
	u.group = def.get("group", "")
	for wid in battle.spawn_unlocks.get(uid, {}):
		u.unlock_weapon(wid)
	battle.add_unit(u, Vector2i(int(def["pos"][0]), int(def["pos"][1])))
	return u

static func deploy_initial(battle: Battle, db: DataDB) -> void:
	for s in battle.map.meta.get("spawns", {}).get("initial", []):
		spawn(battle, s, db)
