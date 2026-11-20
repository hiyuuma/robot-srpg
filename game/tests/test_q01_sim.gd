## Q01: AI-vs-AI simulator over ep01-03, 5 seeds each (chained campaign).
## Prints a measurement table; asserts every run terminates with a valid
## result and that boss fights are detected where bosses exist.
extends RefCounted

const SEEDS := [11, 23, 37, 51, 97]

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	print("\n== Q01 AI-vs-AI measurement (ep x seed) ==")
	print("| ep | seed | result | turns | ally_deaths | avg_hp% | boss(unit:turns) |")
	print("|---|---|---|---|---|---|---|")
	var results := {}
	for i in range(mini(3, db.episodes.size())):
		var ep_id: String = db.episodes[i].get("id", "ep%d" % i)
		results[ep_id] = []
		for seed in SEEDS:
			var party := Party.new(db)
			var chain := Sim.run_campaign(db, party, seed, i + 1)
			var m: Dictionary = chain[i]
			results[ep_id].append(m)
			var bosses: PackedStringArray = []
			for bf in m["boss_fights"]:
				bosses.append("%s:%s" % [bf["unit_id"], str(bf["turns"])])
			print("| %s | %d | %s | %d | %d | %.1f | %s |" % [
				ep_id, seed, m["result"], m["turns"], m["ally_deaths"],
				m["avg_hp_pct"], ", ".join(bosses)])
	for ep_id in results:
		for m in results[ep_id]:
			t.ok(m["result"] in ["victory", "defeat"], "%s terminated (result=%s, turn=%d)" % [ep_id, m["result"], m["turns"]])
			t.ok(m["turns"] < Sim.TURN_CAP, "%s within turn cap" % ep_id)
			t.ok(m["ally_deaths"] >= 0, "%s ally deaths counted" % ep_id)
			t.ok(m["avg_hp_pct"] >= 0.0 and m["avg_hp_pct"] <= 100.0, "%s avg hp pct sane" % ep_id)
			t.ok(not m["boss_fights"].is_empty(), "%s boss detected" % ep_id)
