extends SceneTree
## Commander variant: snap mid-presentation frames, not the first visible one.

const Seq := preload("res://ui/combat_sequence.gd")

var _pres
var _frame := 0
var _snapped := 0

func _initialize() -> void:
	var db := DataDB.load_all()
	var party := Party.new(db)
	var rng := Srng.new()
	rng.seed_rng(99)
	var session := BattleSession.bootstrap_episode(db.episodes[0], db, party, rng)
	var att: CombatUnit = null
	var def: CombatUnit = null
	for u in session.battle.units:
		if u.side == "player" and att == null:
			att = u
		if u.side == "enemy" and def == null:
			def = u
	session.battle.move_unit(att, def.pos + Vector2i(-1, 0))
	var wpn: String = ""
	for wid in att.weapon_ids():
		if Weapons.check_use_on(att, session.db.weapon(wid), def.pos, session.battle.map) == "":
			wpn = wid
			break
	if wpn == "":
		wpn = att.weapon_ids()[0]
	var snap := Seq.hp_snapshot(att, def)
	var res := Combat.resolve_attack(att, def, wpn, session.battle, rng, {"stance": "counter"})
	var steps := Seq.build_steps(att, def, wpn, res, db, snap)
	print("STEPS: ", steps.size(), " res keys: ", res.keys())
	var Pres := load("res://ui/combat_presentation.gd")
	_pres = Pres.new()
	root.add_child(_pres)
	_pres.call_deferred("play", steps, "plain")

func _snap(path: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(path)
	print("CAPTURE saved: ", path)

func _process(_delta: float) -> bool:
	_frame += 1

	if _frame == 38:
		_snap("res://../reports/phase5/shot_combat_a.png")
		_snapped += 1
	if _frame == 68:
		_snap("res://../reports/phase5/shot_combat_b.png")
		_snapped += 1
		return true
	if _frame > 600:
		return true
	return false
