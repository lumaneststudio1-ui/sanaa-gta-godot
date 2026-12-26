extends Node
class_name EngineAudio

var engine_player: AudioStreamPlayer
var horn_player: AudioStreamPlayer
var skid_player: AudioStreamPlayer

var muted: bool = false
var base_pitch: float = 0.92

func _ready() -> void:
	engine_player = _make_loop_player("res://assets/audio/engine.wav", -9.0)
	horn_player = _make_loop_player("res://assets/audio/horn.wav", -80.0)
	skid_player = _make_loop_player("res://assets/audio/skid.wav", -80.0)
	engine_player.play()
	horn_player.play()
	skid_player.play()

func _make_loop_player(path: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var wav: AudioStreamWAV = load(path)
	if wav != null:
		var dup: AudioStreamWAV = wav.duplicate()
		dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
		dup.loop_begin = 0
		dup.loop_end = int(dup.data.size() / 2)
		p.stream = dup
	p.volume_db = vol_db
	add_child(p)
	return p

func set_vehicle_tone(vid: String) -> void:
	match vid:
		"shas": base_pitch = 0.84
		"habba": base_pitch = 0.94
		"bus": base_pitch = 1.08
		_: base_pitch = 1.02

func set_muted(m: bool) -> void:
	muted = m
	if muted:
		engine_player.volume_db = -80.0
		horn_player.volume_db = -80.0
		skid_player.volume_db = -80.0

func update_params(rpm: float, horn: bool, drifting: bool) -> void:
	if muted:
		return
	var r := clampf(rpm, 0.15, 1.35)
	engine_player.pitch_scale = lerpf(engine_player.pitch_scale, base_pitch * (0.68 + r * 1.45), 0.18)
	engine_player.volume_db = lerpf(engine_player.volume_db, -13.0 + r * 6.5, 0.18)

	var target_horn := -6.0 if horn else -80.0
	horn_player.volume_db = lerpf(horn_player.volume_db, target_horn, 0.35)

	var target_skid := -10.0 if drifting else -80.0
	skid_player.volume_db = lerpf(skid_player.volume_db, target_skid, 0.25)
