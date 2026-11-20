## Grid map: terrain defs, movement cost with terrain adaptation, reachable cells, path.
## Adaptation penalty on a terrain of domain D: rating S/A=+0, B=+1, C=+2, D=impassable.
class_name GameMap
extends RefCounted

var width: int = 0
var height: int = 0
var cells: Array = []  # row-major terrain ids
var terrain: Dictionary = {}  # id -> {name,cost,evade,def,domain,block}
var meta: Dictionary = {}

static func from_data(map_data: Dictionary, terrain_table: Dictionary) -> GameMap:
	var m := GameMap.new()
	m.terrain = terrain_table
	m.meta = map_data
	m.height = map_data["rows"].size()
	m.cells.clear()
	for row in map_data["rows"]:
		for ch in row:
			var tid: String = map_data.get("legend", {}).get(ch, ch)
			m.cells.append(tid)
	m.width = m.cells.size() / m.height
	return m

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height

func terrain_id_at(p: Vector2i) -> String:
	if not in_bounds(p):
		return ""
	return cells[p.y * width + p.x]

func terrain_at(p: Vector2i) -> Dictionary:
	return terrain.get(terrain_id_at(p), {"cost": 1, "evade": 0, "def": 0, "domain": "land", "block": false})

static func rating_penalty(rating: String) -> int:
	match rating:
		"S", "A": return 0
		"B": return 1
		"C": return 2
	return -1  # D = impassable

## cost to enter cell p for unit with terrain ratings dict; -1 = cannot enter
func enter_cost(p: Vector2i, ratings: Dictionary) -> int:
	var t := terrain_at(p)
	if t.get("block", false):
		return -1
	var pen := rating_penalty(ratings.get(t.get("domain", "land"), "A"))
	if pen < 0:
		return -1
	return int(t.get("cost", 1)) + pen

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Dijkstra reachable set: returns {Vector2i: int remaining_cost}. occupied = cells blocked by units.
func reachable(start: Vector2i, move: int, ratings: Dictionary, occupied: Dictionary = {}) -> Dictionary:
	var dist := {start: 0}
	var frontier := [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		for d in DIRS:
			var nxt: Vector2i = cur + d
			if not in_bounds(nxt) or occupied.has(nxt):
				continue
			var c := enter_cost(nxt, ratings)
			if c < 0:
				continue
			var nd: int = dist[cur] + c
			if nd <= move and (not dist.has(nxt) or nd < dist[nxt]):
				dist[nxt] = nd
				frontier.append(nxt)
	var out := {}
	for k in dist:
		out[k] = move - dist[k]
	return out

## cheapest path start->goal, or [] if unreachable
func find_path(start: Vector2i, goal: Vector2i, move: int, ratings: Dictionary, occupied: Dictionary = {}) -> Array:
	var dist := {start: 0}
	var prev := {}
	var queue: Array = [start]
	while not queue.is_empty():
		queue.sort_custom(func(a, b): return dist[a] < dist[b])
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			break
		for d in DIRS:
			var nxt: Vector2i = cur + d
			if not in_bounds(nxt) or occupied.has(nxt):
				continue
			var c := enter_cost(nxt, ratings)
			if c < 0:
				continue
			var nd: int = dist[cur] + c
			if nd <= move and (not dist.has(nxt) or nd < dist[nxt]):
				dist[nxt] = nd
				prev[nxt] = cur
				queue.append(nxt)
	if not dist.has(goal):
		return []
	var path := [goal]
	var p := goal
	while p != start:
		p = prev[p]
		path.push_front(p)
	return path

func manhattan(a: Vector2i, b: Vector2i) -> int:
	return abs(a.x - b.x) + abs(a.y - b.y)
