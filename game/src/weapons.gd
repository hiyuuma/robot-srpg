## Weapon data helpers + usability judgement (range / ammo / EN / morale / P-attr).
class_name Weapons
extends RefCounted

## effective range max including spirit 狙撃 (+2)
static func range_of(u: CombatUnit, w: Dictionary) -> Array:
	var r: Array = w["range"]
	var bonus := 2 if u.has_flag("sogeki") else 0
	return [r[0], r[1] + bonus]

static func in_range(u: CombatUnit, w: Dictionary, target_pos: Vector2i) -> bool:
	var r := range_of(u, w)
	var d: int = absi(target_pos.x - u.pos.x) + absi(target_pos.y - u.pos.y)
	return d >= r[0] and d <= r[1]

## Returns "" if usable, else reason string.
static func check_use(u: CombatUnit, w: Dictionary, target_pos: Vector2i) -> String:
	if u.moved and not w.get("p", false):
		return "not_p_after_move"
	if not in_range(u, w, target_pos):
		return "out_of_range"
	if int(w.get("ammo", -1)) > 0 and int(u.ammo.get(w["id"], 0)) <= 0:
		return "no_ammo"
	if int(w.get("en", 0)) > u.en:
		return "no_en"
	if int(w.get("morale", 0)) > u.morale:
		return "morale_low"
	return ""

static func can_use(u: CombatUnit, w: Dictionary, target_pos: Vector2i) -> bool:
	return check_use(u, w, target_pos) == ""

## same as check_use plus terrain-domain check (weapon cannot fire into forbidden domains)
static func check_use_on(u: CombatUnit, w: Dictionary, target_pos: Vector2i, map: GameMap) -> String:
	var r := check_use(u, w, target_pos)
	if r != "":
		return r
	var domain: String = map.terrain_at(target_pos).get("domain", "land")
	if not w.get("domains", ["land", "sea", "air", "space"]).has(domain):
		return "bad_domain"
	return ""

static func consume(u: CombatUnit, w: Dictionary) -> void:
	if int(w.get("ammo", -1)) > 0:
		u.ammo[w["id"]] = int(u.ammo.get(w["id"], 0)) - 1
	u.en = maxi(0, u.en - int(w.get("en", 0)))
	# 狙撃 is consumed on attack
	u.consume_flag("sogeki")

## usability when unit would stand at `from` (for AI evaluation): ignores moved/acted
static func check_use_on_at(u: CombatUnit, w: Dictionary, from: Vector2i, target_pos: Vector2i, map: GameMap) -> String:
	var r: Array = range_of(u, w)
	var d: int = absi(target_pos.x - from.x) + absi(target_pos.y - from.y)
	if d < r[0] or d > r[1]:
		return "out_of_range"
	if int(w.get("ammo", -1)) > 0 and int(u.ammo.get(w["id"], 0)) <= 0:
		return "no_ammo"
	if int(w.get("en", 0)) > u.en:
		return "no_en"
	if int(w.get("morale", 0)) > u.morale:
		return "morale_low"
	var domain: String = map.terrain_at(target_pos).get("domain", "land")
	if not w.get("domains", ["land", "sea", "air", "space"]).has(domain):
		return "bad_domain"
	return ""
