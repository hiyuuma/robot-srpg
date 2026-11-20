## AI-vs-AI battle simulator for balance measurement (TICKETS_Q Q01).
## Reuses EnemyAI for BOTH sides — player-side evaluation is therefore
## optimistic (no spirits, no defensive stance choice, no repairs).
class_name Sim
extends RefCounted

const TURN_CAP := 60  # safety bound; a run exceeding this is "timeout"

## Run one episode to completion. Returns a metrics Dictionary:
##   result        "victory" | "defeat" | "timeout"
##   turns         battle.turn at termination
##   ally_deaths   player-side units destroyed (retreated not counted)
##   avg_hp_pct    mean hp/max_hp of all player-side units (dead = 0)
##   boss_fights   [{unit_id, appear_turn, end_turn, turns}]
##   events        [event ids fired]
static func run_episode(db: DataDB, ep: Dictionary, party: Party, rng: Srng) -> Dictionary:
	var s := BattleSession.bootstrap_episode(ep, db, party, rng)
	var b := s.battle
	var ai := s.ai

	var boss_seen := {}     # instance id -> appear turn
	var boss_end := {}      # instance id -> end turn
	var event_ids: Array = []
	var player_ids := {}    # every player-side unit id ever spawned

	var record := func() -> void:
		for u in b.units:
			if u.side == Battle.SIDE_PLAYER:
				player_ids[u.id] = u
			if u.is_boss and not boss_seen.has(u.id):
				boss_seen[u.id] = b.turn
			if boss_seen.has(u.id) and not boss_end.has(u.id) and not u.alive():
				boss_end[u.id] = b.turn
	record.call()

	while b.result == "" and b.turn <= TURN_CAP:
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
				event_ids.append(ev.get("id", ""))
			b.evaluate()
			record.call()
		if b.result != "":
			break
		b.end_phase()
		for ev in b.poll_events():
			event_ids.append(ev.get("id", ""))
		record.call()

	var result := b.result if b.result != "" else "timeout"
	var deaths := 0
	var hp_sum := 0.0
	var n := 0
	var dead_pilots: Array = []
	for id in player_ids:
		var u: CombatUnit = player_ids[id]
		n += 1
		if u.hp <= 0:
			deaths += 1
			dead_pilots.append(u.pilot_id if u.pilot_id != "" else u.unit_id)
		else:
			hp_sum += float(u.hp) / float(u.max_hp())
	var enemy_alive := 0
	for u in b.units:
		if u.side == Battle.SIDE_ENEMY and u.alive():
			enemy_alive += 1
	var boss_fights: Array = []
	for bid in boss_seen:
		var u: CombatUnit = null
		for x in b.units:
			if x.id == bid:
				u = x
		boss_fights.append({
			"unit_id": u.unit_id if u else bid,
			"appear_turn": boss_seen[bid],
			"end_turn": boss_end.get(bid, -1),
			"turns": (boss_end.get(bid, b.turn) - boss_seen[bid]) if boss_end.has(bid) else -1,
		})
	return {
		"episode": ep.get("id", "?"),
		"result": result,
		"turns": b.turn,
		"ally_deaths": deaths,
		"dead_pilots": dead_pilots,
		"enemy_alive": enemy_alive,
		"avg_hp_pct": (hp_sum / n * 100.0) if n > 0 else 0.0,
		"boss_fights": boss_fights,
		"events": event_ids,
	}

## Run episodes 1..N chained through one Party (rewards applied on victory).
## Returns Array of per-episode metric dicts.
static func run_campaign(db: DataDB, party: Party, seed: int, ep_count := 3) -> Array:
	var rng := Srng.new()
	rng.seed_rng(seed)
	var out: Array = []
	for i in range(mini(ep_count, db.episodes.size())):
		var m := run_episode(db, db.episodes[i], party, rng)
		out.append(m)
		if m["result"] == "victory":
			party.apply_reward(db.episodes[i].get("reward", {}))
	return out
