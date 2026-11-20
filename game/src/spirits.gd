## Spirit commands (MVP8): SP cost, learn table, duration management.
## durations: "instant" (resolved immediately), "once" (consumed on next use),
## "turn" (cleared at end of the casting side's phase).
class_name Spirits
extends RefCounted

var db: DataDB

func _init(_db: DataDB) -> void:
	db = _db

## spirits pilot knows at current level: {spirit_id: true}
func known(pilot: Dictionary) -> Dictionary:
	var lv: int = int(pilot.get("level", 1))
	var out := {}
	for sid in pilot.get("spirits", {}):
		if int(pilot["spirits"][sid]) <= lv:
			out[sid] = true
	return out

func sp_of(u: CombatUnit) -> int:
	return int(u.pilot().get("sp", 0))

## "" = ok, else reason
func check_cast(u: CombatUnit, sid: String, target: CombatUnit = null) -> String:
	var s: Dictionary = db.spirits.get(sid, {})
	if s.is_empty():
		return "unknown_spirit"
	if not known(u.pilot()).has(sid):
		return "not_learned"
	if sp_of(u) < int(s["cost"]):
		return "sp_short"
	if s["target"] == "ally":
		if target == null or target.side != u.side:
			return "bad_target"
	return ""

## cast; returns "" or reason. target required for ally-target spirits.
func cast(u: CombatUnit, sid: String, target: CombatUnit = null) -> String:
	var reason := check_cast(u, sid, target)
	if reason != "":
		return reason
	var s: Dictionary = db.spirits[sid]
	u.pilot()["sp"] = sp_of(u) - int(s["cost"])
	var dur: String = s["duration"]
	match dur:
		"instant":
			u.add_morale(int(s["effect"].get("morale", 0))) if s["target"] == "self" else target.add_morale(int(s["effect"].get("morale", 0)))
		"once", "turn":
			u.flags[sid] = {"mode": dur}
	return ""
