## Minimal scenario JSON dialogue (names + portrait placeholders).
class_name DialogueWindow
extends PanelContainer

signal finished

var db_path := "res://data/scenarios/sample_talk.json"
var lines: Array = []
var index := 0
var name_label: Label
var body_label: Label
var portrait_left: TextureRect
var portrait_right: TextureRect

const PILOT_TETTA := "res://assets/gate1/PILOT_TETTA_v2.png"

func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -220
	custom_minimum_size = Vector2(0, 220)
	var h := HBoxContainer.new()
	add_child(h)
	portrait_left = TextureRect.new()
	portrait_left.custom_minimum_size = Vector2(160, 200)
	portrait_left.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	portrait_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(portrait_left)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 20)
	mid.add_child(name_label)
	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(body_label)
	portrait_right = TextureRect.new()
	portrait_right.custom_minimum_size = Vector2(160, 200)
	portrait_right.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	portrait_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(portrait_right)
	var adv := Button.new()
	adv.text = "次へ (Enter)"
	adv.pressed.connect(_advance)
	mid.add_child(adv)

func start(path: String = "") -> void:
	if path != "":
		db_path = path
	_load()
	index = 0
	visible = lines.size() > 0
	if visible:
		_show_line()
	else:
		finished.emit()

func _load() -> void:
	lines.clear()
	if not FileAccess.file_exists(db_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(db_path))
	if parsed is Array:
		lines = parsed
	elif parsed is Dictionary and parsed.has("lines"):
		lines = parsed["lines"]

func _show_line() -> void:
	var row: Dictionary = lines[index]
	name_label.text = row.get("name", "")
	body_label.text = row.get("text", "")
	portrait_left.texture = null
	portrait_right.texture = null
	var side: String = row.get("side", "left")
	var tex: Texture2D = _portrait(row.get("portrait", ""))
	if side == "right":
		portrait_right.texture = tex
	else:
		portrait_left.texture = tex

func _portrait(key: String) -> Texture2D:
	if key == "tetta":
		var t: Variant = load(PILOT_TETTA)
		if t is Texture2D:
			return t as Texture2D
	return null

func _advance() -> void:
	GameAudio.play_se("confirm")
	index += 1
	if index >= lines.size():
		visible = false
		finished.emit()
	else:
		_show_line()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept"):
		_advance()
		get_viewport().set_input_as_handled()