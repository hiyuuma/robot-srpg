## R08: exp/level/funds/modify/save-load round-trip, broken-data detection
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var party := Party.new(db)

	# exp & level-up
	t.eq(int(party.pilot("hiura_tetta")["level"]), 1, "tetta lv1")
	var ml0 := int(party.pilot("hiura_tetta")["melee"])
	var ups := party.give_exp("hiura_tetta", 120)
	t.eq(ups, 1, "120 exp -> 1 level up")
	t.eq(int(party.pilot("hiura_tetta")["level"]), 2, "now lv2")
	t.eq(int(party.pilot("hiura_tetta")["melee"]), ml0 + 3, "growth table applied (+3 melee)")
	t.eq(int(party.pilot("hiura_tetta")["exp"]), 20, "leftover exp")
	t.eq(Party.exp_for_kill(1, 10), 130, "kill exp formula")
	t.eq(Party.exp_for_kill(10, 1), maxi(10, 40 - 90), "kill exp floor 10")

	# funds from kill
	var b := Battle.create(db.maps["map_01"], db)
	var e := CombatUnit.create("e", "enemy_crust_walker", "", "enemy", db)
	b.add_unit(e, Vector2i(1, 1))
	var got := party.reward_kill(e)
	t.eq(got, 600, "kill reward = unit fund")
	t.eq(party.funds, 600, "funds accumulated")

	# modify: cost base*(stage+1); stage cap; funds check
	party.funds = 200000
	t.eq(party.mod_cost("hp", 0), 2000, "stage0->1 cost")
	t.eq(party.modify("magrade", "hp"), "", "mod hp to 1")
	t.eq(party.mod_stage("magrade", "hp"), 1, "stage recorded")
	t.eq(party.funds, 198000, "funds deducted")
	for i in 9:
		t.eq(party.modify("magrade", "hp"), "", "keep modding")
	t.eq(party.modify("magrade", "hp"), "max_stage", "10 stages max")
	t.eq(party.modify("magrade", "nope"), "unknown_param", "bad param refused")
	party.funds = 0
	t.eq(party.modify("kagaribi", "armor"), "funds_short", "funds shortage refused")

	# mod effect on unit instance
	var um := CombatUnit.create("um", "magrade", "hiura_tetta", "player", db, party.mods["magrade"])
	var base_hp := int(db.unit("magrade")["hp"])
	t.eq(um.max_hp(), base_hp * 150 / 100, "10 stages -> +50% HP")

	# save / load round-trip
	party.funds = 12345
	var path := "user://test_save.json"
	t.ok(party.save(path), "save written")
	var db2 := DataDB.load_all()
	var party2 := Party.load(db2, path)
	t.ok(party2 != null, "load succeeded")
	t.eq(party2.funds, 12345, "funds round-trip")
	t.eq(party2.mod_stage("magrade", "hp"), 10, "mods round-trip")
	t.eq(int(party2.pilot("hiura_tetta")["level"]), 2, "pilot level round-trip")
	# version mismatch rejected
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 999}))
	f.close()
	t.eq(Party.load(db2, path), null, "bad version rejected")

	# broken data detection
	var db3 := DataDB.load_all()
	db3.units["magrade"]["weapons"].append("w_nonexistent")
	db3.weapons["w_magrade_1"]["range"] = [5, 2]
	db3.pilots["hiura_tetta"]["spirits"]["bogus_spirit"] = 1
	var errs := Validate.all(db3)
	t.ok(errs.size() >= 3, "broken refs detected (%d errs)" % errs.size())
	t.ok(str(errs).contains("w_nonexistent"), "missing weapon reported")
	t.ok(str(errs).contains("bad range"), "bad range reported")
	t.ok(str(errs).contains("bogus_spirit"), "unknown spirit reported")
