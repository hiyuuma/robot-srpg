extends Control

enum Phase { DIALOGUE, MAP, LOCKED }

@onready var world: Node2D = $World
@onready var map_view: MapView = $World/MapView
@onready var units: UnitLayer = $World/MapView/UnitLayer
@onready var hud: HudPanels = $Hud
@onready var commands: CommandMenu = $CommandMenu
@onready var preview: CombatPreview = $CombatPreview
@onready var status: StatusScreen = $StatusScreen
@onready var dialogue: DialogueWindow = $DialogueWindow
@onready var intermission: IntermissionMenu = $IntermissionMenu

var session: BattleSession
var ui_phase := Phase.DIALOGUE
var selected: CombatUnit
var move_from: Vector2i
var pending_weapon := ""
var pending_target: CombatUnit
var preview_stance := "counter"
var _move_cancel_pos: Vector2i
var _result_label: Label

func _ready() -> void:
	session = BattleSession.bootstrap_map01()
	map_view.setup(session.battle.map)
	units.bind(session.battle)
	map_view.camera.make_current()
	_wire_signals()
	_result_label = Label.new()
	_result_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_result_label.position = Vector2(520, 8)
	add_child(_result_label)
	dialogue.start()
	ui_phase = Phase.DIALOGUE
	_refresh_hud()

func _wire_signals() -> void:
	map_view.cursor_moved.connect(_on_cursor_moved)
	map_view.cell_clicked.connect(_on_cell_clicked)
	commands.command_selected.connect(_on_command)
	commands.weapon_selected.connect(_on_weapon)
	commands.spirit_selected.connect(_on_spirit)
	commands.stance_selected.connect(_on_stance)
	commands.cancelled.connect(_cancel_move)
	preview.confirmed.connect(_execute_attack)
	preview.cancelled.connect(_back_from_preview)
	dialogue.finished.connect(_on_dialogue_done)
	status.closed.connect(func(): ui_phase = Phase.MAP)
	intermission.closed.connect(func(): ui_phase = Phase.MAP)

func _on_dialogue_done() -> void:
	ui_phase = Phase.MAP
	_refresh_hud()

func _refresh_hud() -> void:
	hud.set_phase(session.battle)
	hud.show_terrain(session.db, session.battle.map, map_view.cursor)
	var u := session.battle.unit_at(map_view.cursor)
	if u:
		hud.show_unit_tooltip(u)
	else:
		hud.hide_unit_tooltip()

func _on_cursor_moved(_cell: Vector2i) -> void:
	if ui_phase != Phase.MAP:
		return
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if ui_phase == Phase.LOCKED:
		return
	if dialogue.visible:
		return
	if status.visible or intermission.visible or commands.visible or preview.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_close_overlays()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: map_view.move_cursor(-1, 0)
			KEY_RIGHT: map_view.move_cursor(1, 0)
			KEY_UP: map_view.move_cursor(0, -1)
			KEY_DOWN: map_view.move_cursor(0, 1)
			KEY_S: status.open(session, selected)
			KEY_B: intermission.open(session)
			KEY_E: _end_player_phase()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _confirm_cell()
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_S, KEY_B, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return
		# Arrow-key pan camera with middle mouse alternative: hold Space+drag handled in map_view
	if event is InputEventKey and event.pressed and event.keycode == KEY_EQUAL:
		map_view.camera.zoom *= 1.1
	if event is InputEventKey and event.pressed and event.keycode == KEY_MINUS:
		map_view.camera.zoom /= 1.1

func _close_overlays() -> void:
	commands.hide_menu()
	preview.hide_preview()
	status._close()
	intermission._close()
	map_view.clear_highlights()
	selected = null

func _confirm_cell() -> void:
	if ui_phase != Phase.MAP:
		return
	_on_cell_clicked(map_view.cursor)

func _on_cell_clicked(cell: Vector2i) -> void:
	if ui_phase != Phase.MAP or session.battle.phase != Battle.SIDE_PLAYER:
		return
	if session.battle.result != "":
		return
	var u := session.battle.unit_at(cell)
	if pending_weapon != "":
		if u and u.side == "enemy" and selected:
			var weapons := session.weapons_on_target_at(selected, selected.pos, cell)
			if pending_weapon in weapons or Weapons.check_use_on(selected, session.db.weapon(pending_weapon), cell, session.battle.map) == "":
				pending_target = u
				commands.show_stances()
		return
	if selected == null:
		if u and u.side == "player" and not u.acted:
			_select_unit(u)
		return
	if selected and not selected.moved:
		var reach := session.selected_reachable(selected)
		if reach.has(cell):
			_move_cancel_pos = selected.pos
			session.battle.move_unit(selected, cell)
			units.refresh()
			map_view.clear_highlights()
			commands.show_root()
			_refresh_attack_overlay()
		return
func _select_unit(u: CombatUnit) -> void:
	selected = u
	move_from = u.pos
	var reach := session.selected_reachable(u)
	map_view.set_highlights(reach, {})

func _refresh_attack_overlay() -> void:
	if selected == null:
		return
	var atk := session.attackable_from(selected, selected.pos)
	map_view.set_highlights({}, atk)

func _on_command(cmd: String) -> void:
	if selected == null:
		return
	match cmd:
		"attack":
			var ids: PackedStringArray = []
			var names: PackedStringArray = []
			for wid in selected.weapon_ids():
				var w: Dictionary = session.db.weapon(wid)
				if session.battle.map and true:
					var ok := false
					for e in session.battle.alive_units("enemy"):
						if Weapons.check_use_on_at(selected, w, selected.pos, e.pos, session.battle.map) == "":
							ok = true
							break
					if ok:
						ids.append(wid)
						names.append(w.get("name", wid))
			if ids.is_empty():
				_show_msg("射程内に攻撃可能な武装がありません")
			else:
				commands.show_weapons(names, ids)
		"spirit":
			_show_spirit_list()
		"wait":
			session.battle.mark_acted(selected)
			_after_action()

func _show_spirit_list() -> void:
	var names: PackedStringArray = []
	var ids: PackedStringArray = []
	for sid in session.spirits.known(selected.pilot()):
		var reason := session.spirits.check_cast(selected, sid)
		if reason == "":
			var s: Dictionary = session.db.spirit(sid)
			ids.append(sid)
			names.append("%s SP%d" % [s.name, s.cost])
	if ids.is_empty():
		_show_msg("使用できる精神がありません")
	else:
		commands.show_spirits(names, ids)

func _on_weapon(wid: String) -> void:
	pending_weapon = wid
	commands.hide_menu()
	_refresh_attack_overlay()
	_show_msg("攻撃対象を選択")

func _on_spirit(sid: String) -> void:
	var s: Dictionary = session.db.spirit(sid)
	if s.get("target") == "ally":
		_show_msg("味方を選択して精神を発動")
		# simplified: target self unit on same cell select — pick selected for gekirei demo
		for ally in session.battle.alive_units("player"):
			if session.spirits.cast(selected, sid, ally) == "":
				_show_msg("%s 発動" % s.name)
				session.battle.mark_acted(selected)
				commands.hide_menu()
				_after_action()
				return
	else:
		if session.spirits.cast(selected, sid) == "":
			_show_msg("%s 発動" % s.name)
			session.battle.mark_acted(selected)
			commands.hide_menu()
			_after_action()

func _on_stance(stance: String) -> void:
	preview_stance = stance
	if selected and pending_target and pending_weapon != "":
		_open_preview(stance)
	commands.hide_menu()

func _open_preview(stance: String) -> void:
	preview_stance = stance
	var prev := session.combat_preview(selected, pending_target, pending_weapon, stance)
	preview.show_preview(selected, pending_target, prev, stance)

func _back_from_preview() -> void:
	preview.hide_preview()
	commands.show_root()

func _execute_attack() -> void:
	if selected == null or pending_target == null or pending_weapon == "":
		return
	var res := Combat.resolve_attack(selected, pending_target, pending_weapon, session.battle, session.rng, {"stance": preview_stance})
	preview.hide_preview()
	pending_weapon = ""
	pending_target = null
	commands.hide_menu()
	units.refresh()
	session.battle.evaluate()
	var msg := "命中" if res.get("hit", false) else "外れ"
	if res.get("damage", 0) > 0:
		msg += " ダメージ %d" % res.damage
	if res.get("destroyed", false):
		msg += " 撃破!"
	_show_msg(msg)
	_after_action()

func _cancel_move() -> void:
	if selected and selected.moved:
		selected.pos = _move_cancel_pos
		selected.moved = false
	commands.hide_menu()
	map_view.clear_highlights()
	_refresh_attack_overlay()

func _after_action() -> void:
	selected = null
	map_view.clear_highlights()
	commands.hide_menu()
	preview.hide_preview()
	units.refresh()
	_refresh_hud()
	if session.battle.active_side().is_empty() and session.battle.phase == Battle.SIDE_PLAYER:
		_end_player_phase()

func _end_player_phase() -> void:
	if session.battle.phase != Battle.SIDE_PLAYER:
		return
	session.battle.end_phase()
	_refresh_hud()
	if session.battle.phase == Battle.SIDE_ENEMY:
		_run_enemy_turn()

func _run_enemy_turn() -> void:
	ui_phase = Phase.LOCKED
	call_deferred("_enemy_steps")

func _enemy_steps() -> void:
	while session.battle.phase == Battle.SIDE_ENEMY and session.battle.result == "":
		var actors := session.battle.active_side()
		if actors.is_empty():
			session.battle.end_phase()
			break
		var u: CombatUnit = actors[0]
		var plan := session.ai.decide(u, session.battle, session.db)
		if plan["move"] != u.pos:
			session.battle.move_unit(u, plan["move"])
		if plan.get("attack") != null:
			var atk: Dictionary = plan["attack"]
			Combat.resolve_attack(u, atk["target"], atk["weapon"], session.battle, session.rng)
		else:
			session.battle.mark_acted(u)
		session.battle.evaluate()
		units.refresh()
		if session.battle.result != "":
			break
	units.refresh()
	_refresh_hud()
	ui_phase = Phase.MAP
	if session.battle.result != "":
		_result_label.text = "勝利!" if session.battle.result == "victory" else "敗北…"

func _show_msg(text: String) -> void:
	_result_label.text = text