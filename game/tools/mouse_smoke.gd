## P7-3 mouse smoke: drive the whole boot->title->prologue->map flow with
## injected mouse events only, then select a unit and move it.
## Run: godot --headless --path game --script tools/mouse_smoke.gd
##
## Notes for headless runs:
## - Input.parse_input_event buffers never reach the gui picker without a
##   display server, so events are also pushed into the viewport directly.
## - The window is tiny (64x64); stretch gives the real 1280x720 canvas.
## - gui picking does not descend into nested controls under headless, so
##   Control clicks are injected via control.gui_input / pressed emission
##   (exactly what a real click triggers); Node2D paths get real dispatch.
extends SceneTree

const MAX_FRAMES := 1200

var _frame := 0
var _step := 0
var _wait := 0
var _main: Control
var _fail := 0
var _unit: CombatUnit
var _move_cell := Vector2i(-1, -1)

func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(1280, 720)
	var packed: PackedScene = load("res://main.tscn")
	_main = packed.instantiate()
	root.add_child(_main)

func _failf(msg: String) -> void:
	_fail += 1
	print("[FAIL] " + msg)

func _okf(msg: String) -> void:
	print("[ OK ] " + msg)

## canvas coords -> window coords for pushed events
func _to_window(pos: Vector2) -> Vector2:
	return root.get_final_transform() * pos

func _inject_motion(pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = _to_window(pos)
	Input.parse_input_event(mm)
	# push_unhandled_input expects viewport (canvas) coords, not window
	# coords: with stretch enabled the two can differ and a window-coords
	# push lands on the wrong cell. (push_input is not a substitute: the
	# GUI phase consumes the event before _unhandled_input sees it.)
	var mm2 := InputEventMouseMotion.new()
	mm2.position = pos
	root.push_unhandled_input(mm2)

func _click_canvas(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	## click on the map area: real dispatch through _unhandled_input
	_inject_motion(pos)
	for pressed in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = button
		mb.pressed = pressed
		mb.position = _to_window(pos)
		Input.parse_input_event(mb)
		var mb2 := InputEventMouseButton.new()
		mb2.button_index = button
		mb2.pressed = pressed
		mb2.position = pos
		root.push_unhandled_input(mb2)

func _click_control(c: Control, pos := Vector2.ZERO) -> void:
	## click on a Control: feed the same InputEventMouseButton a real click
	## produces; _gui_input handlers run, Buttons fire via pressed signal.
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = pos
	Input.parse_input_event(mb)
	if c.has_method("_gui_input"):
		c.call("_gui_input", mb)
	if c is BaseButton:
		c.pressed.emit()

func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func _cell_screen(cell: Vector2i) -> Vector2:
	var mv: MapView = _main.map_view
	var world := (Vector2(cell) + Vector2(0.5, 0.5)) * MapColors.TILE_PX
	var cam: Camera2D = mv.camera
	var center := cam.get_screen_center_position()
	var vp := Vector2(root.content_scale_size)
	return (world - center) * cam.zoom + vp * 0.5

func _visible_dialog_ok() -> Button:
	for path in ["OverwriteConfirm", "TitleConfirm"]:
		var dlg: ConfirmationDialog = _main.find_child(path, true, false)
		if dlg and dlg.visible:
			return dlg.get_ok_button()
	return null

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame > MAX_FRAMES:
		_failf("timeout at step %d" % _step)
		return _finish()
	match _step:
		0: # wait for title screen
			if _frame < 15:
				return false
			if not _main.title_screen.visible:
				_failf("title screen not visible at boot")
				return _finish()
			if _main.ui_phase != _main.Phase.TITLE:
				_failf("ui_phase is not TITLE at boot")
				return _finish()
			var cont: Button = _main.title_screen.find_child("ContinueButton", true, false)
			if not cont.disabled and not FileAccess.file_exists(TitleScreen.SAVE_PATH):
				_failf("continue enabled without save")
				return _finish()
			_okf("title screen shown (continue disabled=%s)" % cont.disabled)
			_click_control(_main.title_screen.find_child("NewGameButton", true, false))
			_step = 1
		1: # overwrite confirm may appear if a save exists
			var ok := _visible_dialog_ok()
			if ok:
				ok.pressed.emit()
				_step = 2
				return false
			_step = 2
		2: # prologue + ep01_pre dialogue: click through
			if _main.dialogue.visible:
				_click_control(_main.dialogue)
				return false
			if _main.session == null:
				return false # new-game signal not processed yet
			if _main.ui_phase == _main.Phase.MAP:
				_okf("reached map via mouse clicks only")
				_step = 3
				return false
			if _main.ui_phase == _main.Phase.DIALOGUE:
				return false # between queued talks
			_step = 3
		3: # let the camera settle, then hover + click a player unit
			if _wait < 30:
				_wait += 1
				return false
			for u in _main.session.battle.alive_units("player"):
				if not u.acted:
					_unit = u
					break
			if _unit == null:
				_failf("no active player unit")
				return _finish()
			_inject_motion(_cell_screen(_unit.pos))
			_step = 4
		4: # hover moved the cursor onto the unit
			if _main.map_view.cursor != _unit.pos:
				_failf("hover did not move cursor to unit cell (got %s want %s)" % [_main.map_view.cursor, _unit.pos])
				return _finish()
			_okf("hover cursor-follow works")
			_click_canvas(_cell_screen(_unit.pos))
			_step = 5
		5:
			if _main.selected != _unit:
				_failf("left click did not select unit")
				return _finish()
			_okf("unit selected by click")
			var reach: Dictionary = _main.session.selected_reachable(_unit)
			var best := _unit.pos
			var best_d := -1
			for c in reach:
				var d: int = abs(c.x - _unit.pos.x) + abs(c.y - _unit.pos.y)
				if d > best_d:
					best_d = d
					best = c
			if best == _unit.pos:
				_failf("no reachable cell other than own")
				return _finish()
			_move_cell = best
			_click_canvas(_cell_screen(_move_cell))
			_step = 6
		6:
			if not _unit.moved or _unit.pos != _move_cell:
				_failf("move by click failed (pos=%s moved=%s want=%s)" % [_unit.pos, _unit.moved, _move_cell])
				return _finish()
			if not _main.commands.visible:
				_failf("command menu not shown after move")
				return _finish()
			_okf("unit moved by click; command menu open")
			_step = 7
		7:
			return _finish()
	return false

func _finish() -> bool:
	print("----")
	print("MOUSE SMOKE: %s" % ("PASS" if _fail == 0 else "FAIL (%d)" % _fail))
	quit(0 if _fail == 0 else 1)
	return true
