## Tile map rendering, camera pan/zoom, grid cursor. No combat logic.
class_name MapView
extends Node2D

signal cursor_moved(cell: Vector2i)
signal cell_clicked(cell: Vector2i)
signal right_clicked(cell: Vector2i)

var game_map: GameMap
var cursor := Vector2i.ZERO
var camera: Camera2D

var move_highlight: Dictionary = {}
var attack_highlight: Dictionary = {}

var zoom_min := 0.5
var zoom_max := 2.0
var _dragging := false
var _drag_start := Vector2.ZERO
var _cam_start := Vector2.ZERO
var _right_dragging := false
var _right_moved := false

func _ready() -> void:
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	add_child(camera)

func setup(gmap: GameMap) -> void:
	game_map = gmap
	cursor = Vector2i(clampi(gmap.width / 2, 0, gmap.width - 1), clampi(gmap.height / 2, 0, gmap.height - 1))
	_center_camera()
	queue_redraw()

func _center_camera() -> void:
	if game_map == null:
		return
	var tw := MapColors.TILE_PX
	camera.position = Vector2(game_map.width, game_map.height) * tw * 0.5

func set_highlights(move_cells: Dictionary, attack_cells: Dictionary) -> void:
	move_highlight = move_cells
	attack_highlight = attack_cells
	queue_redraw()

func clear_highlights() -> void:
	move_highlight.clear()
	attack_highlight.clear()
	queue_redraw()

func set_cursor(cell: Vector2i) -> void:
	if game_map == null or not game_map.in_bounds(cell):
		return
	if cursor != cell:
		cursor = cell
		queue_redraw()
		cursor_moved.emit(cell)

func move_cursor(dx: int, dy: int) -> void:
	set_cursor(cursor + Vector2i(dx, dy))

func _draw() -> void:
	if game_map == null:
		return
	var tw := MapColors.TILE_PX
	for y in game_map.height:
		for x in game_map.width:
			var p := Vector2i(x, y)
			var tid := game_map.terrain_id_at(p)
			var r := Rect2(x * tw, y * tw, tw, tw)
			draw_rect(r, MapColors.color_for(tid))
			if game_map.terrain_at(p).get("block", false):
				draw_rect(r, Color(0, 0, 0, 0.35))
			draw_rect(r, Color(0, 0, 0, 0.15), false, 1.0)
	for cell in move_highlight:
		draw_rect(Rect2(cell.x * tw, cell.y * tw, tw, tw), Color(0.2, 0.45, 1.0, 0.35))
	for cell in attack_highlight:
		draw_rect(Rect2(cell.x * tw, cell.y * tw, tw, tw), Color(1.0, 0.25, 0.2, 0.4))
	var cp := Rect2(cursor.x * tw + 2, cursor.y * tw + 2, tw - 4, tw - 4)
	draw_rect(cp, Color(1.0, 0.95, 0.3), false, 3.0)

func _unhandled_input(event: InputEvent) -> void:
	if game_map == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			camera.zoom = (camera.zoom * 1.1).clamp(Vector2(zoom_min, zoom_min), Vector2(zoom_max, zoom_max))
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			camera.zoom = (camera.zoom / 1.1).clamp(Vector2(zoom_min, zoom_min), Vector2(zoom_max, zoom_max))
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var cell := _screen_to_cell(mb.position)
			if game_map.in_bounds(cell):
				set_cursor(cell)
				cell_clicked.emit(cell)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_right_dragging = true
				_right_moved = false
				_drag_start = mb.position
				_cam_start = camera.position
			else:
				if _right_dragging and not _right_moved:
					var cell := _screen_to_cell(mb.position)
					if game_map.in_bounds(cell):
						right_clicked.emit(cell)
				_right_dragging = false
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			_drag_start = mb.position
			_cam_start = camera.position
			get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _right_dragging:
			if _right_moved or mm.position.distance_to(_drag_start) > 8.0:
				_right_moved = true
				camera.position = _cam_start - (mm.position - _drag_start) / camera.zoom
			get_viewport().set_input_as_handled()
		elif _dragging:
			camera.position = _cam_start - (mm.position - _drag_start) / camera.zoom
			get_viewport().set_input_as_handled()
		else:
			var cell := _screen_to_cell(mm.position)
			if game_map.in_bounds(cell):
				set_cursor(cell)

func _screen_to_cell(screen_pos: Vector2) -> Vector2i:
	var tw := MapColors.TILE_PX
	var local := make_canvas_position_local(screen_pos)
	return Vector2i(int(floor(local.x / tw)), int(floor(local.y / tw)))