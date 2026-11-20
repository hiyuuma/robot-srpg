## Loads and serves all game data JSON (res://data/). Pure data access, no logic.
class_name DataDB
extends RefCounted

var units: Dictionary = {}
var pilots: Dictionary = {}
var weapons: Dictionary = {}
var spirits: Dictionary = {}
var terrain: Dictionary = {}
var growth: Dictionary = {}
var modify: Dictionary = {}
var maps: Dictionary = {}
var episodes: Array = []

static func load_all(base := "res://data") -> DataDB:
	var db := DataDB.new()
	db.units = _index(_load(base + "/units.json"))
	db.pilots = _index(_load(base + "/pilots.json"))
	db.weapons = _index(_load(base + "/weapons.json"))
	db.spirits = _index(_load(base + "/spirits.json"))
	db.terrain = _load(base + "/terrain.json")
	db.growth = _load(base + "/growth.json")
	db.modify = _load(base + "/modify.json")
	for mid in ["map_01", "map_02", "map_03"]:
		var p := "%s/maps/%s.json" % [base, mid]
		if FileAccess.file_exists(p):
			db.maps[mid] = _load(p)
	var ep_path := base + "/episodes.json"
	if FileAccess.file_exists(ep_path):
		db.episodes = _load(ep_path)
	return db

static func _load(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "missing data file: " + path)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	assert(parsed != null, "bad json: " + path)
	return parsed

static func _index(arr: Array) -> Dictionary:
	var d := {}
	for e in arr:
		d[e["id"]] = e
	return d

func unit(id: String) -> Dictionary: return units[id]
func pilot(id: String) -> Dictionary: return pilots[id]
func weapon(id: String) -> Dictionary: return weapons[id]
func spirit(id: String) -> Dictionary: return spirits[id]
func map(id: String) -> GameMap: return GameMap.from_data(maps[id], terrain)
