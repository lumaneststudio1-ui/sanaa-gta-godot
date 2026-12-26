extends Node
class_name EngineAudio

var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var sample_rate: float = 22050.0
var muted: bool = false

var phase1: float = 0.0
var phase2: float = 0.0
var horn_p1: float = 0.0
var horn_p2: float = 0.0

var base_freq: float = 48.0
var rpm_val: float = 0.2
var horn_active: bool = false
var drift_active: bool = false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = sample_rate
	gen.buffer_length = 0.08

	player = AudioStreamPlayer.new()
	player.stream = gen
	player.volume_db = -10.0
	add_child(player)
	player.play()
	playback = player.get_stream_playback() as AudioStreamGeneratorPlayback

func set_vehicle_tone(vid: String) -> void:
	match vid:
		"shas": base_freq = 42.0
		"habba": base_freq = 48.0
		"bus": base_freq = 60.0
		_: base_freq = 56.0

func set_muted(m: bool) -> void:
	muted = m
	if player != null:
		player.volume_db = -80.0 if muted else -10.0

func update_params(rpm: float, horn: bool, drifting: bool) -> void:
	rpm_val = clampf(rpm, 0.15, 1.4)
	horn_active = horn
	drift_active = drifting

func _process(_delta: float) -> void:
	if playback == null or muted:
		return
	var frames := playback.get_frames_available()
	if frames <= 0:
		return

	var freq := base_freq * (0.9 + rpm_val * 2.1)
	var inc1 := freq / sample_rate
	var inc2 := (freq * 0.503) / sample_rate
	var h1_inc := 380.0 / sample_rate
	var h2_inc := 478.0 / sample_rate

	for _i in range(frames):
		phase1 = fmod(phase1 + inc1, 1.0)
		phase2 = fmod(phase2 + inc2, 1.0)

		# Warm V6 engine wave (soft-clipped saw + sub-harmonic sine)
		var saw := (phase1 * 2.0 - 1.0) * 0.25
		var sub := sin(phase2 * TAU) * 0.35
		var s := (saw + sub) * (0.28 + rpm_val * 0.22)

		if horn_active:
			horn_p1 = fmod(horn_p1 + h1_inc, 1.0)
			horn_p2 = fmod(horn_p2 + h2_inc, 1.0)
			var h := (sin(horn_p1 * TAU) + sin(horn_p2 * TAU)) * 0.24
			s += h

		if drift_active:
			s += rng.randf_range(-0.14, 0.14)

		s = clampf(s, -0.85, 0.85)
		playback.push_frame(Vector2(s, s))
