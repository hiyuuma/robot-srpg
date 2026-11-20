## Side-view battle presentation (replays resolve_attack results only).
class_name CombatPresentation
extends CanvasLayer

const PresentationSettings := preload("res://ui/combat_presentation_settings.gd")

signal presentation_finished

const SD_DIR := "res://assets/sd/"
const ICON_DIR := "res://assets/gate1/icons/"
const PILOT_TETTA := "res://assets/gate1/PILOT_TETTA_v2.png"

var _root: Control
var _bg: ColorRect
var _hint: Label
var _att_slot: Control
var _def_slot: Control
var _att_hp: ProgressBar
var _def_hp: ProgressBar
var _cutin: Control
var _fx: Node2D
var _play_tween: Tween
var _tex_sd: Dictionary = {}
var _tex_icon: Dictionary = {}

func _ready() -> void:
	layer = 20
	visible = false
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_bg)
	_fx = Node2D.new()
	_root.add_child(_fx)
	_hint = Label.new()
	_hint.text = "Enter:スキップ  Esc:演出OFF  F:速度2倍"
	_hint.position = Vector2(12, 8)
	_root.add_child(_hint)
	var floor_y := 520.0
	_att_slot = _make_unit_slot(true)
	_att_slot.position = Vector2(180, floor_y - 200)
	_root.add_child(_att_slot)
	_def_slot = _make_unit_slot(false)
	_def_slot.position = Vector2(880, floor_y - 200)
	_root.add_child(_def_slot)
	_att_hp = _make_hp_bar(Vector2(120, floor_y))
	_root.add_child(_att_hp)
	_def_hp = _make_hp_bar(Vector2(720, floor_y))
	_root.add_child(_def_hp)
	_cutin = _make_cutin_layer()
	_root.add_child(_cutin)

func _make_hp_bar(pos: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = pos
	b.custom_minimum_size = Vector2(280, 18)
	b.max_value = 100
	b.show_percentage = false
	return b

func _make_unit_slot(face_right: bool) -> Control:
	var n := Control.new()
	n.custom_minimum_size = Vector2(220, 220)
	var body := ColorRect.new()
	body.color = Color(0.25, 0.28, 0.35, 0.9)
	body.size = Vector2(100, 120)
	body.position = Vector2(60, 80)
	n.add_child(body)
	var head := TextureRect.new()
	head.name = "Head"
	head.custom_minimum_size = Vector2(64, 64)
	head.position = Vector2(78, 8)
	head.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.add_child(head)
	var sd := TextureRect.new()
	sd.name = "SD"
	sd.custom_minimum_size = Vector2(200, 200)
	sd.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	sd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.add_child(sd)
	var ph := Label.new()
	ph.name = "Placeholder"
	ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ph.position = Vector2(20, 160)
	ph.add_theme_font_size_override("font_size", 12)
	n.add_child(ph)
	if not face_right:
		n.scale.x = -1
		n.pivot_offset = Vector2(110, 110)
		ph.scale.x = -1
	return n

func _make_cutin_layer() -> Control:
	var c := Control.new()
	c.visible = false
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := ColorRect.new()
	band.color = Color(0.05, 0.08, 0.2, 0.85)
	band.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	band.offset_left = -640
	band.offset_right = 640
	band.offset_top = -90
	band.offset_bottom = 90
	c.add_child(band)
	var row := HBoxContainer.new()
	row.name = "Box"
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	row.add_theme_constant_override("separation", 24)
	c.add_child(row)
	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.custom_minimum_size = Vector2(140, 180)
	portrait.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(portrait)
	var title := Label.new()
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 28)
	row.add_child(title)
	return c

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_request_skip()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				PresentationSettings.disabled = true
				_request_skip()
				get_viewport().set_input_as_handled()
			KEY_F:
				PresentationSettings.speed_2x = not PresentationSettings.speed_2x
				_hint.text = "Enter:スキップ  Esc:演出OFF  F:速度2倍" + (" [ON]" if PresentationSettings.speed_2x else "")
				get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_request_skip()
		get_viewport().set_input_as_handled()

func _request_skip() -> void:
	if _play_tween and _play_tween.is_valid():
		_play_tween.kill()
	_finish()

func play(steps: Array, terrain_id: String) -> void:
	if steps.is_empty():
		presentation_finished.emit()
		return
	visible = true
	_apply_background(terrain_id)
	if _play_tween and _play_tween.is_valid():
		_play_tween.kill()
	_play_tween = create_tween()
	_play_tween.set_parallel(false)
	for step in steps:
		_queue_step(_play_tween, step)
	_play_tween.tween_callback(_finish)

func _finish() -> void:
	if not visible:
		return
	visible = false
	_cutin.visible = false
	for c in _fx.get_children():
		c.queue_free()
	presentation_finished.emit()

func _apply_background(terrain_id: String) -> void:
	var base := MapColors.color_for(terrain_id)
	_bg.color = base.darkened(0.35)

func _tex_sd_for(unit_id: String) -> Texture2D:
	if _tex_sd.has(unit_id):
		return _tex_sd[unit_id]
	var t: Variant = load(SD_DIR + unit_id + ".png")
	_tex_sd[unit_id] = t if t is Texture2D else null
	return _tex_sd[unit_id]

func _tex_icon_for(unit_id: String) -> Texture2D:
	if _tex_icon.has(unit_id):
		return _tex_icon[unit_id]
	var t: Variant = load(ICON_DIR + unit_id + ".png")
	_tex_icon[unit_id] = t if t is Texture2D else null
	return _tex_icon[unit_id]

func _bind_slot(slot: Control, unit: CombatUnit, use_sd: bool) -> void:
	var sd: TextureRect = slot.get_node("SD")
	var head: TextureRect = slot.get_node("Head")
	var body: ColorRect = slot.get_child(0)
	var ph: Label = slot.get_node("Placeholder")
	var tex := _tex_sd_for(unit.unit_id) if use_sd else null
	if tex:
		sd.texture = tex
		sd.visible = true
		head.visible = false
		body.visible = false
		ph.visible = false
	else:
		sd.visible = false
		head.visible = true
		body.visible = true
		ph.visible = true
		ph.text = unit.data().get("name", unit.unit_id)
		var ic := _tex_icon_for(unit.unit_id)
		head.texture = ic
		if not ic:
			head.visible = false

func _setup_bars(step: Dictionary) -> void:
	_att_hp.max_value = step.att_max
	_def_hp.max_value = step.def_max
	_att_hp.value = step.att_hp_start
	_def_hp.value = step.def_hp_start

func _queue_step(tw: Tween, step: Dictionary) -> void:
	var att: CombatUnit = step.att
	var def: CombatUnit = step.def
	var att_off := Vector2(-280, 0)
	var def_off := Vector2(280, 0)
	tw.tween_callback(func():
		_bind_slot(_att_slot, att, true)
		_bind_slot(_def_slot, def, true)
		_setup_bars(step)
		_att_slot.position = Vector2(180, 320) + att_off
		_def_slot.position = Vector2(880, 320) + def_off
		_att_slot.modulate = Color.WHITE
		_def_slot.modulate = Color.WHITE
	)
	var ent := _td(0.35)
	tw.tween_property(_att_slot, "position", Vector2(180, 320), ent).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_def_slot, "position", Vector2(880, 320), ent).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if step.cutin:
		tw.tween_callback(func(): _show_cutin(att, step.weapon_name))
		tw.tween_interval(_td(0.8))
		tw.tween_callback(func(): _cutin.visible = false)
	if step.melee:
		_queue_melee(tw, step)
	else:
		_queue_ranged(tw, step)

func _show_cutin(att: CombatUnit, wname: String) -> void:
	_cutin.visible = true
	var hbox: HBoxContainer = _cutin.get_node("Box")
	hbox.get_node("Title").text = wname
	hbox.get_node("Portrait").texture = _pilot_portrait(att.pilot().get("id", ""))

func _pilot_portrait(pid: String) -> Texture2D:
	if pid == "p_tetta" or pid == "tetta":
		var t: Variant = load(PILOT_TETTA)
		return t as Texture2D if t is Texture2D else null
	var ic := _tex_icon_for(pid)
	return ic

func _queue_melee(tw: Tween, step: Dictionary) -> void:
	var dash := _td(0.22)
	tw.tween_property(_att_slot, "position", _att_slot.position + Vector2(120, 0), dash)
	tw.tween_property(_att_slot, "scale", Vector2(1.08, 1.08), dash * 0.5)
	tw.tween_property(_att_slot, "scale", Vector2(1.0, 1.0), dash * 0.5)
	if step.hit:
		_queue_hit(tw, step, _def_slot, _def_hp, step.def_hp_end)
	else:
		_queue_miss(tw, _def_slot)

func _queue_ranged(tw: Tween, step: Dictionary) -> void:
	tw.tween_callback(func():
		GameAudio.play_se("shot")
		_spawn_bolt(_att_slot.position + Vector2(80, 40), _def_slot.position + Vector2(-40, 40)))
	tw.tween_interval(_td(0.28))
	if step.hit:
		_queue_hit(tw, step, _def_slot, _def_hp, step.def_hp_end)
	else:
		_queue_miss(tw, _def_slot)

func _queue_hit(tw: Tween, step: Dictionary, victim: Control, hp_bar: ProgressBar, hp_end: int) -> void:
	var kb := _td(0.18)
	tw.tween_callback(func():
		GameAudio.play_combat_hit(step)
		_flash(victim))
	tw.tween_property(victim, "position", victim.position + Vector2(40, 0), kb)
	tw.tween_property(hp_bar, "value", hp_end, _td(0.35))
	tw.tween_callback(func(): _float_damage(victim.global_position + Vector2(0, -40), step.damage))
	if step.destroyed:
		tw.tween_callback(func(): _explode(victim))
		tw.tween_property(victim, "modulate:a", 0.0, _td(0.45))
	tw.tween_interval(_td(0.15))

func _queue_miss(tw: Tween, victim: Control) -> void:
	var d := _td(0.2)
	tw.tween_property(victim, "position", victim.position + Vector2(50, 0), d)
	tw.tween_callback(func(): _float_text(victim.global_position + Vector2(0, -50), "MISS", Color.CYAN))
	tw.tween_property(victim, "position", victim.position, d)

func _spawn_bolt(from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	line.width = 6
	line.default_color = Color(1, 0.85, 0.2, 0.95)
	line.points = PackedVector2Array([from, to])
	_fx.add_child(line)
	var tw := create_tween()
	tw.tween_property(line, "modulate:a", 0.0, _td(0.25))
	tw.tween_callback(line.queue_free)

func _flash(node: Control) -> void:
	var tw := create_tween()
	tw.tween_property(node, "modulate", Color(2, 0.4, 0.4), _td(0.08))
	tw.tween_property(node, "modulate", Color.WHITE, _td(0.12))

func _explode(node: Control) -> void:
	var c := ColorRect.new()
	c.color = Color(1, 0.5, 0.1, 0.8)
	c.size = Vector2(30, 30)
	c.position = node.position + Vector2(70, 60)
	_root.add_child(c)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(4, 4), _td(0.35))
	tw.parallel().tween_property(c, "modulate:a", 0.0, _td(0.35))
	tw.tween_callback(c.queue_free)

func _float_damage(pos: Vector2, dmg: int) -> void:
	_float_text(pos, str(dmg), Color.ORANGE_RED)

func _float_text(pos: Vector2, text: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.modulate = col
	lbl.position = pos
	_root.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position", pos + Vector2(0, -48), _td(0.55))
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, _td(0.55))
	tw.tween_callback(lbl.queue_free)

func _td(sec: float) -> float:
	return sec * PresentationSettings.time_mul()