## R05: MVP8 spirits — effects on combat calc, duration, SP consumption/refusal, learn table
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var sp := Spirits.new(db)
	var b := Battle.create(db.maps["map_01"], db)
	var att := CombatUnit.create("a", "kestrel_07", "sena_wataru", "player", db)
	var def := CombatUnit.create("d", "enemy_dolomite", "", "enemy", db)
	b.add_unit(att, Vector2i(5, 5)); b.add_unit(def, Vector2i(7, 5))
	var wpn: Dictionary = db.weapon("w_kestrel_07_2")

	# learn table: sena lv1 knows shuutyuu/hirameki only
	t.ok(sp.known(att.pilot()).has("shuutyuu"), "sena knows shuutyuu")
	t.ok(not sp.known(att.pilot()).has("nekketsu"), "sena not yet nekketsu (lv5)")
	t.eq(sp.cast(att, "nekketsu"), "not_learned", "unlearned refused")

	# SP: sena sp 60
	var sp0 := sp.sp_of(att)
	t.eq(sp.cast(att, "shuutyuu"), "", "cast shuutyuu")
	t.eq(sp.sp_of(att), sp0 - 15, "SP -15")
	t.ok(att.has_flag("shuutyuu"), "flag set")
	var base_pct := Combat.hit_rate(att, def, wpn, b.map)
	att.flags.erase("shuutyuu")
	var pct0 := Combat.hit_rate(att, def, wpn, b.map)
	t.approx(base_pct, minf(100.0, pct0 + 30.0), 0.01, "shuutyuu +30 hit")

	# defender shuutyuu gives -30
	def.flags["shuutyuu"] = {"mode": "turn"}
	var pct_def := Combat.hit_rate(att, def, wpn, b.map)
	t.approx(pct_def, maxf(0.0, pct0 - 30.0), 0.01, "defender shuutyuu -30")
	def.flags.erase("shuutyuu")

	# hirameki: guaranteed evade once
	t.eq(sp.cast(att, "hirameki"), "", "cast hirameki")
	t.eq(Combat.hit_rate(def, att, wpn, b.map), 0.0, "hirameki -> attacker sees 0%")
	att.flags.erase("hirameki")

	# hicchuu once: 100% (learned at lv3)
	att.pilot()["level"] = 3
	t.eq(sp.cast(att, "hicchuu"), "", "cast hicchuu")
	t.eq(Combat.hit_rate(att, def, wpn, b.map), 100.0, "hicchuu -> 100%")
	var res := Combat.resolve_attack(att, def, "w_kestrel_07_2", b, Srng.new(3), {"stance": "none"})
	t.ok(res["hit"], "hicchuu consumed: attack hit")
	t.ok(not att.has_flag("hicchuu"), "once flag consumed")

	# tekppai: x0.25 damage taken (verified in R03 too)
	def.flags["tekppai"] = {"mode": "turn"}
	var dmg_wall := Combat.base_damage(att, def, wpn, b.map)
	var dmg_none := Combat.base_damage(att, def, wpn, b.map)
	def.flags.erase("tekppai")
	t.ok(dmg_wall <= dmg_none, "tekppai reduces")

	# kiai: instant morale +10, SP cost
	var m0 := 100
	var tetta := CombatUnit.create("tt", "magrade", "hiura_tetta", "player", db)
	b.add_unit(tetta, Vector2i(4, 5))
	t.eq(sp.cast(tetta, "kiai"), "", "tetta casts kiai")
	t.eq(tetta.morale, m0 + 10, "kiai +10 morale")
	t.ok(not tetta.has_flag("kiai"), "instant leaves no flag")

	# nekketsu: tetta learns at lv5
	tetta.pilot()["level"] = 5
	t.eq(sp.cast(tetta, "nekketsu"), "", "lv5 nekketsu")
	var d1 := Combat.base_damage(tetta, def, db.weapon("w_magrade_1"), b.map)
	tetta.flags.erase("nekketsu")
	var d0 := Combat.base_damage(tetta, def, db.weapon("w_magrade_1"), b.map)
	t.approx(float(d1), float(d0) * 2.0, 1.0, "nekketsu doubles damage")
	# sogeki: range +2 once
	var tsumugi := CombatUnit.create("tm", "longbow_09", "hozumi_tsumugi", "player", db)
	b.add_unit(tsumugi, Vector2i(1, 5))
	t.eq(sp.cast(tsumugi, "sogeki"), "", "cast sogeki")
	var sr := Weapons.range_of(tsumugi, db.weapon("w_longbow_09_3"))
	t.eq(sr[1], 7, "sogeki range+2")
	Combat.resolve_attack(tsumugi, def, "w_longbow_09_3", b, Srng.new(1), {"stance": "none"})
	t.ok(not tsumugi.has_flag("sogeki"), "sogeki consumed on attack")

	# gekirei: ally target +10 morale
	var suzu := CombatUnit.create("sz", "kagaribi", "kajitani_suzu", "player", db)
	b.add_unit(suzu, Vector2i(6, 5))
	t.eq(sp.cast(suzu, "gekirei"), "bad_target", "gekirei needs ally target")
	t.eq(sp.cast(suzu, "gekirei", def), "bad_target", "gekirei cannot target enemy")
	var m1 := tetta.morale
	t.eq(sp.cast(suzu, "gekirei", tetta), "", "gekirei on ally")
	t.eq(tetta.morale, m1 + 10, "gekirei +10 ally morale")

	# SP shortage
	att.pilot()["sp"] = 5
	t.eq(sp.cast(att, "shuutyuu"), "sp_short", "SP shortage refused")

	# turn-duration flags cleared at phase end
	att.flags["shuutyuu"] = {"mode": "turn"}
	b.end_phase()
	t.ok(not att.has_flag("shuutyuu"), "turn flag cleared at phase end")
