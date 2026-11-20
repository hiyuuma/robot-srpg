## R07: enemy AI — deterministic decisions, no suicidal picks, retreat on low HP
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var b := Battle.create(db.maps["map_01"], db)
	var p1 := CombatUnit.create("p1", "magrade", "hiura_tetta", "player", db)
	var p2 := CombatUnit.create("p2", "longbow_09", "hozumi_tsumugi", "player", db)
	var e1 := CombatUnit.create("e1", "enemy_kaishoku_hunter", "", "enemy", db)
	b.add_unit(p1, Vector2i(5, 5))
	b.add_unit(p2, Vector2i(5, 6))
	b.add_unit(e1, Vector2i(7, 5))

	# determinism: same seed -> same decision
	var ai1 := EnemyAI.new(Srng.new(11))
	var d1: Dictionary = ai1.decide(e1, b, db)
	var ai2 := EnemyAI.new(Srng.new(11))
	var d2: Dictionary = ai2.decide(e1, b, db)
	t.eq(d1["move"], d2["move"], "same seed same move")
	t.eq(str(d1["attack"]), str(d2["attack"]), "same seed same attack")

	# attack should be valid if chosen: weapon usable from chosen cell
	if d1["attack"] != null:
		var w: Dictionary = db.weapon(d1["attack"]["weapon"])
		var reason := Weapons.check_use_on_at(e1, w, d1["move"], d1["attack"]["target"].pos, b.map)
		t.eq(reason, "", "chosen attack is legal")
	else:
		t.ok(false, "hunter should find an attack")
	# move must be inside reachable set
	var reach := b.map.reachable(e1.pos, e1.move_range(), e1.ratings(), b.occupied(e1))
	t.ok(reach.has(d1["move"]), "move within reach")

	# prefers kill / high score: place a nearly-dead target adjacent
	var weak := CombatUnit.create("wk", "kagaribi", "kajitani_suzu", "player", db)
	weak.hp = 100
	b.add_unit(weak, Vector2i(6, 5))
	var d3 := EnemyAI.new(Srng.new(11)).decide(e1, b, db)
	t.eq(d3["attack"]["target"], weak, "targets the killable unit")

	# no suicidal pick: enemy with only long-range weapons won't fire from out of range
	var m2 := CombatUnit.create("m2", "enemy_orlf_missile", "", "enemy", db)
	var b2 := Battle.create(db.maps["map_01"], db)
	var p3 := CombatUnit.create("p3", "magrade", "hiura_tetta", "player", db)
	b2.add_unit(m2, Vector2i(7, 4)); b2.add_unit(p3, Vector2i(5, 4))
	var d4 := EnemyAI.new(Srng.new(2)).decide(m2, b2, db)
	if d4["attack"] != null:
		var w4: Dictionary = db.weapon(d4["attack"]["weapon"])
		t.eq(Weapons.check_use_on_at(m2, w4, d4["move"], d4["attack"]["target"].pos, b2.map), "", "no illegal attack")
	else:
		t.ok(true, "legally holds fire")

	# retreat: damaged non-boss moves away, does not attack
	e1.hp = int(e1.max_hp() * 0.2)
	var d5 := EnemyAI.new(Srng.new(5)).decide(e1, b, db)
	t.eq(d5["attack"], null, "low HP does not attack")
	var d_before := absi(e1.pos.x - p1.pos.x) + absi(e1.pos.y - p1.pos.y)
	var d_after := absi(d5["move"].x - p1.pos.x) + absi(d5["move"].y - p1.pos.y)
	t.ok(d_after >= d_before, "retreat keeps/increases distance")

	# boss never retreats
	var boss := CombatUnit.create("bs", "enemy_dolomite", "", "enemy", db)
	boss.hp = 100
	b2.add_unit(boss, Vector2i(6, 4))
	var d6 := EnemyAI.new(Srng.new(5)).decide(boss, b2, db)
	t.ok(d6["attack"] != null or d6["move"] != boss.pos, "boss stays aggressive")
