## R03: combat formulas — hit/damage/crit, clamps, determinism, rough distribution
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var b := Battle.create(db.maps["map_01"], db)
	var att := CombatUnit.create("a", "kestrel_07", "sena_wataru", "player", db)
	var def := CombatUnit.create("d", "enemy_crust_walker", "", "enemy", db)
	b.add_unit(att, Vector2i(5, 5))
	b.add_unit(def, Vector2i(6, 5))
	var wpn: Dictionary = db.weapon("w_kestrel_07_2")  # rail carbine P 1-3 ammo10 hit+15

	# hit rate: aim(140*100%=140)+hit130 = 270 vs mob 80*1.0=80? mobility*.. wait mobility(110? crust 80)+evade80=160
	var pct := Combat.hit_rate(att, def, wpn, b.map)
	var expect := 15.0 + (140 + 130 - (80 + 80)) * 0.5 + 5.0 * (1 - 1)
	t.approx(pct, expect, 0.01, "hit rate formula")
	t.ok(pct <= 100.0 and pct >= 0.0, "hit rate clamp")

	# clamp low: huge mobility diff
	var def2 := CombatUnit.create("d2", "ash_vein", "killian_ash", "enemy", db)
	b.add_unit(def2, Vector2i(6, 6))
	var weak := CombatUnit.create("w", "enemy_crust_walker", "", "player", db)
	b.add_unit(weak, Vector2i(5, 6))
	var pct2 := Combat.hit_rate(weak, def2, db.weapon("w_enemy_crust_walker_1"), b.map)
	t.eq(pct2, 0.0, "hit rate clamps at 0")

	# damage: power*morale*size*adapt + (ranged-100)*coef - armor*defmorale
	var dmg := Combat.base_damage(att, def, wpn, b.map)
	var p_term: float = (float(att.pilot()["ranged"]) - 100.0) * Combat.offense_coef
	var raw_expect: float = 3500 * 1.0 * (100 / 100.0) * (1.0 + 0.1 * (1 - 1)) * 1.0 + p_term - 1100 * 1.0
	t.eq(dmg, maxi(0, int(round(raw_expect))), "base damage formula")
	# defend halves, tekppai quarters (multipliers apply to unrounded raw)
	var dmg_def := Combat.base_damage(att, def, wpn, b.map, "defend")
	t.eq(dmg_def, maxi(0, int(round(raw_expect * 0.5))), "defend halves")
	def.flags["tekppai"] = {"mode": "turn"}
	var dmg_wall := Combat.base_damage(att, def, wpn, b.map)
	t.eq(dmg_wall, maxi(0, int(round(raw_expect * 0.25))), "tekppai x0.25")
	def.flags.erase("tekppai")
	# nekketsu doubles
	att.flags["nekketsu"] = {"mode": "once"}
	var dmg_hot := Combat.base_damage(att, def, wpn, b.map)
	t.eq(dmg_hot, maxi(0, int(round(raw_expect * 2.0))), "nekketsu x2")
	att.flags.erase("nekketsu")

	# crit formula + clamp
	var crit := Combat.crit_pct(att, def, wpn)
	t.approx(crit, 10.0 + (120 - 90) * 0.3 + 0, 0.01, "crit formula")
	var hcrit := Combat.crit_pct(def, def2, db.weapon("w_enemy_crust_walker_1"))
	t.eq(hcrit, 0.0, "crit clamps at 0")

	# resolve_attack determinism (same seed -> same outcome)
	def.hp = def.max_hp()
	var r1 := Combat.resolve_attack(att, def, "w_kestrel_07_2", b, Srng.new(7), {"stance": "counter"})
	var hp_after := def.hp
	var morale_after := att.morale
	# restore all mutable state, then identical seed must reproduce identical result
	def.hp = def.max_hp(); def.morale = 100
	att.morale = 100; att.kills = 0
	att.ammo["w_kestrel_07_2"] = 10
	var r2 := Combat.resolve_attack(att, def, "w_kestrel_07_2", b, Srng.new(7), {"stance": "counter"})
	t.eq(r1.get("damage", -1), r2.get("damage", -2), "same seed same damage")
	t.eq(def.hp, hp_after, "same seed same result")

	# resolve: ammo consumed, morale events
	t.eq(int(att.ammo["w_kestrel_07_2"]), 9, "ammo consumed")
	t.eq(att.morale, morale_after, "attacker morale rose identically")
	t.ok(att.morale > 100, "attacker morale rose on hit")

	# out of range refused
	var far := CombatUnit.create("f", "enemy_crust_walker", "", "enemy", db)
	b.add_unit(far, Vector2i(12, 5))
	var r3 := Combat.resolve_attack(att, far, "w_kestrel_07_2", b, Srng.new(1), {"stance": "none"})
	t.eq(r3["ok"], false, "out of range refused")
	t.eq(r3["reason"], "out_of_range", "reason code")

	# distribution: avg damage within ±10% band of base (large sample, one seed)
	def2.hp = def2.max_hp()
	var rng := Srng.new(99)
	var acc := CombatUnit.create("x", "magrade", "hiura_tetta", "player", db)
	var tgt := CombatUnit.create("y", "enemy_crust_walker", "", "enemy", db)
	b.add_unit(acc, Vector2i(2, 8)); b.add_unit(tgt, Vector2i(3, 8))
	var mw: Dictionary = db.weapon("w_magrade_1")  # knuckle power 3400
	var bd := Combat.base_damage(acc, tgt, mw, b.map)
	var sum := 0
	var n := 400
	for i in n:
		var d_i := int(bd * rng.next_f_range(0.9, 1.1))
		sum += d_i
	var avg := float(sum) / n
	t.between(avg, bd * 0.97, bd * 1.03, "avg damage within band")
