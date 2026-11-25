extends Control

const CombatSequenceBuilder := preload("res://ui/combat_sequence.gd")
const PresentationSettings := preload("res://ui/combat_presentation_settings.gd")

enum Phase { TITLE, DIALOGUE, MAP, LOCKED }

@onready var world: Node2D = $World
@onready var map_view: MapView = $World/MapView
@onready var units: UnitLayer = $World/MapView/UnitLayer
@onready var hud: HudPanels = $Hud
@onready var commands: CommandMenu = $CommandMenu
@onready var preview: CombatPreview = $CombatPreview
@onready var status: StatusScreen = $StatusScreen
@onready var dialogue: DialogueWindow = $DialogueWindow
@onready var intermission: IntermissionMenu = $IntermissionMenu
@onready var combat_pres = $CombatPresentation
@onready var title_screen: TitleScreen = $TitleLayer/TitleScreen

var db: DataDB
var party: Party
var rng: Srng
var session: BattleSession
var ep_idx := 0

var ui_phase := Phase.DIALOGUE
var selected: CombatUnit
var move_from: Vector2i
var pending_weapon := ""
var pending_spirit := ""        # ally-target spirit awaiting cursor pick
var pending_target: CombatUnit
var preview_stance := "counter"
var _move_cancel_pos: Vector2i
var _result_label: Label

var _talk_queue: Array = []    # scenario file paths to play in order
var _talk_context := ""        # "prologue" | "pre" | "event" | "enemy_pre" | "combat" | "post"
var _prologue_pending := false # new game: play prologue before ep01 pre-talk (inside the episode's camera regime)
var _reward_applied := false
var _boss_bgm_active := false
var _play_talk_bgm := true

func _ready() -> void:
	# Bundled Japanese font as the project-wide default (same pattern as
	# the FE SRPG): the Web build has no system fonts, so without this
	# all CJK text renders as tofu. Setting the root viewport's theme
	# cascades to every Control, CanvasLayer children included.
	var jp_font := load("res://assets/fonts/NotoSansJP-Regular.ttf") as Font
	if jp_font != null:
		var ui_theme := Theme.new()
		ui_theme.default_font = jp_font
		get_tree().root.theme = ui_theme
		# The viewport theme does NOT cascade through CanvasLayer, so the
		# two CanvasLayer UIs (title, combat presentation) need it directly.
		title_screen.theme = ui_theme
		var cp_root: Variant = combat_pres.get("_root")
		if cp_root is Control:
			(cp_root as Control).theme = ui_theme
	db = DataDB.load_all()
	party = Party.new(db)
	rng = Srng.new()
	rng.seed_rng(42)
	_result_label = Label.new()
	_result_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_result_label.position = Vector2(520, 8)
	add_child(_result_label)
	_wire_signals()
	ui_phase = Phase.TITLE
	title_screen.open()
	GameAudio.play_bgm("title")

func _wire_signals() -> void:
	map_view.cursor_moved.connect(_on_cursor_moved)
	map_view.cell_clicked.connect(_on_cell_clicked)
	map_view.right_clicked.connect(_on_map_right_click)
	commands.command_selected.connect(_on_command)
	commands.weapon_selected.connect(_on_weapon)
	commands.spirit_selected.connect(_on_spirit)
	commands.stance_selected.connect(_on_stance)
	commands.cancelled.connect(_cancel_move)
	preview.confirmed.connect(_execute_attack)
	preview.cancelled.connect(_back_from_preview)
	preview.stance_selected.connect(_on_stance)
	dialogue.finished.connect(_on_dialogue_done)
	status.closed.connect(func(): ui_phase = Phase.MAP)
	intermission.closed.connect(_on_intermission_closed)
	intermission.title_requested.connect(_back_to_title)
	title_screen.new_game_requested.connect(_on_new_game)
	title_screen.continue_requested.connect(_on_continue)

## ---- title / boot flow ----
func _on_new_game() -> void:
	db = DataDB.load_all()
	party = Party.new(db)
	title_screen.visible = false
	_talk_queue.clear()
	_prologue_pending = true
	_start_episode(0)

func _on_continue() -> void:
	var loaded := Party.load(db, TitleScreen.SAVE_PATH)
	if loaded == null:
		_show_msg("ロード失敗（データ破損）")
		return
	party = loaded
	var ep := int(party.meta.get("resume_ep", 0))
	title_screen.visible = false
	_start_episode(ep)

func _back_to_title() -> void:
	if combat_pres.visible:
		return
	_close_overlays()
	_talk_queue.clear()
	ui_phase = Phase.TITLE
	title_screen.open()
	GameAudio.play_bgm("title")

func _on_map_right_click(_cell: Vector2i) -> void:
	if ui_phase != Phase.MAP:
		return
	if pending_spirit != "" or pending_weapon != "":
		pending_spirit = ""
		pending_weapon = ""
		pending_target = null
		map_view.clear_highlights()
		commands.show_root()
		GameAudio.play_se("cancel")
		return
	if commands.visible or preview.visible or status.visible:
		_close_overlays()
		return
	if selected:
		_cancel_move()
		return
	_open_intermission()

## ---- episode / talk flow ----
func _start_episode(idx: int) -> void:
	if idx >= db.episodes.size():
		_result_label.text = "第1部完（バーティカルスライス終了）"
		ui_phase = Phase.LOCKED
		return
	ep_idx = idx
	party.meta["resume_ep"] = idx
	_reward_applied = false
	_boss_bgm_active = false
	session = BattleSession.bootstrap_episode(db.episodes[idx], db, party, rng)
	map_view.setup(session.battle.map)
	units.bind(session.battle)
	map_view.camera.make_current()
	_talk_context = "pre"
	if _prologue_pending:
		_prologue_pending = false
		_queue_talk("prologue")
	_queue_talk(session.episode.get("pre", ""))
	_play_talk_bgm = true
	_play_next_talk()
	_refresh_hud()

func _queue_talk(talk: String) -> void:
	var p := BattleSession.scenario_path(talk)
	if p != "":
		_talk_queue.append(p)

func _play_next_talk() -> void:
	if _talk_queue.is_empty():
		_on_talks_done()
		return
	ui_phase = Phase.DIALOGUE
	if _play_talk_bgm:
		GameAudio.play_bgm("talk")
	dialogue.start(_talk_queue.pop_front())

func _on_dialogue_done() -> void:
	_play_next_talk()

func _on_talks_done() -> void:
	match _talk_context:
		"prologue":
			_start_episode(0)
			_talk_context = ""
			return
		"pre", "event":
			ui_phase = Phase.MAP
		"enemy_pre":
			_enemy_steps()
		"combat":
			ui_phase = Phase.MAP
			commands.show_stances()
		"post":
			ui_phase = Phase.LOCKED
			_start_episode(ep_idx + 1)
		_:
			ui_phase = Phase.MAP
	_talk_context = ""
	_refresh_hud()
	_refresh_bgm()

func _refresh_bgm() -> void:
	if ui_phase == Phase.TITLE or title_screen.visible:
		GameAudio.play_bgm("title")
		return
	if dialogue.visible or ui_phase == Phase.DIALOGUE:
		if _play_talk_bgm:
			GameAudio.play_bgm("talk")
		return
	if intermission.visible:
		GameAudio.play_bgm("base")
		return
	if combat_pres.visible:
		GameAudio.play_bgm("boss" if _want_boss_bgm() else "battle")
		return
	if ui_phase == Phase.MAP:
		GameAudio.play_bgm("boss" if _want_boss_bgm() else "battle")

func _want_boss_bgm() -> bool:
	if _boss_bgm_active:
		return true
	if session == null:
		return false
	for u in session.battle.alive_units("enemy"):
		if u.is_boss:
			return true
	return false

func _note_boss_from_event(ev: Dictionary) -> void:
	var eid := str(ev.get("id", ""))
	if eid.contains("boss") or eid.contains("granitos"):
		_boss_bgm_active = true
	for u in ev.get("units", []):
		if u is CombatUnit and u.is_boss:
			_boss_bgm_active = true

## collect fired battle events; queue their talks if scenario files exist
func _drain_events() -> void:
	for ev in session.battle.poll_events():
		_note_boss_from_event(ev)
		if not ev.get("units", []).is_empty():
			units.refresh()
		_queue_talk(ev.get("talk", ""))
	_refresh_bgm()

func _on_battle_result() -> void:
	if session.battle.result == "victory" and not _reward_applied:
		_reward_applied = true
		party.apply_reward(session.episode.get("reward", {}))
		_talk_context = "post"
		_queue_talk(session.episode.get("post", ""))
		_play_next_talk()
	elif session.battle.result == "defeat":
		_result_label.text = "敗北…"
		ui_phase = Phase.LOCKED

func _refresh_hud() -> void:
	if session == null:
		return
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
	GameAudio.play_se("select")
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if ui_phase == Phase.TITLE or title_screen.visible:
		return
	if ui_phase == Phase.LOCKED and not combat_pres.visible:
		return
	if dialogue.visible:
		return
	if status.visible or intermission.visible or commands.visible or preview.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_close_overlays()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE and (pending_spirit != "" or pending_weapon != ""):
			pending_spirit = ""
			pending_weapon = ""
			pending_target = null
			map_view.clear_highlights()
			commands.show_root()
			GameAudio.play_se("cancel")
			get_viewport().set_input_as_handled()
			return
		match event.keycode:
			KEY_LEFT: map_view.move_cursor(-1, 0)
			KEY_RIGHT: map_view.move_cursor(1, 0)
			KEY_UP: map_view.move_cursor(0, -1)
			KEY_DOWN: map_view.move_cursor(0, 1)
			KEY_S: status.open(session, selected)
			KEY_B: _open_intermission()
			KEY_E: _end_player_phase()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _confirm_cell()
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_S, KEY_B, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return
	if event is InputEventKey and event.pressed and event.keycode == KEY_EQUAL:
		map_view.camera.zoom *= 1.1
	if event is InputEventKey and event.pressed and event.keycode == KEY_MINUS:
		map_view.camera.zoom /= 1.1

func _open_intermission() -> void:
	intermission.open(session)
	GameAudio.play_bgm("base")

func _on_intermission_closed() -> void:
	ui_phase = Phase.MAP
	_refresh_bgm()

func _close_overlays() -> void:
	GameAudio.play_se("cancel")
	commands.hide_menu()
	preview.hide_preview()
	status._close()
	intermission._close()
	map_view.clear_highlights()
	selected = null
	pending_weapon = ""
	pending_spirit = ""
	pending_target = null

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
	if pending_spirit != "":
		if u and selected and session.spirits.check_cast(selected, pending_spirit, u) == "":
			session.spirits.cast(selected, pending_spirit, u)
			GameAudio.play_se("spirit")
			var s: Dictionary = session.db.spirit(pending_spirit)
			_show_msg("%s → %s 発動" % [s.name, u.pilot().get("name", u.unit_id)])
			pending_spirit = ""
			map_view.clear_highlights()
			session.battle.mark_acted(selected)
			_after_action()
		return
	if pending_weapon != "":
		if u and u.side == "enemy" and selected:
			var weapons := session.weapons_on_target_at(selected, selected.pos, cell)
			if pending_weapon in weapons or Weapons.check_use_on(selected, session.db.weapon(pending_weapon), cell, session.battle.map) == "":
				pending_target = u
				var talk := session.battle.events.duel_for(selected, u)
				if talk != "" and BattleSession.scenario_path(talk) != "":
					_talk_context = "combat"
					_queue_talk(talk)
					_play_next_talk()
				else:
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
		var allies := {}
		for ally in session.battle.alive_units(selected.side):
			if session.spirits.check_cast(selected, sid, ally) == "":
				allies[ally.pos] = true
		if allies.is_empty():
			_show_msg("対象にできる味方がいません")
			return
		pending_spirit = sid
		commands.hide_menu()
		map_view.set_highlights(allies, {})
		_show_msg("%s: 対象の味方を選択（Escでキャンセル）" % s.name)
	else:
		if session.spirits.cast(selected, sid) == "":
			GameAudio.play_se("spirit")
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
	var att := selected
	var def := pending_target
	var wpn := pending_weapon
	var stance := preview_stance
	preview.hide_preview()
	commands.hide_menu()
	await _run_combat_exchange(att, def, wpn, stance)
	pending_weapon = ""
	pending_target = null
	_after_action()

func _run_combat_exchange(att: CombatUnit, def: CombatUnit, wpn_id: String, stance: String) -> void:
	var snap := CombatSequenceBuilder.hp_snapshot(att, def)
	var res := Combat.resolve_attack(att, def, wpn_id, session.battle, session.rng, {"stance": stance})
	var terrain_id: String = session.battle.map.terrain_at(def.pos).get("id", "plain")
	var msg := _combat_result_message(res)
	if PresentationSettings.disabled or not res.get("ok", false):
		_post_combat_cleanup(res, msg)
		return
	var steps := CombatSequenceBuilder.build_steps(att, def, wpn_id, res, session.db, snap)
	ui_phase = Phase.LOCKED
	_refresh_bgm()
	combat_pres.play(steps, terrain_id)
	await combat_pres.presentation_finished
	ui_phase = Phase.MAP
	_refresh_bgm()
	_post_combat_cleanup(res, msg)

func _combat_result_message(res: Dictionary) -> String:
	if not res.get("ok", false):
		return res.get("reason", "攻撃不可")
	var msg := "命中" if res.get("hit", false) else "外れ"
	if res.get("damage", 0) > 0:
		msg += " ダメージ %d" % res.damage
	if res.get("destroyed", false):
		msg += " 撃破!"
	if res.has("counter"):
		var cr: Dictionary = res["counter"]
		if cr.get("hit", false) and cr.get("damage", 0) > 0:
			msg += " 反撃 %d" % cr.damage
	return msg

func _post_combat_cleanup(res: Dictionary, msg: String) -> void:
	units.refresh()
	_drain_events()
	session.battle.evaluate()
	_show_msg(msg)

func _cancel_move() -> void:
	GameAudio.play_se("cancel")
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
	if session.battle.result != "":
		_on_battle_result()
		return
	if not _talk_queue.is_empty():
		_talk_context = "event"
		_play_next_talk()
		return
	if session.battle.active_side().is_empty() and session.battle.phase == Battle.SIDE_PLAYER:
		_end_player_phase()

func _end_player_phase() -> void:
	if session.battle.phase != Battle.SIDE_PLAYER:
		return
	session.battle.end_phase()
	_drain_events()
	_refresh_hud()
	if session.battle.phase == Battle.SIDE_ENEMY:
		_run_enemy_turn()

func _run_enemy_turn() -> void:
	ui_phase = Phase.LOCKED
	if not _talk_queue.is_empty():
		_talk_context = "enemy_pre"
		_play_next_talk()
	else:
		call_deferred("_enemy_steps_async")

func _enemy_steps_async() -> void:
	await _enemy_steps()

func _enemy_steps() -> void:
	while session.battle.phase == Battle.SIDE_ENEMY and session.battle.result == "":
		var actors := session.battle.active_side()
		if actors.is_empty():
			session.battle.end_phase()
			_drain_events()
			break
		var u: CombatUnit = actors[0]
		var plan := session.ai.decide(u, session.battle, session.db)
		if plan["move"] != u.pos:
			session.battle.move_unit(u, plan["move"])
		if plan.get("attack") != null:
			var atk: Dictionary = plan["attack"]
			await _run_combat_exchange(u, atk["target"], atk["weapon"], "counter")
		else:
			session.battle.mark_acted(u)
			units.refresh()
			_drain_events()
			session.battle.evaluate()
		if session.battle.result != "":
			break
	units.refresh()
	_refresh_hud()
	ui_phase = Phase.MAP
	if session.battle.result != "":
		_on_battle_result()
	elif not _talk_queue.is_empty():
		_talk_context = "event"
		_play_next_talk()

func _show_msg(text: String) -> void:
	_result_label.text = text
