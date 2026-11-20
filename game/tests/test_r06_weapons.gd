## R06: weapon usability — range, ammo, EN, morale, P-after-move, domain; validation
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var b := Battle.create(db.maps["map_01"], db)
	var u := CombatUnit.create("u", "kestrel_07", "sena_wataru", "player", db)
	var e := CombatUnit.create("e", "enemy_crust_walker", "", "enemy", db)
	b.add_unit(u, Vector2i(5, 5)); b.add_unit(e, Vector2i(6, 5))

	# range: rail carbine 1-3
	var carb: Dictionary = db.weapon("w_kestrel_07_2")
	t.ok(Weapons.in_range(u, carb, Vector2i(6, 5)), "dist1 in range")
	t.ok(Weapons.in_range(u, carb, Vector2i(8, 5)), "dist3 in range")
	t.ok(not Weapons.in_range(u, carb, Vector2i(9, 5)), "dist4 out of range")
	# min range: missiles 2-5 cannot fire dist1
	var msl: Dictionary = db.weapon("w_kestrel_07_3")
	t.ok(not Weapons.in_range(u, msl, Vector2i(6, 5)), "min range blocks dist1")
	t.ok(Weapons.in_range(u, msl, Vector2i(8, 5)), "missile ok at dist3")

	# ammo
	u.ammo["w_kestrel_07_2"] = 0
	t.eq(Weapons.check_use(u, carb, e.pos), "no_ammo", "ammo 0 refused")
	u.ammo["w_kestrel_07_2"] = 1
	t.eq(Weapons.check_use(u, carb, e.pos), "", "ammo 1 ok")

	# EN: micro missile has ammo; use EN weapon -> rail? use wpn with en: kestrel_07_4 EN35
	u.en = 10
	var od: Dictionary = db.weapon("w_kestrel_07_4")
	u.morale = 120
	t.eq(Weapons.check_use(u, od, Vector2i(7, 5)), "no_en", "EN shortage refused")
	u.en = 40
	t.ok(Weapons.check_use(u, od, Vector2i(7, 5)) != "no_en", "EN restored ok")

	# morale req
	u.morale = 100
	t.eq(Weapons.check_use(u, od, Vector2i(7, 5)), "morale_low", "morale req enforced")
	u.morale = 115
	t.eq(Weapons.check_use(u, od, Vector2i(7, 5)), "", "morale met")

	# P attribute after move: non-P refused, P ok
	u.moved = true
	t.eq(Weapons.check_use(u, msl, Vector2i(8, 5)), "not_p_after_move", "non-P blocked after move")
	t.eq(Weapons.check_use(u, carb, Vector2i(6, 5)), "", "P weapon ok after move")
	u.moved = false

	# domain: a land-only weapon cannot target sea
	var w2: Dictionary = db.weapon("w_enemy_crust_walker_1").duplicate()
	w2["domains"] = ["land"]
	var u2 := CombatUnit.create("u2", "enemy_crust_walker", "", "player", db)
	var sea_target := Vector2i(0, 9)  # sea cell
	b.add_unit(u2, Vector2i(0, 8))
	t.eq(Weapons.check_use_on(u2, w2, sea_target, b.map), "bad_domain", "land weapon vs sea refused")
	t.eq(Weapons.check_use_on(u2, w2, Vector2i(0, 7), b.map), "", "land weapon vs land ok")

	# validation: real data clean
	var errs := Validate.all(db)
	t.eq(errs.size(), 0, "no validation errors: %s" % str(errs))
