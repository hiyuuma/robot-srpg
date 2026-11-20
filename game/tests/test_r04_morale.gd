## R04: morale rules — init 100, range 50..150, event deltas, damage coefficient, weapon morale gate
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var u := CombatUnit.create("u", "magrade", "hiura_tetta", "player", db)
	t.eq(u.morale, 100, "initial morale 100")
	u.add_morale(60)
	t.eq(u.morale, 150, "clamped at 150")
	u.add_morale(-200)
	t.eq(u.morale, 50, "clamped at 50")
	u.add_morale(10)
	t.eq(u.morale, 60, "delta applied")

	# events
	var b := Battle.create(db.maps["map_01"], db)
	var a := CombatUnit.create("a", "magrade", "hiura_tetta", "player", db)
	var d := CombatUnit.create("d", "enemy_crust_walker", "", "enemy", db)
	var a2 := CombatUnit.create("a2", "kagaribi", "kajitani_suzu", "player", db)
	b.add_unit(a, Vector2i(3, 3)); b.add_unit(a2, Vector2i(4, 3)); b.add_unit(d, Vector2i(8, 3))
	Morale.on_hit(a)
	t.eq(a.morale, 102, "attacker hit +2")
	Morale.on_damaged(d)
	t.eq(d.morale, 102, "damaged +2")
	Morale.on_evade(d)
	t.eq(d.morale, 103, "evade +1")
	d.hp = 0
	Morale.on_kill(a)
	t.eq(a.morale, 107, "kill +5")
	t.eq(a.kills, 1, "kill count")
	Morale.on_unit_destroyed(b, a2)  # simulate a2 destroyed -> a -5
	t.eq(a.morale, 102, "ally down -5 to others")

	# morale affects damage: morale 150 vs 100 scales atk x1.5
	var att := CombatUnit.create("x", "magrade", "hiura_tetta", "player", db)
	var tgt := CombatUnit.create("y", "enemy_imp_heavy", "", "enemy", db)
	b.add_unit(att, Vector2i(5, 5)); b.add_unit(tgt, Vector2i(6, 5))
	var wpn: Dictionary = db.weapon("w_magrade_1")
	var d100 := Combat.base_damage(att, tgt, wpn, b.map)
	att.morale = 150
	var d150 := Combat.base_damage(att, tgt, wpn, b.map)
	t.ok(d150 > d100, "higher morale -> more damage")
	# weapon morale gate: 紅炉断鉄掌 needs 120
	var hissatsu: Dictionary = db.weapon("w_magrade_4")
	att.morale = 119
	t.eq(Weapons.check_use(att, hissatsu, tgt.pos), "morale_low", "morale gate blocks at 119")
	att.morale = 120
	t.eq(Weapons.check_use(att, hissatsu, tgt.pos), "", "morale gate opens at 120")
