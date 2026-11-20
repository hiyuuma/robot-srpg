## Turn/phase state machine + win/lose evaluation. No rendering.
class_name Battle
extends RefCounted

const SIDE_PLAYER := "player"
const SIDE_ENEMY := "enemy"

var map: GameMap
var db: DataDB
var units: Array = []            # CombatUnit
var turn := 1
var phase := SIDE_PLAYER
var result := ""                 # "" | "victory" | "defeat"
var log: Array = []

static func create(map_data: Dictionary, db: DataDB) -> Battle:
	var b := Battle.new()
	b.db = db
	b.map = GameMap.from_data(map_data, db.terrain)
	return b

func add_unit(u: CombatUnit, p: Vector2i) -> void:
	u.pos = p
	units.append(u)

func alive_units(side: String = "") -> Array:
	return units.filter(func(u): return u.alive() and (side == "" or u.side == side))

func unit_at(p: Vector2i) -> CombatUnit:
	for u in units:
		if u.alive() and u.pos == p:
			return u
	return null

func occupied(except: CombatUnit = null) -> Dictionary:
	var d := {}
	for u in units:
		if u.alive() and u != except:
			d[u.pos] = true
	return d

func active_side() -> Array:
	return alive_units(phase).filter(func(u): return not u.acted)

## move unit to cell (no validation against reachability here; caller checks)
func move_unit(u: CombatUnit, cell: Vector2i) -> void:
	u.pos = cell
	u.moved = true

func mark_acted(u: CombatUnit) -> void:
	u.acted = true

## end current phase: clear that side's one-turn flags, switch side, reset flags.
func end_phase() -> void:
	for u in alive_units(phase):
		for fid in u.flags.keys():
			if u.flags[fid].get("mode") == "turn":
				u.flags.erase(fid)
	if phase == SIDE_PLAYER:
		phase = SIDE_ENEMY
	else:
		phase = SIDE_PLAYER
		turn += 1
	for u in alive_units(phase):
		u.moved = false
		u.acted = false

## evaluate win/lose conditions declared in map meta. Returns updated result.
func evaluate() -> String:
	if result != "":
		return result
	var win: Dictionary = map.meta.get("win", {"type": "annihilate"})
	var lose: Dictionary = map.meta.get("lose", {"type": "all_dead"})
	if _check_lose(lose):
		result = "defeat"
	elif _check_win(win):
		result = "victory"
	return result

func _check_win(w: Dictionary) -> bool:
	match w.get("type", "annihilate"):
		"annihilate":
			return alive_units(SIDE_ENEMY).is_empty()
		"defeat_unit":
			var key: String = w.get("unit", "")
			for u in alive_units(SIDE_ENEMY):
				if u.unit_id == key or (key == "boss" and u.is_boss):
					return false
			return true
	return false

func _check_lose(l: Dictionary) -> bool:
	match l.get("type", "all_dead"):
		"all_dead":
			return alive_units(SIDE_PLAYER).is_empty()
		"units_dead":
			var pilots: Array = l.get("pilots", [])
			for u in units:
				if u.side == SIDE_PLAYER and pilots.has(u.pilot_id) and not u.alive():
					return true
			return false
		"unit_dead":
			var key: String = l.get("unit", "")
			for u in units:
				if u.unit_id == key and not u.alive():
					return true
			return false
	return false
