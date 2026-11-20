## C01: map_02 / map_03 data — validation, dimensions, spawn sanity, reachability
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	t.eq(Validate.all(db), [], "data validation clean incl. new maps")
	t.ok(db.maps.has("map_02"), "map_02 loaded")
	t.ok(db.maps.has("map_03"), "map_03 loaded")

	var m2: GameMap = db.map("map_02")
	var m3: GameMap = db.map("map_03")
	t.eq(m2.width, 16, "map_02 width 16")
	t.eq(m2.height, 12, "map_02 height 12")
	t.eq(m3.width, 18, "map_03 width 18")
	t.eq(m3.height, 14, "map_03 height 14")

	# spawn entries: known units/pilots, in-bounds, enterable terrain
	for mid in ["map_01", "map_02", "map_03"]:
		var md: Dictionary = db.maps.get(mid, {})
		var gm: GameMap = db.map(mid)
		var spawn_list: Array = md.get("spawns", {}).get("initial", [])
		var events: Array = md.get("spawns", {}).get("events", [])
		for e in events:
			spawn_list.append_array(e.get("units", []))
		for s in spawn_list:
			var label := "%s/%s" % [mid, s.get("id", "?")]
			t.ok(db.units.has(s.get("unit", "")), label + " unit exists")
			t.ok(["player", "enemy"].has(s.get("side", "")), label + " side")
			var pid: String = s.get("pilot", "")
			if pid != "":
				t.ok(db.pilots.has(pid), label + " pilot exists")
			var p := Vector2i(int(s["pos"][0]), int(s["pos"][1]))
			t.ok(gm.in_bounds(p), label + " pos in bounds")
			if gm.in_bounds(p):
				var ratings: Dictionary = db.units.get(s.get("unit", ""), {}).get("ratings", {})
				t.ok(gm.enter_cost(p, ratings) >= 0, label + " spawn cell enterable")

	# reachability: player start -> enemy boss/start cells must be path-connected
	var kratings: Dictionary = db.unit("kestrel_07")["ratings"]
	var p2 := m2.find_path(Vector2i(1, 10), Vector2i(7, 1), 99, kratings)
	t.ok(not p2.is_empty(), "map_02: player deploy -> kuze reachable")
	var p3 := m3.find_path(Vector2i(4, 12), Vector2i(14, 2), 99, kratings)
	t.ok(not p3.is_empty(), "map_03: player deploy -> marcus reachable")
	var p3b := m3.find_path(Vector2i(4, 12), Vector2i(15, 1), 99, kratings)
	t.ok(not p3b.is_empty(), "map_03: player deploy -> tessera area reachable")
	# eldmir (land S) also reaches across map_03
	var eratings: Dictionary = db.unit("eldmir")["ratings"]
	var p3c := m3.find_path(Vector2i(13, 12), Vector2i(14, 2), 99, eratings)
	t.ok(not p3c.is_empty(), "map_03: eldmir -> marcus reachable")
