## Runtime unit instance = unit data + pilot + battle state. No rendering.
class_name CombatUnit
extends RefCounted

const MORALE_MIN := 50
const MORALE_MAX := 150
const SIZE_RANK := {"S": 0, "M": 1, "L": 2, "LL": 3}

var id: String                 # instance id (unique per battle)
var unit_id: String
var pilot_id: String           # "" => use unit.inline pilot stats
var side: String               # "player" | "enemy"
var pos: Vector2i
var hp: int
var en: int
var morale: int = 100
var ammo: Dictionary = {}      # weapon_id -> remaining
var moved := false
var acted := false             # attack/action done this phase
var flags: Dictionary = {}     # spirit effects: id -> {"mode":"once"|"turn"}
var mods: Dictionary = {}      # param -> stage 0..10 (unit-side modifications)
var kills := 0
var is_boss := false
var group := ""                # spawn group tag (retreat_group events etc.)
var retreated := false         # removed from battle without being destroyed
var unlocked: Dictionary = {}  # weapon_id -> true (unlocks locked_weapons)

var _u: Dictionary = {}        # static unit data
var _p: Dictionary = {}        # pilot data (stats incl. level/exp/sp)

static func create(inst_id: String, unit_id: String, pilot_id: String, side: String, db: DataDB, mods := {}) -> CombatUnit:
	var c := CombatUnit.new()
	c.id = inst_id
	c.unit_id = unit_id
	c.pilot_id = pilot_id
	c.side = side
	c._u = db.unit(unit_id)
	c._p = db.pilots.get(pilot_id, c._u.get("pilot", {}))
	c.mods = mods
	c.hp = c.max_hp()
	c.en = c.max_en()
	c.morale = c._u.get("morale_init", 100)
	c.is_boss = c._u.get("boss", false)
	for wid in c._u.get("weapons", []):
		var w: Dictionary = db.weapon(wid)
		if int(w.get("ammo", -1)) > 0:
			c.ammo[wid] = int(w["ammo"])
	return c

func pilot() -> Dictionary: return _p
func data() -> Dictionary: return _u

func _mod(param: String) -> int:
	return int(mods.get(param, 0))

func max_hp() -> int: return int(_u["hp"]) * (100 + _mod("hp") * 5) / 100
func max_en() -> int: return int(_u["en"]) * (100 + _mod("en") * 5) / 100
func armor() -> int: return int(_u["armor"]) * (100 + _mod("armor") * 5) / 100
func mobility() -> int: return int(_u["mobility"]) * (100 + _mod("mobility") * 5) / 100
func aim() -> int: return int(_u["aim"]) * (100 + _mod("aim") * 5) / 100
func move_range() -> int: return int(_u["move"])
func size() -> String: return _u.get("size", "M")
func size_rank() -> int: return SIZE_RANK[size()]
func ratings() -> Dictionary: return _u.get("ratings", {"air": "A", "land": "A", "sea": "C", "space": "B"})
func weapon_ids() -> Array:
	var out: Array = []
	var locked: Array = _u.get("locked_weapons", [])
	for wid in _u.get("weapons", []):
		if locked.has(wid) and not unlocked.get(wid, false):
			continue
		out.append(wid)
	return out

func unlock_weapon(wid: String) -> void:
	unlocked[wid] = true

func alive() -> bool: return hp > 0 and not retreated

func has_flag(fid: String) -> bool:
	return flags.has(fid)

func consume_flag(fid: String) -> void:
	if flags.get(fid, {}).get("mode") == "once":
		flags.erase(fid)

func add_morale(delta: int) -> void:
	morale = clampi(morale + delta, MORALE_MIN, MORALE_MAX)

func serialize() -> Dictionary:
	return {"id": id, "unit_id": unit_id, "pilot_id": pilot_id, "side": side,
		"pos": [pos.x, pos.y], "hp": hp, "en": en, "morale": morale, "ammo": ammo,
		"moved": moved, "acted": acted, "flags": flags, "mods": mods, "kills": kills,
		"group": group, "retreated": retreated, "unlocked": unlocked}

static func deserialize(d: Dictionary, db: DataDB) -> CombatUnit:
	var c := CombatUnit.create(d["id"], d["unit_id"], d["pilot_id"], d["side"], db, d.get("mods", {}))
	c.pos = Vector2i(d["pos"][0], d["pos"][1])
	c.hp = d["hp"]; c.en = d["en"]; c.morale = d["morale"]
	c.ammo = d["ammo"]; c.moved = d["moved"]; c.acted = d["acted"]
	c.flags = d["flags"]; c.kills = d["kills"]
	c.group = d.get("group", ""); c.retreated = d.get("retreated", false)
	c.unlocked = d.get("unlocked", {})
	return c
