## Unit markers on the map (icons / placeholders).
class_name UnitLayer
extends Node2D

const TILE_PX := MapColors.TILE_PX
const ICON_DIR := "res://assets/gate1/icons/"

var battle: Battle
var _tex_cache: Dictionary = {}

func _tex_for(unit_id: String) -> Texture2D:
	if _tex_cache.has(unit_id):
		return _tex_cache[unit_id]
	var t: Texture2D = _load_tex(ICON_DIR + unit_id + ".png")
	_tex_cache[unit_id] = t
	return t

static func _load_tex(path: String) -> Texture2D:
	var t: Variant = load(path)
	if t is Texture2D:
		return t as Texture2D
	return null

func bind(b: Battle) -> void:
	battle = b
	queue_redraw()

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	if battle == null:
		return
	for u in battle.units:
		if not u.alive():
			continue
		var cx: float = u.pos.x * TILE_PX + TILE_PX * 0.5
		var cy: float = u.pos.y * TILE_PX + TILE_PX * 0.5
		var ally: bool = u.side == "player"
		var ring_col := Color(0.15, 0.35, 0.9, 0.9) if ally else Color(0.9, 0.2, 0.15, 0.9)
		if u.acted:
			ring_col = ring_col.darkened(0.45)
		draw_circle(Vector2(cx, cy), 18.0, ring_col)
		var tex: Texture2D = _tex_for(u.unit_id)
		if tex:
			draw_texture_rect(tex, Rect2(cx - 16, cy - 16, 32, 32), false)
		else:
			var name: String = u.data().get("name", "?")
			var initial := name.substr(0, mini(2, name.length()))
			draw_string(ThemeDB.fallback_font, Vector2(cx - 10, cy + 5), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		var ratio := float(u.hp) / maxf(1.0, float(u.max_hp()))
		var bar_x: float = cx - 18
		var bar_y: float = cy + 20
		draw_rect(Rect2(bar_x, bar_y, 36, 5), Color(0.1, 0.1, 0.1, 0.85))
		var hp_col := Color(0.2, 0.85, 0.3) if ally else Color(0.95, 0.35, 0.2)
		draw_rect(Rect2(bar_x, bar_y, 36 * ratio, 5), hp_col)