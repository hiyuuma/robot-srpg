## Full unit status overlay (data from DataDB + CombatUnit).
class_name StatusScreen
extends PanelContainer

signal closed

var body: RichTextLabel
var unit_ids: Array = []
var index := 0
var db: DataDB
var session: BattleSession

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(560, 420)
	var v := VBoxContainer.new()
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var prev := Button.new()
	prev.text = "◀"
	prev.pressed.connect(func(): _step(-1))
	top.add_child(prev)
	var title := Label.new()
	title.text = "ユニット詳細"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	var next := Button.new()
	next.text = "▶"
	next.pressed.connect(func(): _step(1))
	top.add_child(next)
	body = RichTextLabel.new()
	body.custom_minimum_size = Vector2(520, 320)
	body.fit_content = true
	body.scroll_active = true
	v.add_child(body)
	var close := Button.new()
	close.text = "閉じる (S)"
	close.pressed.connect(func(): _close())
	v.add_child(close)

func open(sess: BattleSession, start_unit: CombatUnit = null) -> void:
	session = sess
	db = sess.db
	unit_ids.clear()
	for u in sess.battle.units:
		if u.alive() and u.side == "player":
			unit_ids.append(u)
	index = 0
	if start_unit:
		var i := unit_ids.find(start_unit)
		if i >= 0:
			index = i
	_refresh()
	visible = true

func _step(delta: int) -> void:
	if unit_ids.is_empty():
		return
	index = posmod(index + delta, unit_ids.size())
	_refresh()

func _refresh() -> void:
	if unit_ids.is_empty():
		body.text = "表示できるユニットがありません。"
		return
	var u: CombatUnit = unit_ids[index]
	var ud: Dictionary = u.data()
	var p: Dictionary = u.pilot()
	var lines: PackedStringArray = []
	lines.append("[b]%s[/b]（%s）" % [ud.get("name", ""), p.get("name", "")])
	lines.append("HP %d/%d  EN %d/%d  気力 %d" % [u.hp, u.max_hp(), u.en, u.max_en(), u.morale])
	lines.append("装甲 %d  運動 %d  照準 %d  移動 %d  サイズ %s" % [
		u.armor(), u.mobility(), u.aim(), u.move_range(), u.size()])
	lines.append("改造: hp=%d en=%d armor=%d mobility=%d aim=%d weapon=%d" % [
		u.mods.get("hp", 0), u.mods.get("en", 0), u.mods.get("armor", 0),
		u.mods.get("mobility", 0), u.mods.get("aim", 0), u.mods.get("weapon", 0)])
	lines.append("パイロット Lv%d  格%d 射%d 技%d 防%d 回避%d 命中%d" % [
		p.get("level", 1), p.get("melee", 0), p.get("shoot", 0), p.get("skill", 0),
		p.get("defense", 0), p.get("evade", 0), p.get("hit", 0)])
	lines.append("SP %d/%d  撃墜数 %d" % [p.get("sp", 0), p.get("sp_max", p.get("sp", 0)), u.kills])
	lines.append("")
	lines.append("武装:")
	for wid in u.weapon_ids():
		var w: Dictionary = db.weapon(wid)
		lines.append(" - %s 威力%d 射程%d-%d" % [w.get("name", wid), w["power"], w["range"][0], w["range"][1]])
	lines.append("")
	lines.append("精神:")
	var known := session.spirits.known(p)
	for sid in known:
		var s: Dictionary = db.spirit(sid)
		lines.append(" - %s (SP%d)" % [s.get("name", sid), s.get("cost", 0)])
	body.text = "\n".join(lines)

func _close() -> void:
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_S):
		_close()
		get_viewport().set_input_as_handled()