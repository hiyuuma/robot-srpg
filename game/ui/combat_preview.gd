## Battle forecast panel (values from Combat.* via BattleSession).
class_name CombatPreview
extends PanelContainer

signal confirmed
signal cancelled

var body: Label
var att_stance := "counter"

func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(320, 220)
	var v := VBoxContainer.new()
	add_child(v)
	var h := Label.new()
	h.text = "戦闘予測"
	v.add_child(h)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var row := HBoxContainer.new()
	v.add_child(row)
	var ok := Button.new()
	ok.text = "実行"
	ok.pressed.connect(func():
		GameAudio.play_se("confirm")
		confirmed.emit())
	row.add_child(ok)
	var no := Button.new()
	no.text = "戻る"
	no.pressed.connect(func():
		GameAudio.play_se("cancel")
		cancelled.emit())
	row.add_child(no)

func show_preview(att: CombatUnit, def: CombatUnit, prev: Dictionary, stance: String) -> void:
	att_stance = stance
	body.text = (
		"%s → %s\n武装: %s\n"
		+ "自機 HP %d/%d  敵 HP %d/%d\n"
		+ "命中率 %.0f%%  CT %.0f%%  予想ダメージ %d\n"
		+ "防御スタンス: %s"
	) % [
		att.data().get("name", ""),
		def.data().get("name", ""),
		prev.get("weapon_name", ""),
		prev.get("att_hp", 0), prev.get("att_hp_max", 0),
		prev.get("def_hp", 0), prev.get("def_hp_max", 0),
		prev.get("hit_pct", 0.0), prev.get("crit_pct", 0.0), prev.get("damage_est", 0),
		_stance_label(stance),
	]
	visible = true

func hide_preview() -> void:
	visible = false

static func _stance_label(s: String) -> String:
	match s:
		"counter": return "反撃"
		"defend": return "防御"
		"evade": return "回避"
		_: return "無抵抗"