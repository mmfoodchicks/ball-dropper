extends Node
## Autoload "Sfx": tiny procedural sound effects, played through a small pool
## of players. Most are generated here as 16-bit WAVs; the heroes' shots are
## files (assets/audio/shot_HERO_N.wav, tools/make_shots.py).
## GDD: "Strong visual and audio feedback".
## Also owns the Music and SFX buses (volumes from Meta.settings), the music
## (music.gd) and haptics (Input.vibrate_handheld, throttled).

const BalanceS := preload("res://src/balance.gd")
const MusicS := preload("res://src/autoload/music.gd")

const MIX_RATE := 22050
const POOL_SIZE := 12
## Minimum gap between vibrations, so a burst of hits is one buzz.
const BUZZ_GAP_MS := 80
## Music level during a run, relative to the menu, so it sits under combat.
const RUN_MUSIC := 0.5
## A hero's shot: how many takes it has, how loud, and how much deeper and
## louder a charged volley is (Ember's every fourth).
const SHOT_PATH := "res://assets/audio/shot_%s_%d.wav"
const SHOT_TAKES := 4
const SHOT_DB := -12.0
const CHARGED_PITCH := 0.8
const CHARGED_DB := 2.5

var music: MusicS

var _streams := {}
var _pool: Array = []
var _pool_next := 0
var _seq_queue: Array = []
var _seq_t := 0.0
var _last_take := 0
var _last_buzz := -100000
## The run's music level, on its way there: a change is never a step.
var _duck := 1.0
var _in_run := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_build_library()
	Meta.settings_changed.connect(apply_settings)
	apply_settings()
	music = MusicS.new()
	add_child(music)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func apply_settings() -> void:
	## Bus volumes follow Meta.settings; "muted" silences everything.
	AudioServer.set_bus_mute(0, Meta.muted)
	for pair: Array in [["Music", "music"], ["SFX", "sfx"]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx == -1:
			continue
		var v := float(Meta.settings.get(pair[1], 1.0))
		if pair[0] == "Music":
			v *= _duck
		AudioServer.set_bus_mute(idx, v <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


func set_in_run(on: bool) -> void:
	## Lower the music under combat; full level again in the menus.
	_in_run = on


func buzz(ms := 30, gap_ms := BUZZ_GAP_MS) -> void:
	## A short vibration for big moments (hits taken, elite kills, Sieve
	## gates), throttled and only on phones with haptics switched on.
	## Frequent sources pass a longer gap_ms so they never hum constantly.
	if not bool(Meta.settings.get("haptics", true)) or not OS.has_feature("mobile"):
		return
	var now := Time.get_ticks_msec()
	if now - _last_buzz < gap_ms:
		return
	_last_buzz = now
	Input.vibrate_handheld(ms)


func _process(delta: float) -> void:
	var duck := RUN_MUSIC if _in_run else 1.0
	if _duck != duck:
		_duck = move_toward(_duck, duck, delta * (1.0 - RUN_MUSIC) / MusicS.FADE)
		apply_settings()
	if _seq_queue.is_empty():
		return
	_seq_t += delta
	while not _seq_queue.is_empty():
		var head: Array = _seq_queue[0]
		if _seq_t < float(head[1]):
			break
		_seq_queue.pop_front()
		play(str(head[0]))


# ---------------------------------------------------------------- public api


func shoot(hero: String, charged := false) -> void:
	## A volley, in the hero's own sound: never the same take twice in a row.
	_last_take = (_last_take + randi_range(1, SHOT_TAKES - 1)) % SHOT_TAKES
	var db := SHOT_DB + (CHARGED_DB if charged else 0.0)
	var pitch := CHARGED_PITCH if charged else 1.0
	play("shot_%s_%d" % [hero, _last_take + 1], 0.03, db, pitch)


func play(sound: String, pitch_jitter := 0.0, volume_db := 0.0, pitch := 1.0) -> void:
	if Meta.muted or DisplayServer.get_name() == "headless" or not _streams.has(sound):
		return
	var player: AudioStreamPlayer = _find_player()
	player.stream = _streams[sound]
	player.pitch_scale = pitch + randf_range(-pitch_jitter, pitch_jitter)
	player.volume_db = volume_db
	player.play()


func play_sequence(steps: Array) -> void:
	## steps: Array of [name, at_seconds] relative to now.
	_seq_queue = steps.duplicate()
	_seq_t = 0.0


func jingle_win() -> void:
	play_sequence([["note_c", 0.0], ["note_e", 0.12], ["note_g", 0.24], ["note_c2", 0.4]])


func jingle_lose() -> void:
	play_sequence([["note_g", 0.0], ["note_e", 0.16], ["note_c_low", 0.34]])


# ---------------------------------------------------------------- library


func _find_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _pool:
		if not p.playing:
			return p
	_pool_next = (_pool_next + 1) % _pool.size()
	return _pool[_pool_next]


func _build_library() -> void:
	_streams = {
		"shoot": _tone(880.0, 560.0, 0.05, "square", 0.16),
		"hit": _tone(240.0, 180.0, 0.05, "saw", 0.2),
		"peon_die": _tone(340.0, 110.0, 0.12, "saw", 0.26),
		"elite_die": _tone(520.0, 80.0, 0.28, "saw", 0.34),
		"hurt": _tone(150.0, 90.0, 0.14, "square", 0.3),
		"ball_tick": _tone(1250.0, 1400.0, 0.03, "sine", 0.14),
		"gate_mult": _tone(620.0, 1240.0, 0.13, "tri", 0.3),
		"gate_sub": _tone(300.0, 130.0, 0.16, "saw", 0.3),
		"bounce": _tone(380.0, 950.0, 0.1, "sine", 0.26),
		"mystery": _tone(700.0, 1500.0, 0.22, "tri", 0.3),
		"drop_start": _tone(500.0, 700.0, 0.09, "sine", 0.24),
		"upgrade": _tone(523.0, 1046.0, 0.2, "tri", 0.3),
		"reroll": _tone(400.0, 300.0, 0.08, "square", 0.2),
		"button": _tone(660.0, 660.0, 0.04, "sine", 0.18),
		"boss_roar": _tone(110.0, 55.0, 0.5, "saw", 0.4),
		"charge_warn": _tone(220.0, 220.0, 0.12, "square", 0.22),
		"second_wind": _tone(330.0, 990.0, 0.35, "tri", 0.34),
		"note_c": _tone(523.0, 523.0, 0.12, "tri", 0.3),
		"note_e": _tone(659.0, 659.0, 0.12, "tri", 0.3),
		"note_g": _tone(784.0, 784.0, 0.12, "tri", 0.3),
		"note_c2": _tone(1046.0, 1046.0, 0.2, "tri", 0.3),
		"note_c_low": _tone(262.0, 262.0, 0.25, "saw", 0.3),
		"clock_tick": _tone(1100.0, 1100.0, 0.035, "square", 0.16),
		"wave_sting": _tone(160.0, 420.0, 0.32, "saw", 0.36),
		"blast": _tone(130.0, 45.0, 0.14, "noise", 0.26),
		"self_blast": _tone(420.0, 70.0, 0.22, "saw", 0.34),
		"zap": _tone(1500.0, 800.0, 0.06, "square", 0.14),
		"freeze": _tone(1700.0, 2500.0, 0.1, "sine", 0.18),
		"mimic_open": _tone(260.0, 640.0, 0.16, "saw", 0.3),
		"thief_laugh": _tone(980.0, 620.0, 0.24, "square", 0.22),
		"thief_grab": _tone(700.0, 1500.0, 0.07, "tri", 0.26),
		"sizzle": _tone(900.0, 500.0, 0.18, "noise", 0.18),
	}
	for hero: String in BalanceS.CHARACTERS:
		for take in range(1, SHOT_TAKES + 1):
			_streams["shot_%s_%d" % [hero, take]] = load(SHOT_PATH % [hero, take])


func _tone(f0: float, f1: float, dur: float, shape: String, vol: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var freq := lerpf(f0, f1, t)
		phase += freq / MIX_RATE
		var s := _sample(shape, phase)
		# Fast attack, exponential-ish decay envelope.
		var env := minf(1.0, t * 30.0) * pow(1.0 - t, 1.6)
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _sample(shape: String, phase: float) -> float:
	var p := fmod(phase, 1.0)
	match shape:
		"square":
			return 1.0 if p < 0.5 else -1.0
		"saw":
			return 2.0 * p - 1.0
		"tri":
			return 4.0 * absf(p - 0.5) - 1.0
		"noise":
			return randf_range(-1.0, 1.0)
	return sin(p * TAU)
