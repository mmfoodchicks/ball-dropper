extends Node
## The music (a child of the Sfx autoload). Every place has its loop: the
## menus and the shop the calm one, the waves "Ember Drive", the boss and the
## Sieve their own. Loops fade into each other.
##
## A loop can have layers (music_fight_2.ogg, music_fight_3.ogg): same length,
## tempo and chords, played locked to it by one player, so they come and go
## without a cut. Tension, 0 to 1, brings them in one after the other and
## speeds the whole up a little. It follows the hero's health, and the boss's
## too, whichever is lower, and always glides; a loop on its way out keeps the
## tension it had. Loops are drop-in Ogg files
## (tools/make_music.py, make_fight_music.py, make_score.py); one without
## layer files just plays.

const PATH := "res://assets/audio/music_%s.ogg"
const LOOPS := {"calm": "lantern", "fight": "fight", "boss": "boss", "sieve": "sieve"}
const LAYERS := 3
## Seconds to fade from one loop to another.
const FADE := 1.2
## Health (a share of the full bar) where tension starts, and where it peaks.
## The first layer is half in at half health and full at 40%; the second
## starts there.
const EASY_ABOVE := 0.6
const PEAK_BELOW := 0.2
## Seconds from no tension to all of it, and back.
const RISE := 4.0
const FALL := 9.0
## How much faster the music runs at the peak: under one semitone higher, too
## little to sound like another key.
const SPEED_UP := 0.055
const SILENT_DB := -80.0

## The loop that plays or is fading in.
var playing := "calm"
## Its tension.
var tension: float:
	get:
		return _tense[playing]
var _want := 0.0
## Loop -> its player, how far each is faded in (0 to 1), and its tension.
var _players := {}
var _mix := {}
var _tense := {}
## A separate, unpitched double thump. Only the player's own health drives it.
var _heart := AudioStreamPlayer.new()
var _danger := 0.0
var _beat_phase := 0.0


func _ready() -> void:
	_heart.bus = "Music"
	add_child(_heart)
	if DisplayServer.get_name() != "headless":
		_heart.stream = heartbeat()
	for id: String in LOOPS:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		add_child(player)
		_players[id] = player
		_mix[id] = 1.0 if id == playing else 0.0
		_tense[id] = 0.0
		if DisplayServer.get_name() != "headless":
			player.stream = stream_of(id)
	if _players[playing].stream != null:
		_players[playing].play()
	_apply()


static func stream_of(id: String) -> AudioStream:
	## The loop with its layers in one stream, or null without a file.
	var parts: Array[AudioStream] = []
	for i in range(1, LAYERS + 1):
		var path := PATH % (LOOPS[id] + ("" if i == 1 else "_%d" % i))
		if not ResourceLoader.exists(path):
			break
		var part: AudioStream = load(path)
		if part is AudioStreamOggVorbis:
			(part as AudioStreamOggVorbis).loop = true
		parts.append(part)
	if parts.size() < 2:
		return parts[0] if parts.size() == 1 else null
	var all := AudioStreamSynchronized.new()
	all.stream_count = parts.size()
	for i in parts.size():
		all.set_sync_stream(i, parts[i])
		all.set_sync_stream_volume(i, 0.0 if i == 0 else SILENT_DB)
	return all


static func tension_at(health: float) -> float:
	## Health as a share of the full bar.
	return clampf((EASY_ABOVE - health) / (EASY_ABOVE - PEAK_BELOW), 0.0, 1.0)


static func layer_level(layer: int, at: float) -> float:
	## How loud a layer is at this tension (0 to 1): the loop itself always,
	## the second over the first half, the third over the second.
	if layer == 0:
		return 1.0
	var half := 1.0 / (LAYERS - 1)
	return smoothstep(half * (layer - 1), half * layer, at)


func follow(state: String, arena) -> void:
	## main.gd tells it where the game is, every frame.
	var id := "calm"
	var health := 1.0
	var danger := 0.0
	if state in ["dropper", "result"]:
		id = "sieve"
	elif state == "combat" and arena != null:
		id = "boss" if arena._is_boss_wave else "fight"
		health = arena.run.hp / maxf(arena.run.max_hp, 1.0)
		if arena.state == "fight" and not get_tree().paused:
			danger = danger_at(health)
		if arena.boss != null and arena.boss.alive:
			health = minf(health, arena.boss_fraction())
	play(id, tension_at(health))
	_set_danger(danger)


func play(id: String, at_tension := 0.0) -> void:
	_want = at_tension
	if id == playing:
		return
	playing = id
	var player: AudioStreamPlayer = _players[id]
	if player.stream_paused:
		player.stream_paused = false
	elif not player.playing and player.stream != null and player.is_inside_tree():
		player.play()
	if _mix[id] <= 0.0:
		# Nobody heard it yet, so it can start at the right tension.
		_tense[id] = _want


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _danger > 0.0:
		_beat_phase += delta * beat_bpm(_danger) / 60.0
		if _beat_phase >= 1.0:
			_beat_phase = fmod(_beat_phase, 1.0)
			if _heart.stream != null:
				_heart.play()
	# With no file for this place, the calm loop plays on.
	var heard := playing
	if _players[playing].stream == null and _players["calm"].stream != null:
		heard = "calm"
	for id: String in _mix:
		_mix[id] = move_toward(_mix[id], 1.0 if id == heard else 0.0, delta / FADE)
	_tense[playing] = move_toward(tension, _want, delta / (RISE if _want > tension else FALL))
	_apply()


func _apply() -> void:
	for id: String in _players:
		var player: AudioStreamPlayer = _players[id]
		var mix: float = _mix[id]
		player.volume_db = _db(sin(mix * PI * 0.5))
		if mix <= 0.0 and player.playing:
			if id == "calm":
				# It goes on where it stopped; the others start over.
				player.stream_paused = true
			else:
				player.stop()
		var layers := player.stream as AudioStreamSynchronized
		if layers == null or mix <= 0.0:
			continue
		var at: float = _tense[id]
		player.pitch_scale = 1.0 + SPEED_UP * at
		for i in range(1, layers.stream_count):
			layers.set_sync_stream_volume(i, _db(layer_level(i, at)))


func _db(share: float) -> float:
	return linear_to_db(maxf(share, 0.0001))


static func danger_at(health: float) -> float:
	return 1.0 - 4.0 * health if health > 0.0 and health < 0.25 else 0.0


static func beat_bpm(danger: float) -> float:
	return lerpf(78.0, 162.0, danger)


func _set_danger(danger: float) -> void:
	if danger <= 0.0:
		if _danger > 0.0:
			_heart.stop()
		_beat_phase = 0.0
	elif _danger <= 0.0:
		_beat_phase = 1.0
	_danger = danger
	_heart.volume_db = lerpf(-13.0, -2.0, danger) if danger > 0.0 else SILENT_DB


static func heartbeat() -> AudioStreamWAV:
	# Two damped pulses with a soft upper harmonic for small phone speakers.
	# The 320 ms sample finishes before even the fastest beat repeats.
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(2 * int(0.32 * clip.mix_rate))
	for i in int(pcm.size() / 2):
		var t := float(i) / clip.mix_rate
		var second := t >= 0.156
		if second:
			t -= 0.156
		var hz := 82.0 if second else 64.0
		var angle := TAU * (hz * t + 0.7 * (1.0 - exp(-52.0 * t)))
		var env := smoothstep(0.0, 0.009, t) * exp(-25.0 * t)
		env *= 1.0 - smoothstep(0.105, 0.154, t)
		var tone := 0.72 * sin(angle) + 0.28 * sin(2.0 * angle)
		pcm.encode_s16(2 * i, roundi(tone * env * (21000 if second else 32000)))
	clip.data = pcm
	return clip
