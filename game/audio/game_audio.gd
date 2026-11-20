## BGM (single looped stream) + polyphonic SE pool. Autoload as GameAudio.
extends Node

const BGM_VOLUME_DB := -12.0
const SE_VOLUME_DB := -6.0
const SE_POOL_SIZE := 8
const BIG_HIT_DAMAGE := 30

const BGM_PATHS := {
	"title": "res://assets/bgm/bgm_title.mp3",
	"talk": "res://assets/bgm/bgm_talk.mp3",
	"battle": "res://assets/bgm/bgm_battle.mp3",
	"boss": "res://assets/bgm/bgm_boss.mp3",
	"base": "res://assets/bgm/bgm_base.mp3",
}

const SE_PATHS := {
	"select": "res://assets/se/select.wav",
	"confirm": "res://assets/se/confirm.wav",
	"cancel": "res://assets/se/cancel.wav",
	"spirit": "res://assets/se/spirit.wav",
	"shot": "res://assets/se/shot.wav",
	"hit": "res://assets/se/hit.wav",
	"big_hit": "res://assets/se/big_hit.wav",
	"explosion": "res://assets/se/explosion.wav",
	"levelup": "res://assets/se/levelup.wav",
}

var _bgm: AudioStreamPlayer
var _bgm_key := ""
var _se_pool: Array[AudioStreamPlayer] = []
var _se_cache: Dictionary = {}

func _ready() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.volume_db = BGM_VOLUME_DB
	add_child(_bgm)
	for _i in SE_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = SE_VOLUME_DB
		add_child(p)
		_se_pool.append(p)
	for key in SE_PATHS:
		var stream: Variant = load(SE_PATHS[key])
		if stream is AudioStream:
			_se_cache[key] = stream

func play_bgm(key: String, loop := true) -> void:
	if key == _bgm_key and _bgm.playing:
		return
	_bgm_key = key
	var path: String = BGM_PATHS.get(key, "")
	if path == "":
		return
	var stream: Variant = load(path)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		stream.loop = loop
	_bgm.stream = stream
	_bgm.play()

func stop_bgm() -> void:
	_bgm.stop()
	_bgm_key = ""

func bgm_player() -> AudioStreamPlayer:
	return _bgm

func play_se(key: String) -> void:
	var stream: AudioStream = _se_cache.get(key)
	if stream == null:
		return
	var player: AudioStreamPlayer = _se_pool[0]
	for p in _se_pool:
		if not p.playing:
			player = p
			break
	player.stream = stream
	player.play()

func play_combat_hit(step: Dictionary) -> void:
	if step.get("destroyed", false):
		play_se("explosion")
	elif step.get("crit", false) or int(step.get("damage", 0)) >= BIG_HIT_DAMAGE:
		play_se("big_hit")
	elif step.get("hit", false):
		play_se("hit")