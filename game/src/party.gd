## Party-level persistent state: funds, pilot growth, unit modifications.
## Pilots live in db.pilots and are mutated in place (single source of truth).
class_name Party
extends RefCounted

var db: DataDB
var funds := 0
var mods: Dictionary = {}     # unit_id -> {param: stage}
var roster: Dictionary = {}   # pilot_id -> true (officially joined, deployable)
var features: Dictionary = {} # feature flag -> true ("modify", "swap")
var unlocks: Dictionary = {}  # unit_id -> {weapon_id: true} (e.g. eldmir finisher)
var meta: Dictionary = {}     # free-form progress meta (resume_ep etc.); absent in old saves

func _init(_db: DataDB) -> void:
	db = _db

func pilot(id: String) -> Dictionary:
	return db.pilots[id]

## ---- experience / levels ----
const EXP_HIT := 10
static func exp_for_kill(att_lv: int, def_lv: int) -> int:
	return maxi(10, 40 + (def_lv - att_lv) * 10)

## returns number of level-ups
func give_exp(pilot_id: String, amount: int) -> int:
	var p := pilot(pilot_id)
	p["exp"] = int(p.get("exp", 0)) + amount
	var ups := 0
	var need: int = int(db.growth.get("exp_per_level", 100))
	while p["exp"] >= need:
		p["exp"] -= need
		_level_up(p)
		ups += 1
	if ups > 0:
		GameAudio.play_se("levelup")
	return ups

func _level_up(p: Dictionary) -> void:
	p["level"] = int(p["level"]) + 1
	var g: Dictionary = db.growth.get(p["id"], db.growth.get("default", {}))
	for k in g:
		if p.has(k):
			p[k] = int(p[k]) + int(g[k])
	p["sp_max"] = int(p.get("sp_max", p.get("sp", 0))) + int(g.get("sp", 0))
	p["sp"] = p["sp_max"]

## ---- funds ----
func reward_kill(u: CombatUnit) -> int:
	var f := int(u.data().get("fund", 0))
	funds += f
	return f

## ---- roster / feature flags / weapon unlocks (episode rewards) ----
func join(pilot_id: String) -> void:
	roster[pilot_id] = true

func joined(pilot_id: String) -> bool:
	return roster.get(pilot_id, false)

func deployable() -> Array:
	return roster.keys()

func unlock(feature: String) -> void:
	features[feature] = true

func has_feature(feature: String) -> bool:
	return features.get(feature, false)

func learn_unlock(unit_id: String, wid: String) -> void:
	if not unlocks.has(unit_id):
		unlocks[unit_id] = {}
	unlocks[unit_id][wid] = true

## apply an episode reward dict: {funds, join[], features[], unlocks{unit:[wid]}}
func apply_reward(reward: Dictionary) -> void:
	funds += int(reward.get("funds", 0))
	for pid in reward.get("join", []):
		join(pid)
	for f in reward.get("features", []):
		unlock(f)
	for uid in reward.get("unlocks", {}):
		for wid in reward["unlocks"][uid]:
			learn_unlock(uid, wid)

## ---- modification (unit-side, 10 stages) ----
func mod_stage(unit_id: String, param: String) -> int:
	return int(mods.get(unit_id, {}).get(param, 0))

func mod_cost(param: String, stage: int) -> int:
	var tbl: Dictionary = db.modify.get("params", {})
	if not tbl.has(param):
		return -1
	return int(tbl[param]["base"]) * (stage + 1)

## returns "" or reason
func modify(unit_id: String, param: String) -> String:
	var max_stage: int = int(db.modify.get("max_stage", 10))
	var stage := mod_stage(unit_id, param)
	if mod_cost(param, stage) < 0:
		return "unknown_param"
	if stage >= max_stage:
		return "max_stage"
	var cost := mod_cost(param, stage)
	if funds < cost:
		return "funds_short"
	funds -= cost
	if not mods.has(unit_id):
		mods[unit_id] = {}
	mods[unit_id][param] = stage + 1
	return ""

## ---- save / load ----
const SAVE_VERSION := 1

func serialize() -> Dictionary:
	var pilots := {}
	for pid in db.pilots:
		pilots[pid] = db.pilots[pid].duplicate(true)
	return {"version": SAVE_VERSION, "funds": funds, "mods": mods.duplicate(true),
		"roster": roster.duplicate(true), "features": features.duplicate(true),
		"unlocks": unlocks.duplicate(true), "pilots": pilots, "meta": meta.duplicate(true)}

static func deserialize(db: DataDB, d: Dictionary) -> Party:
	var p := Party.new(db)
	p.funds = int(d.get("funds", 0))
	p.mods = d.get("mods", {})
	p.roster = d.get("roster", {})
	p.features = d.get("features", {})
	p.unlocks = d.get("unlocks", {})
	p.meta = d.get("meta", {})
	for pid in d.get("pilots", {}):
		db.pilots[pid] = d["pilots"][pid]
	return p

func save(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(serialize(), "  "))
	return true

static func load(db: DataDB, path: String) -> Party:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", -1)) != SAVE_VERSION:
		return null
	return deserialize(db, d)
