## Terrain readout, tooltips, phase info.
class_name HudPanels
extends Control

var terrain_label: Label
var effect_label: Label
var phase_label: Label
var tooltip: PanelContainer
var unit_tooltip_label: Label

func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var top := HBoxContainer.new()
	margin.add_child(top)
	phase_label = Label.new()
	phase_label.text = "T1 / 味方"
	top.add_child(phase_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var terrain_box := VBoxContainer.new()
	terrain_box.custom_minimum_size = Vector2(220, 0)
	top.add_child(terrain_box)
	terrain_label = Label.new()
	terrain_label.text = "地形: —"
	terrain_box.add_child(terrain_label)
	effect_label = Label.new()
	effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect_label.custom_minimum_size = Vector2(220, 0)
	effect_label.text = ""
	terrain_box.add_child(effect_label)
	tooltip = PanelContainer.new()
	tooltip.visible = false
	tooltip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tooltip.position = Vector2(12, -120)
	tooltip.custom_minimum_size = Vector2(240, 80)
	margin.add_child(tooltip)
	var tip_v := VBoxContainer.new()
	tooltip.add_child(tip_v)
	unit_tooltip_label = Label.new()
	unit_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_v.add_child(unit_tooltip_label)

func show_terrain(db: DataDB, gmap: GameMap, cell: Vector2i) -> void:
	if not gmap.in_bounds(cell):
		terrain_label.text = "地形: —"
		effect_label.text = ""
		return
	var tid := gmap.terrain_id_at(cell)
	var t: Dictionary = db.terrain.get(tid, {})
	var name: String = t.get("name", tid)
	terrain_label.text = "地形: %s (%d,%d)" % [name, cell.x, cell.y]
	var parts: PackedStringArray = []
	if int(t.get("evade", 0)) > 0:
		parts.append("回避+%d" % int(t["evade"]))
	if int(t.get("def", 0)) > 0:
		parts.append("防御+%d" % int(t["def"]))
	parts.append("地形域:%s" % t.get("domain", "land"))
	if t.get("block", false):
		parts.append("進入不可")
	effect_label.text = " / ".join(parts)

func show_unit_tooltip(u: CombatUnit) -> void:
	if u == null:
		tooltip.visible = false
		return
	var pname: String = u.pilot().get("name", "")
	unit_tooltip_label.text = "%s\nHP %d/%d  気力 %d" % [pname if pname != "" else u.data().get("name", ""), u.hp, u.max_hp(), u.morale]
	tooltip.visible = true

func hide_unit_tooltip() -> void:
	tooltip.visible = false

func set_phase(b: Battle) -> void:
	var side := "味方" if b.phase == Battle.SIDE_PLAYER else "敵"
	phase_label.text = "T%d / %s" % [b.turn, side]
	if b.result == "victory":
		phase_label.text += " — 勝利"
	elif b.result == "defeat":
		phase_label.text += " — 敗北"