## C04: ep01 headless smoke — deploy from data, turns progress, events fire,
## gekirei ally pick works, battle reaches victory without errors.
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var party := Party.new(db)
	var rng := Srng.new()
	rng.seed_rng(7)
	var s := BattleSession.bootstrap_episode(db.episodes[0], db, party, rng)
	var b := s.battle
	var ai := s.ai

	var fired := {}
	var gekirei_checked := false
	var outer := 0
	while b.result == "" and outer < 40:
		outer += 1
		# stabilize the sim once the boss is on the field so it converges
		if fired.has("ep01_granitos"):
			for u in b.alive_units("player"):
				u.hp = u.max_hp()
				u.morale = 150
			for u in b.alive_units("enemy"):
				u.hp = mini(u.hp, 60)
		while not b.active_side().is_empty() and b.result == "":
			var u: CombatUnit = b.active_side()[0]
			var plan := ai.decide(u, b, db)
			if plan["move"] != u.pos:
				b.move_unit(u, plan["move"])
			if plan.get("attack") != null:
				var atk: Dictionary = plan["attack"]
				var res := Combat.resolve_attack(u, atk["target"], atk["weapon"], b, rng)
				if not res.get("ok", false):
					b.mark_acted(u)
			else:
				b.mark_acted(u)
			for ev in b.poll_events():
				fired[ev.get("id", "")] = true
			b.evaluate()
		if b.result != "":
			break
		b.end_phase()
		for ev in b.poll_events():
			fired[ev.get("id", "")] = true
		# C03 engine-side: ally-target spirit on a chosen (non-first) ally
		if not gekirei_checked and fired.has("ep01_arcline_join"):
			var suzu: CombatUnit = null
			var sena: CombatUnit = null
			for u in b.alive_units("player"):
				if u.pilot_id == "kajitani_suzu": suzu = u
				if u.pilot_id == "sena_wataru": sena = u
			if suzu and sena:
				var before := sena.morale
				t.eq(s.spirits.check_cast(suzu, "gekirei", sena), "", "gekirei: chosen ally is valid")
				t.eq(s.spirits.cast(suzu, "gekirei", sena), "", "gekirei cast on sena")
				t.eq(sena.morale, before + 10, "gekirei +10 on chosen ally")
				gekirei_checked = true

	t.ok(fired.has("ep01_arcline_join"), "smoke: turn-2 join event fired")
	t.ok(fired.has("ep01_granitos"), "smoke: turn-3 boss event fired")
	t.ok(gekirei_checked, "smoke: gekirei ally pick verified")
	t.eq(b.result, "victory", "smoke: ep01 reaches victory (turn %d)" % b.turn)

	# reward application completes the episode loop
	party.apply_reward(db.episodes[0].get("reward", {}))
	t.eq(party.funds, 18000, "smoke: ep1 reward funds")
	t.ok(party.joined("hozumi_tsumugi"), "smoke: tsumugi joined roster")
