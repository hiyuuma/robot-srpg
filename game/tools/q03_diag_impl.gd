extends RefCounted

const SEEDS := [11, 23, 37, 51, 97]

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	for i in range(mini(3, db.episodes.size())):
		var ep: Dictionary = db.episodes[i]
		print("=== %s ===" % ep["id"])
		for seed in SEEDS:
			var party := Party.new(db)
			var chain := Sim.run_campaign(db, party, seed, i + 1)
			var m: Dictionary = chain[i]
			# rerun last episode to inspect end state? Sim doesn't expose it;
			# instead report metrics + boss survival
			var boss := []
			for bf in m["boss_fights"]:
				boss.append("%s(end=%s)" % [bf["unit_id"], str(bf["end_turn"])])
			print(" seed %d: %s t%d deaths=%d hp%%=%.0f enemies_left=%d dead=%s boss=[%s]" % [
				seed, m["result"], m["turns"], m["ally_deaths"], m["avg_hp_pct"],
				m["enemy_alive"], str(m["dead_pilots"]), ", ".join(boss)])
