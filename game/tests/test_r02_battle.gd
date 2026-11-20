## R02: phase transitions, acted management, win/lose conditions
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var b := Battle.create(db.maps["map_01"], db)
	var u1 := CombatUnit.create("u1", "magrade", "hiura_tetta", "player", db)
	var u2 := CombatUnit.create("u2", "kestrel_07", "sena_wataru", "player", db)
	var e1 := CombatUnit.create("e1", "enemy_crust_walker", "", "enemy", db)
	var boss := CombatUnit.create("boss1", "enemy_dolomite", "", "enemy", db)
	b.add_unit(u1, Vector2i(3, 3))
	b.add_unit(u2, Vector2i(4, 3))
	b.add_unit(e1, Vector2i(8, 3))
	b.add_unit(boss, Vector2i(10, 3))
	t.eq(b.turn, 1, "turn 1")
	t.eq(b.phase, "player", "player phase first")
	t.eq(b.alive_units("player").size(), 2, "2 player units")
	t.eq(b.unit_at(Vector2i(3, 3)), u1, "unit_at finds u1")
	t.ok(b.occupied().has(Vector2i(8, 3)), "occupied enemy cell")

	b.move_unit(u1, Vector2i(5, 3))
	t.ok(u1.moved, "moved flag set")
	b.mark_acted(u1)
	t.eq(b.active_side().size(), 1, "u2 still actionable")

	# flag clearing on phase end
	u1.flags["tekppai"] = {"mode": "turn"}
	u2.flags["hirameki"] = {"mode": "once"}
	b.end_phase()
	t.eq(b.phase, "enemy", "enemy phase")
	t.ok(not u1.has_flag("tekppai"), "turn flag cleared at phase end")
	t.ok(u2.has_flag("hirameki"), "once flag persists")
	t.ok(not e1.acted and not e1.moved, "enemy side reset")

	b.end_phase()
	t.eq(b.phase, "player", "back to player")
	t.eq(b.turn, 2, "turn 2")
	t.ok(not u1.acted and not u1.moved, "player reset")

	# win: defeat boss (map_01 win = defeat_unit "boss")
	t.eq(b.evaluate(), "", "no result yet")
	e1.hp = 0
	t.eq(b.evaluate(), "", "boss alive -> still no result")
	boss.hp = 0
	t.eq(b.evaluate(), "victory", "boss dead -> victory")

	# lose: required pilots dead
	var b2 := Battle.create(db.maps["map_01"], db)
	var p1 := CombatUnit.create("p1", "magrade", "hiura_tetta", "player", db)
	var p2 := CombatUnit.create("p2", "kestrel_07", "sena_wataru", "player", db)
	var e2 := CombatUnit.create("e2", "enemy_crust_walker", "", "enemy", db)
	b2.add_unit(p1, Vector2i(3, 3)); b2.add_unit(p2, Vector2i(4, 3)); b2.add_unit(e2, Vector2i(8, 3))
	p1.hp = 0
	t.eq(b2.evaluate(), "defeat", "hiura_tetta dead -> defeat")

	# annihilate win type
	var ann := Battle.create({"rows": ["..", ".."], "legend": {}, "win": {"type": "annihilate"}, "lose": {"type": "all_dead"}}, db)
	var q := CombatUnit.create("q", "magrade", "hiura_tetta", "player", db)
	var z := CombatUnit.create("z", "enemy_crust_walker", "", "enemy", db)
	ann.add_unit(q, Vector2i(0, 0)); ann.add_unit(z, Vector2i(1, 1))
	z.hp = 0
	t.eq(ann.evaluate(), "victory", "annihilate victory")
