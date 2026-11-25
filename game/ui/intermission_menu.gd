## Shop / modify / save-load shell (Party + engine modify costs).
class_name IntermissionMenu
extends PanelContainer

signal closed
signal title_requested

var session: BattleSession
var info: Label
var params: ItemList
var log: Label
var _selected_unit := "magrade"

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(420, 360)
	var v := VBoxContainer.new()
	add_child(v)
	var title := Label.new()
	title.text = "基地メニュー（インターミッション）"
	v.add_child(title)
	info = Label.new()
	v.add_child(info)
	params = ItemList.new()
	params.custom_minimum_size = Vector2(380, 140)
	params.item_selected.connect(_on_param)
	v.add_child(params)
	log = Label.new()
	log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(log)
	var row := HBoxContainer.new()
	v.add_child(row)
	var save := Button.new()
	save.text = "セーブ"
	save.pressed.connect(_save)
	row.add_child(save)
	var load := Button.new()
	load.text = "ロード"
	load.pressed.connect(_load)
	row.add_child(load)
	var cont := Button.new()
	cont.text = "戻る"
	cont.pressed.connect(_close)
	row.add_child(cont)
	var title_btn := Button.new()
	title_btn.text = "タイトルに戻る"
	row.add_child(title_btn)
	var confirm := ConfirmationDialog.new()
	confirm.name = "TitleConfirm"
	confirm.title = "確認"
	confirm.dialog_text = "タイトルに戻りますか？\n（セーブしていない進行は失われます）"
	confirm.ok_button_text = "タイトルに戻る"
	confirm.cancel_button_text = "やめる"
	confirm.confirmed.connect(func():
		visible = false
		title_requested.emit())
	add_child(confirm)
	title_btn.pressed.connect(func(): confirm.popup_centered())

func open(sess: BattleSession) -> void:
	session = sess
	_selected_unit = "magrade"
	_refresh()
	visible = true

func _refresh() -> void:
	var p := session.party
	info.text = "資金 %d" % p.funds
	params.clear()
	if not p.has_feature("modify"):
		params.add_item("改造機能は未解禁です")
		return
	for param in ["hp", "en", "armor", "mobility", "aim", "weapon"]:
		var st := p.mod_stage(_selected_unit, param)
		var cost := p.mod_cost(param, st)
		params.add_item("%s 段階%d → 次 %dG" % [param, st, cost])

func _on_param(idx: int) -> void:
	var keys := ["hp", "en", "armor", "mobility", "aim", "weapon"]
	if idx >= keys.size():
		return
	var param: String = keys[idx]
	if not session.party.has_feature("modify"):
		log.text = "改造機能は未解禁です"
		return
	var reason := session.party.modify(_selected_unit, param)
	if reason == "":
		log.text = "%s を改造しました。" % param
	else:
		log.text = "改造できません: %s" % reason
	_refresh()

func _save() -> void:
	var ok: bool = session.party.save("user://robot_srpg_save.json")
	log.text = "セーブ%s" % ("成功" if ok else "失敗")

func _load() -> void:
	if not FileAccess.file_exists("user://robot_srpg_save.json"):
		log.text = "セーブデータがありません"
		_refresh()
		return
	var loaded: Party = Party.load(session.db, "user://robot_srpg_save.json")
	if loaded == null:
		log.text = "ロード失敗（データ破損）"
	else:
		session.party = loaded
		log.text = "ロード成功（次の出撃から反映）"
	_refresh()

func _close() -> void:
	visible = false
	closed.emit()