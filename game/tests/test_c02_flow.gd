## C02: data-driven spawns, event triggers/actions, episode rewards, duel talks
extends RefCounted

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	var party := Party.new(db)
	var rng := Srng.new()
	rng.seed_rng(1)

	# --- ep01: initial deploy from spawns ---
	var s := BattleSession.bootstrap_episode(db.episodes[0], db, party, rng)
	var b := s.battle
	t.eq(b.alive_units("player").size(), 2, "ep1: 2 initial player units")
	t.eq(b.alive_units("enemy").size(), 6, "ep1: 6 initial enemies")
	t.eq(b.unit_at(Vector2i(1, 4)).pilot_id, "hiura_tetta", "tetta at west dock")
	t.eq(BattleSession.scenario_path("ep01_pre"), "res://data/scenarios/ep01_pre.json", "present talk resolves")
	t.eq(BattleSession.scenario_path("ep99_missing"), "", "absent talk file skipped")

	# --- turn trigger: t2 player join ---
	b.end_phase()                      # -> enemy t1
	t.eq(b.poll_events().size(), 0, "no event on enemy t1")
	b.end_phase()                      # -> player t2
	var evs := b.poll_events()
	t.eq(evs.size(), 1, "one event at player t2")
	t.eq(evs[0].get("id"), "ep01_arcline_join", "join event id")
	t.eq(evs[0].get("talk"), "ep01_event_ally2", "join talk ref")
	t.eq(b.alive_units("player").size(), 4, "sena+tsumugi joined")
	t.ok(b.unit_at(Vector2i(12, 1)).pilot_id == "sena_wataru", "sena spawned NE")

	# --- turn trigger: t3 enemy boss ---
	b.end_phase()                      # -> enemy t2
	b.poll_events()
	b.end_phase()                      # -> player t3
	b.poll_events()
	b.end_phase()                      # -> enemy t3
	evs = b.poll_events()
	t.eq(evs.size(), 1, "one event at enemy t3")
	t.eq(evs[0].get("id"), "ep01_granitos", "boss event id")
	t.ok(b.unit_at(Vector2i(12, 5)) != null and b.unit_at(Vector2i(12, 5)).unit_id == "enemy_dolomite", "dolomite spawned")
	t.eq(b.alive_units("enemy").size(), 9, "6 initial + boss + 2 walkers")

	# --- defeat_unit not winnable before boss spawns ---
	var s2 := BattleSession.bootstrap_episode(db.episodes[0], db, party, rng)
	var b2 := s2.battle
	for u in b2.alive_units("enemy"):
		u.hp = 0
	b2.poll_events()
	t.eq(b2.evaluate(), "", "map_01: wiping pre-boss enemies is not victory yet")

	# --- ep02: hp_below trigger -> scouts + eldmir weapon unlock ---
	var s3 := BattleSession.bootstrap_episode(db.episodes[1], db, party, rng)
	var b3 := s3.battle
	var eld: CombatUnit = null
	var shrike: CombatUnit = null
	for u in b3.units:
		if u.unit_id == "eldmir": eld = u
		if u.unit_id == "enemy_shrike_00": shrike = u
	t.ok(eld != null and shrike != null, "ep2: eldmir and shrike present")
	t.ok(not eld.weapon_ids().has("w_eldmir_4"), "ep2: finisher locked before awaken")
	shrike.hp = int(shrike.max_hp() * 0.4)
	evs = b3.poll_events()
	t.eq(evs.size(), 1, "hp_below fires once")
	t.eq(evs[0].get("id"), "ep02_kaishoku_ambush", "ep2 ambush event")
	t.eq(b3.alive_units("enemy").size(), 7 + 4, "ep2: +4 scouts")
	t.ok(eld.weapon_ids().has("w_eldmir_4"), "ep2: finisher unlocked")
	evs = b3.poll_events()
	t.eq(evs.size(), 0, "event does not refire")

	# --- ep02 duel talk id ---
	var kestrel: CombatUnit = null
	for u in b3.units:
		if u.unit_id == "kestrel_07": kestrel = u
	t.eq(b3.events.duel_for(kestrel, shrike), "ep02_event_duel", "duel talk id")
	t.eq(b3.events.duel_for(kestrel, shrike), "", "duel fires once")

	# --- ep03: unit_dead trigger -> phase2 switch ---
	var s4 := BattleSession.bootstrap_episode(db.episodes[2], db, party, rng)
	var b4 := s4.battle
	var marcus: CombatUnit = null
	for u in b4.units:
		if u.unit_id == "enemy_carnelian": marcus = u
	var before_morale: int = b4.alive_units("player")[0].morale
	marcus.hp = 0
	evs = b4.poll_events()
	t.eq(evs.size(), 1, "marcus death fires phase2")
	t.eq(evs[0].get("id"), "ep03_lexis_descent", "ep3 phase2 event")
	t.ok(b4.unit_at(Vector2i(15, 1)).unit_id == "enemy_tessera", "tessera descended")
	t.eq(b4.alive_units("enemy").size(), 4, "empire retreated, kaishoku remains")
	t.eq(b4.map.meta["win"].get("unit"), "enemy_tessera", "win switched to tessera")
	t.eq(b4.alive_units("player")[0].morale, before_morale + 5, "all allies morale +5")
	t.eq(b4.evaluate(), "", "no instant win after phase2")

	# --- ep03: party unlock persists into next episode deploy ---
	party.apply_reward(db.episodes[1].get("reward", {}))
	var s5 := BattleSession.bootstrap_episode(db.episodes[2], db, party, rng)
	var eld3: CombatUnit = null
	for u in s5.battle.units:
		if u.unit_id == "eldmir": eld3 = u
	t.ok(eld3.weapon_ids().has("w_eldmir_4"), "ep3: finisher carried over via party unlocks")

	# --- rewards: funds / roster / features ---
	var p2 := Party.new(db)
	p2.apply_reward(db.episodes[0].get("reward", {}))
	t.eq(p2.funds, 18000, "ep1 funds reward")
	t.eq(p2.deployable().size(), 4, "ep1 roster joins 4")
	t.ok(p2.has_feature("modify"), "ep1 unlocks modify feature")
	p2.apply_reward(db.episodes[1].get("reward", {}))
	t.eq(p2.deployable().size(), 8, "ep2 roster -> 8")
	t.ok(p2.has_feature("swap"), "ep2 unlocks swap feature")

	# --- roster/unlocks survive save/load roundtrip ---
	p2.learn_unlock("eldmir", "w_eldmir_4")
	var back := Party.deserialize(db, p2.serialize())
	t.ok(back.joined("hiura_tetta"), "roster serialized")
	t.ok(back.unlocks.get("eldmir", {}).get("w_eldmir_4", false), "unlocks serialized")
