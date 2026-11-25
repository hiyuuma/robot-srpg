## Commander capture: title screen -> new game -> prologue (2 shots).
extends SceneTree

var _frame := 0
var _stage := 0
var _main: Node

func _initialize() -> void:
	var packed: PackedScene = load("res://main.tscn")
	_main = packed.instantiate()
	root.add_child(_main)

func _shot(path: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("shot: ", path)

func _process(_delta: float) -> bool:
	_frame += 1
	if _stage == 0 and _frame > 90:
		_shot("res://../reports/phase7/shot_title.png")
		# press "はじめから" via the title screen's button
		var title: Variant = _main.get("title_screen")
		if title:
			for b in title.find_children("*", "Button", true, false):
				if (b as Button).text.find("はじめから") >= 0:
					(b as Button).pressed.emit()
					print("pressed new game")
		_stage = 1
		_frame = 0
	elif _stage == 1 and _frame > 60:
		_shot("res://../reports/phase7/shot_prologue1.png")
		_stage = 2
		_frame = 0
	elif _stage == 2:
		# advance dialogue lines by simulating the dialogue advance path
		var dv: Variant = _main.get("dialogue")
		if dv and bool(dv.get("visible")):
			if _frame % 20 == 0:
				dv.find_child("NextButton", true, false).emit_signal("pressed")
		if _frame > 200:
			_shot("res://../reports/phase7/shot_prologue2.png")
			return true
	return false
