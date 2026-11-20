## Post-move command menu (attack / spirit / wait / cancel move).
class_name CommandMenu
extends PanelContainer

signal command_selected(cmd: String)
signal weapon_selected(wid: String)
signal spirit_selected(sid: String)
signal stance_selected(stance: String)
signal cancelled

var list: ItemList
var title: Label
var _mode := "root"

func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(200, 180)
	var v := VBoxContainer.new()
	add_child(v)
	title = Label.new()
	title.text = "コマンド"
	v.add_child(title)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(_on_pick)
	v.add_child(list)

func show_root() -> void:
	_mode = "root"
	title.text = "コマンド"
	list.clear()
	list.add_item("攻撃")
	list.add_item("精神")
	list.add_item("待機")
	list.add_item("移動キャンセル")
	visible = true

func show_weapons(names: PackedStringArray, ids: PackedStringArray) -> void:
	_mode = "weapon"
	title.text = "武装"
	list.clear()
	for i in names.size():
		list.add_item("%s" % names[i])
	list.set_meta("ids", ids)
	visible = true

func show_spirits(names: PackedStringArray, ids: PackedStringArray) -> void:
	_mode = "spirit"
	title.text = "精神"
	list.clear()
	for i in names.size():
		list.add_item(names[i])
	list.set_meta("ids", ids)
	visible = true

func show_stances() -> void:
	_mode = "stance"
	title.text = "防御スタンス"
	list.clear()
	list.add_item("反撃")
	list.add_item("防御")
	list.add_item("回避")
	list.add_item("無抵抗")
	visible = true

func hide_menu() -> void:
	visible = false

func _on_pick(idx: int) -> void:
	match _mode:
		"root":
			match idx:
				0, 1, 2:
					GameAudio.play_se("confirm")
					command_selected.emit(["attack", "spirit", "wait"][idx])
				3:
					GameAudio.play_se("cancel")
					cancelled.emit()
		"weapon":
			var ids: PackedStringArray = list.get_meta("ids")
			if idx < ids.size():
				GameAudio.play_se("confirm")
				weapon_selected.emit(ids[idx])
		"spirit":
			var ids: PackedStringArray = list.get_meta("ids")
			if idx < ids.size():
				GameAudio.play_se("confirm")
				spirit_selected.emit(ids[idx])
		"stance":
			var stances := ["counter", "defend", "evade", "none"]
			if idx < stances.size():
				GameAudio.play_se("confirm")
				stance_selected.emit(stances[idx])