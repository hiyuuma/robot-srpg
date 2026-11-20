extends SceneTree
## Acceptance screenshot tool (commander use).
## Run: godot --path game --rendering-driver opengl3 --script tools/capture.gd
## Plays through the episode pre-dialogue, then screenshots the map.

var _frame := 0
var _presses := 0
var _snapped_dialogue := false

func _initialize() -> void:
	var packed: PackedScene = load("res://main.tscn")
	root.add_child(packed.instantiate())

func _snap(path: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(path)
	print("CAPTURE saved: ", path)

func _press_accept() -> void:
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev2 := InputEventAction.new()
	ev2.action = "ui_accept"
	ev2.pressed = false
	Input.parse_input_event(ev2)

func _process(_delta: float) -> bool:
	_frame += 1
	if not _snapped_dialogue and _frame > 90:
		_snap("res://../reports/phase4/shot_ep01_dialogue.png")
		_snapped_dialogue = true
	if _snapped_dialogue and _presses < 45 and _frame % 15 == 0:
		_press_accept()
		_presses += 1
	if _presses >= 45 and _frame % 60 == 0:
		_snap("res://../reports/phase4/shot_ep01_map.png")
		return true
	if _frame > 3000:
		return true
	return false
