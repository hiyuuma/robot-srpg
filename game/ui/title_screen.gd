## Title screen: key art (assets/title_key.png if present, else flat bg),
## logo, new game / continue menu. Art is probed on every open() so a
## file dropped in later is picked up automatically.
class_name TitleScreen
extends Control

signal new_game_requested
signal continue_requested

const KEYART := "res://assets/title_key.png"
const SAVE_PATH := "user://robot_srpg_save.json"

var _keyart: TextureRect
var _continue_btn: Button
var _confirm: ConfirmationDialog

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_keyart = TextureRect.new()
	_keyart.set_anchors_preset(Control.PRESET_FULL_RECT)
	_keyart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_keyart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_keyart)
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 16)
	holder.add_child(center)
	var logo := Label.new()
	logo.text = "混界戦線"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 64)
	logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	logo.add_theme_constant_override("shadow_offset_x", 3)
	logo.add_theme_constant_override("shadow_offset_y", 3)
	center.add_child(logo)
	var sub := Label.new()
	sub.text = "（仮称）― Konkai Sensen ―"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	center.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 40)
	center.add_child(spacer)
	var new_btn := Button.new()
	new_btn.name = "NewGameButton"
	new_btn.text = "はじめから"
	new_btn.custom_minimum_size = Vector2(240, 48)
	new_btn.pressed.connect(_on_new_pressed)
	center.add_child(new_btn)
	_continue_btn = Button.new()
	_continue_btn.name = "ContinueButton"
	_continue_btn.text = "つづきから"
	_continue_btn.custom_minimum_size = Vector2(240, 48)
	_continue_btn.pressed.connect(func():
		_audio().play_se("confirm")
		continue_requested.emit())
	center.add_child(_continue_btn)
	_confirm = ConfirmationDialog.new()
	_confirm.name = "OverwriteConfirm"
	_confirm.title = "確認"
	_confirm.dialog_text = "セーブデータが存在します。\nはじめから始めると進行が上書きされます。よろしいですか？"
	_confirm.ok_button_text = "はじめから"
	_confirm.cancel_button_text = "やめる"
	_confirm.confirmed.connect(func(): new_game_requested.emit())
	add_child(_confirm)
	visible = false

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func open() -> void:
	_refresh_keyart()
	_continue_btn.disabled = not has_save()
	visible = true
	var new_btn: Button = find_child("NewGameButton", true, false)
	if new_btn:
		new_btn.grab_focus()

func _refresh_keyart() -> void:
	var tex: Texture2D = null
	if ResourceLoader.exists(KEYART):
		var t: Variant = load(KEYART)
		if t is Texture2D:
			tex = t as Texture2D
	elif FileAccess.file_exists(KEYART):
		var img := Image.load_from_file(KEYART)
		if img:
			tex = ImageTexture.create_from_image(img)
	_keyart.texture = tex

func _audio() -> Node:
	return get_node("/root/GameAudio")

func _on_new_pressed() -> void:
	_audio().play_se("confirm")
	if has_save():
		_confirm.popup_centered()
	else:
		new_game_requested.emit()
