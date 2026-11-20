## Data validation: cross-references and numeric ranges. Returns error strings.
class_name Validate
extends RefCounted

static func all(db: DataDB) -> Array:
	var errs: Array = []
	# units
	for uid in db.units:
		var u: Dictionary = db.units[uid]
		for k in ["hp", "en", "armor", "mobility", "aim", "move"]:
			if int(u.get(k, 0)) <= 0:
				errs.append("unit %s: %s <= 0" % [uid, k])
		if not CombatUnit.SIZE_RANK.has(u.get("size", "")):
			errs.append("unit %s: bad size %s" % [uid, u.get("size")])
		for w in u.get("weapons", []):
			if not db.weapons.has(w):
				errs.append("unit %s: missing weapon %s" % [uid, w])
		if u.weapons.is_empty():
			errs.append("unit %s: no weapons" % uid)
	# weapons
	for wid in db.weapons:
		var w: Dictionary = db.weapons[wid]
		var r: Array = w.get("range", [])
		if r.size() != 2 or int(r[0]) < 1 or int(r[0]) > int(r[1]):
			errs.append("weapon %s: bad range %s" % [wid, r])
		if int(w.get("power", 0)) <= 0:
			errs.append("weapon %s: power <= 0" % wid)
		var mr: int = int(w.get("morale", 0))
		if mr != 0 and (mr < 50 or mr > 150):
			errs.append("weapon %s: morale req %d out of 50..150" % [wid, mr])
		if int(w.get("en", 0)) < 0:
			errs.append("weapon %s: negative en cost" % wid)
		if int(w.get("ammo", -1)) < -1:
			errs.append("weapon %s: bad ammo" % wid)
	# pilots
	for pid in db.pilots:
		var p: Dictionary = db.pilots[pid]
		for sid in p.get("spirits", {}):
			if not db.spirits.has(sid):
				errs.append("pilot %s: unknown spirit %s" % [pid, sid])
			elif int(p["spirits"][sid]) < 1:
				errs.append("pilot %s: spirit %s learn lv < 1" % [pid, sid])
		for k in ["melee", "ranged", "skill", "defense", "evade", "hit"]:
			if int(p.get(k, 0)) <= 0:
				errs.append("pilot %s: %s <= 0" % [pid, k])
	# spirits
	for sid in db.spirits:
		var s: Dictionary = db.spirits[sid]
		if int(s.get("cost", 0)) <= 0:
			errs.append("spirit %s: cost <= 0" % sid)
		if not ["self", "ally"].has(s.get("target", "")):
			errs.append("spirit %s: bad target" % sid)
		if not ["instant", "once", "turn"].has(s.get("duration", "")):
			errs.append("spirit %s: bad duration" % sid)
	# maps: legend covers used cells, terrain exists
	for mid in db.maps:
		var md: Dictionary = db.maps[mid]
		var legend: Dictionary = md.get("legend", {})
		for row in md.get("rows", []):
			for ch in row:
				var tid: String = legend.get(ch, ch)
				if not db.terrain.has(tid):
					errs.append("map %s: unknown terrain '%s'" % [mid, tid])
	return errs
