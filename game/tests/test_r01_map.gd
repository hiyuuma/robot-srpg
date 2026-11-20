## R01: map / terrain / movement range / path / adaptation
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var m := db.map("map_01")
	t.eq(m.width, 14, "map width")
	t.eq(m.height, 10, "map height")
	t.eq(m.terrain_id_at(Vector2i(0, 3)), "factory", "factory terrain at west")
	t.eq(m.terrain_at(Vector2i(0, 0)).evade, 20, "forest evade bonus")
	t.eq(m.terrain_at(Vector2i(0, 3)).def, 15, "factory def bonus")

	# uniform land unit (rating A everywhere, land S)
	var rat := {"air": "A", "land": "S", "sea": "C", "space": "B"}
	var start := Vector2i(3, 3)
	var reach := m.reachable(start, 3, rat)
	t.eq(reach[start], 3, "start cell included")
	t.ok(reach.has(Vector2i(4, 3)), "adjacent reachable")
	t.ok(not reach.has(Vector2i(0, 0)), "far forest unreachable with move 3")
	# forest costs 2: from (3,3) move 3, cell (2,2) is forest at dist 2 -> cost 2 ok
	t.ok(reach.has(Vector2i(2, 2)), "forest within cost")

	# sea cells require sea rating; sea cost2 + C penalty2 = 4 each
	var reach6 := m.reachable(Vector2i(0, 8), 4, rat)
	# (0,9) is sea, cost 2+2=4 -> exactly reachable with move 4
	t.ok(reach6.has(Vector2i(0, 9)), "sea cell reachable for sea-C unit at cost 4")
	t.ok(not m.reachable(Vector2i(0, 8), 3, rat).has(Vector2i(0, 9)), "sea cell needs cost 4, not 3")
	# sea-D unit cannot enter sea
	var rat_d := {"air": "A", "land": "S", "sea": "D", "space": "B"}
	t.eq(m.enter_cost(Vector2i(0, 9), rat_d), -1, "sea-D impassable")
	# blocked terrain
	t.eq(m.enter_cost(Vector2i(0, 0), rat), 2, "forest cost 2 +0 (land S)")
	t.eq(m.enter_cost(Vector2i(0, 0), {"air":"A","land":"B","sea":"A","space":"A"}), 3, "forest cost 2 +1 (land B)")
	# find_path
	var path := m.find_path(Vector2i(3, 3), Vector2i(5, 3), 6, rat)
	t.eq(path[0], Vector2i(3, 3), "path starts at start")
	t.eq(path[-1], Vector2i(5, 3), "path ends at goal")
	t.ok(path.size() >= 3, "path nontrivial")
	# occupied blocks
	var occ := {Vector2i(4, 3): true}
	var path2 := m.find_path(Vector2i(3, 3), Vector2i(5, 3), 6, rat, occ)
	t.ok(not path2.has(Vector2i(4, 3)), "path avoids occupied cell")

	# RNG determinism
	var r1: Srng = Srng.new(42)
	var r2: Srng = Srng.new(42)
	var ok_same := true
	for i in 20:
		if r1.next_u32() != r2.next_u32():
			ok_same = false
	t.ok(ok_same, "same seed -> same stream")
	var r3: Srng = Srng.new(43)
	t.ok(r3.next_u32() != Srng.new(42).next_u32(), "different seed -> different stream")
