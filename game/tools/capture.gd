extends SceneTree
## Acceptance screenshot tool (commander use).
## Run: godot --path game --rendering-driver opengl3 --script tools/capture.gd
## Saves reports/phase3/shot_1_dialogue.png and shot_2_map.png.

var _stage := 0
var _wait := 0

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
	_wait += 1
	match _stage:
		0:
			if _wait > 90:
				_snap("res://../reports/phase3/shot_1_dialogue.png")
				_stage = 1
				_wait = 0
		1:
			if _wait > 10:
				_press_accept()
				_wait = 0
				_stage = 2
		2:
			if _wait > 30:
				_press_accept()
				_wait = 0
				_stage = 3
		3:
			if _wait > 30:
				_press_accept()
				_wait = 0
				_stage = 4
		4:
			if _wait > 30:
				_press_accept()
				_wait = 0
				_stage = 5
		5:
			if _wait > 60:
				_snap("res://../reports/phase3/shot_2_map.png")
				return true
	return false
