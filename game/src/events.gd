## Data-driven battle events from map "spawns.events" / "spawns.duels".
## Trigger types: turn / unit_dead / hp_below / annihilated (any of "triggers" or single "trigger").
## Actions: spawn units, set_win, set_lose, retreat_group, morale_all, unlock_weapon.
## Fired events return {"id","talk","units"} for the UI (talk scenario may be absent).
class_name MapEvents
extends RefCounted

var events: Array = []
var duels: Array = []
var _fired: Dictionary = {}
var _duel_fired: Dictionary = {}
var _dead_seen: Dictionary = {}

static func from_map(map_data: Dictionary) -> MapEvents:
	var e := MapEvents.new()
	var sp: Dictionary = map_data.get("spawns", {})
	e.events = sp.get("events", [])
	e.duels = sp.get("duels", [])
	return e

static func _trigs(def: Dictionary) -> Array:
	if def.has("triggers"):
		return def["triggers"]
	if def.has("trigger"):
		return [def["trigger"]]
	return []

func _is_fired(def: Dictionary) -> bool:
	return _fired.has(def.get("id", JSON.stringify(def)))

## called by Battle.end_phase() after the phase switch
func on_phase_start(battle: Battle) -> Array:
	var out: Array = []
	for d in events:
		if _is_fired(d):
			continue
		for tr in _trigs(d):
			if tr.get("type") == "turn" and int(tr.get("turn", -1)) == battle.turn \
					and tr.get("phase", "player") == battle.phase:
				out.append(_fire(d, battle))
				break
	return out

## called via Battle.poll_events() after combat resolution
func on_units_dead(battle: Battle) -> Array:
	var out: Array = []
	for u in battle.units:
		if u.hp <= 0 and not _dead_seen.has(u.id):
			_dead_seen[u.id] = true
			for d in events:
				if _is_fired(d):
					continue
				for tr in _trigs(d):
					if tr.get("type") == "unit_dead" and tr.get("unit", "") == u.unit_id:
						out.append(_fire(d, battle))
						break
	for d in events:
		if _is_fired(d):
			continue
		for tr in _trigs(d):
			var ttype: String = tr.get("type", "")
			if ttype == "hp_below":
				for u in battle.alive_units():
					if u.unit_id == tr.get("unit", "") \
							and u.hp * 100 <= int(tr.get("pct", 50)) * u.max_hp():
						out.append(_fire(d, battle))
						break
			elif ttype == "annihilated":
				if battle.alive_units(Battle.SIDE_ENEMY).is_empty():
					out.append(_fire(d, battle))
					break
	return out

## pre-combat talk id for a unit pair ("" if none / already played)
func duel_for(att: CombatUnit, def: CombatUnit) -> String:
	for d in duels:
		var ids: Array = d.get("units", [])
		if ids.size() < 2:
			continue
		var key := "%s|%s" % [ids[0], ids[1]]
		if _duel_fired.has(key):
			continue
		if (ids[0] == att.unit_id and ids[1] == def.unit_id) \
				or (ids[1] == att.unit_id and ids[0] == def.unit_id):
			_duel_fired[key] = true
			return d.get("talk", "")
	return ""

func _fire(def: Dictionary, battle: Battle) -> Dictionary:
	_fired[def.get("id", JSON.stringify(def))] = true
	var spawned: Array = []
	for sd in def.get("units", []):
		spawned.append(Spawner.spawn(battle, sd, battle.db))
	for a in def.get("actions", []):
		_apply_action(a, battle)
	return {"id": def.get("id", ""), "talk": def.get("talk", ""), "units": spawned}

func _apply_action(a: Dictionary, battle: Battle) -> void:
	match a.get("type", ""):
		"set_win":
			battle.map.meta["win"] = a["win"]
		"set_lose":
			battle.map.meta["lose"] = a["lose"]
		"retreat_group":
			for u in battle.alive_units():
				if u.group == a.get("group", ""):
					u.retreated = true
		"morale_all":
			for u in battle.alive_units(a.get("side", "")):
				u.add_morale(int(a.get("delta", 0)))
		"unlock_weapon":
			for u in battle.units:
				if u.unit_id == a.get("unit", ""):
					u.unlock_weapon(a.get("weapon", ""))
