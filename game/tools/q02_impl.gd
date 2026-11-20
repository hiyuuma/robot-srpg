## Q02 measurement harness: compare pilot offense_coef A=0.0 / B=0.5 / C=1.0
## Usage: godot --headless --path . --script tools/q02_measure.gd
extends RefCounted

const SEEDS := [11, 23, 37, 51, 97]

func run(t: SceneTree) -> void:
	var db := DataDB.load_all()
	for coef in [0.0, 0.5, 1.0]:
		Combat.offense_coef = coef
		print("\n==== offense_coef = %.1f ====" % coef)
		print("| ep | W-L | mean turns | mean ally deaths | mean avg_hp% | boss turns (mean) |")
		print("|---|---|---|---|---|---|")
		for i in range(mini(3, db.episodes.size())):
			var ep_id: String = db.episodes[i]["id"]
			var wins := 0
			var turns := 0.0
			var deaths := 0.0
			var hp := 0.0
			var boss_t := {}
			for seed in SEEDS:
				var party := Party.new(db)
				var chain := Sim.run_campaign(db, party, seed, i + 1)
				var m: Dictionary = chain[i]
				if m["result"] == "victory":
					wins += 1
				turns += m["turns"]
				deaths += m["ally_deaths"]
				hp += m["avg_hp_pct"]
				for bf in m["boss_fights"]:
					if not boss_t.has(bf["unit_id"]):
						boss_t[bf["unit_id"]] = []
					boss_t[bf["unit_id"]].append(bf["turns"])
			var n := float(SEEDS.size())
			var bt: PackedStringArray = []
			for uid in boss_t:
				var v := 0.0
				for x in boss_t[uid]:
					v += maxf(0.0, float(x))
				bt.append("%s=%.1f" % [uid, v / n])
			print("| %s | %d-%d | %.1f | %.1f | %.1f | %s |" % [
				ep_id, wins, SEEDS.size() - wins, turns / n, deaths / n, hp / n, ", ".join(bt)])
		# pilot individuality: same unit/weapon/target, only pilot differs
		var s := BattleSession.bootstrap_episode(db.episodes[0], db, Party.new(db), Srng.new())
		var att: CombatUnit = null
		var def: CombatUnit = null
		for u in s.battle.units:
			if u.unit_id == "magrade":
				att = u
			if u.side == "enemy":
				def = u
		var wpn: Dictionary = db.weapon("w_magrade_1")
		var row := "pilot melee/ranged -> dmg:"
		for pid in db.pilots:
			att._p = db.pilots[pid]
			row += " %s(%d/%d)=%d" % [pid, int(db.pilots[pid].get("melee", 100)),
				int(db.pilots[pid].get("ranged", 100)),
				Combat.base_damage(att, def, wpn, s.battle.map)]
		print(row)
	Combat.offense_coef = 0.5
	
