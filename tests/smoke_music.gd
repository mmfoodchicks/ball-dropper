extends RefCounted
## The music (src/autoload/music.gd): its files fit together, and tension
## glides through the layers without a jump. And the heroes' shot sounds.

const BalanceS := preload("res://src/balance.gd")
const MusicS := preload("res://src/autoload/music.gd")
## As sfx.gd has them (it needs its autoloads, which are not up here).
const SHOT_PATH := "res://assets/audio/shot_%s_%d.wav"
const SHOT_TAKES := 4
const DT := 1.0 / 60.0
## A loop may never be further than this from its layers (seconds).
const LOCKED := 0.0001

var _check: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_check = report
	_files()
	_curve()
	_glide()
	_heartbeat()
	_shots()


func _files() -> void:
	for id: String in MusicS.LOOPS:
		var stream := MusicS.stream_of(id)
		_check.call(stream != null, "%s has music" % id)
		var layers := stream as AudioStreamSynchronized
		_check.call((layers != null) == (id in ["fight", "boss"]), "%s: layers in fights only" % id)
		if layers == null:
			_check.call((stream as AudioStreamOggVorbis).loop, "%s goes round" % id)
			continue
		_check.call(layers.stream_count == MusicS.LAYERS, "%s has all its layers" % id)
		var length := layers.get_sync_stream(0).get_length()
		for i in layers.stream_count:
			var part := layers.get_sync_stream(i) as AudioStreamOggVorbis
			_check.call(absf(part.get_length() - length) < LOCKED, "%s %d is as long" % [id, i])
			_check.call(part.loop, "%s %d goes round" % [id, i])
			var db := layers.get_sync_stream_volume(i)
			_check.call(db == 0.0 if i == 0 else db <= -60.0, "%s %d starts right" % [id, i])


func _curve() -> void:
	_check.call(MusicS.tension_at(1.0) == 0.0, "full health is at ease")
	_check.call(MusicS.tension_at(0.6) == 0.0, "so is 60%")
	_check.call(MusicS.tension_at(0.2) == 1.0, "20% is the peak")
	_check.call(MusicS.tension_at(0.0) == 1.0, "and nothing goes past it")
	var before := [1.0, 0.0, 0.0]
	for step in 101:
		var tension := MusicS.tension_at(1.0 - step / 100.0)
		for i in MusicS.LAYERS:
			var now := MusicS.layer_level(i, tension)
			_check.call(now >= before[i] and now <= 1.0, "layer %d only grows as health falls" % i)
			_check.call(i == 0 or now - before[i] < 0.1, "layer %d has no step in it" % i)
			before[i] = now
	_check.call(before == [1.0, 1.0, 1.0], "at the end all of them play")
	var half := MusicS.tension_at(0.5)
	_check.call(is_equal_approx(MusicS.layer_level(1, half), 0.5), "half health: layer 2 half in")
	_check.call(MusicS.layer_level(2, half) == 0.0, "and layer 3 not yet")


func _glide() -> void:
	var music := MusicS.new()
	music._ready()
	for id: String in MusicS.LOOPS:
		music._players[id].stream = MusicS.stream_of(id)
	music.play("fight", 1.0)
	_check.call(music.tension == 1.0, "a fight entered nearly dead starts tense")
	music.play("fight", 0.0)
	_run(music, MusicS.FADE)
	_check.call(music._mix["fight"] == 1.0 and music._mix["calm"] == 0.0, "the loops have swapped")
	_run(music, MusicS.FALL)
	_check.call(music.tension == 0.0, "then it eases off")
	# Down and up again and again, as a fight goes: never a jump.
	var last := 0.0
	var biggest := 0.0
	for i in 1200:
		music.play("fight", 1.0 if (i / 90) % 2 == 0 else 0.3)
		music.step(DT)
		biggest = maxf(biggest, absf(music.tension - last))
		last = music.tension
	_check.call(biggest <= DT / MusicS.RISE + 0.0001, "tension glides (%.4f)" % biggest)
	# From the fight into the boss: no jump either, and the fight fades out.
	music.play("boss", 0.5)
	music.step(DT)
	_check.call(music.playing == "boss" and music._mix["fight"] > 0.9, "the fight fades, no cut")
	_run(music, MusicS.FADE)
	_check.call(music._mix["boss"] == 1.0 and music._mix["fight"] == 0.0, "the boss's music is in")
	# A wave won nearly dead: the tense fight fades into the Sieve as it is.
	music.play("fight", 1.0)
	_run(music, MusicS.RISE)
	var tense := _sound(music, "fight")
	_check.call(tense[0] > 1.05 and tense[1] > -0.1 and tense[2] > -0.1, "all of it plays")
	music.play("sieve", 0.0)
	for i in 30:
		music.step(DT)
		_check.call(_sound(music, "fight") == tense, "leaving, it keeps its layers and tempo")
	_check.call(_sound(music, "sieve")[0] == 1.0, "the Sieve's is at its own tempo")
	# Straight back, before it is gone: it goes on from there.
	music.play("fight", 0.0)
	music.step(DT)
	_check.call(music.tension > 0.98, "back in time, it eases off from where it was")
	music.free()


func _sound(music, id: String) -> Array:
	## A loop's tempo, and its layers' levels.
	var player: AudioStreamPlayer = music._players[id]
	var layers := player.stream as AudioStreamSynchronized
	if layers == null:
		return [player.pitch_scale]
	return [player.pitch_scale, layers.get_sync_stream_volume(1), layers.get_sync_stream_volume(2)]


func _shots() -> void:
	var heard := {}
	for hero: String in BalanceS.CHARACTERS:
		for take in range(1, SHOT_TAKES + 1):
			var path := SHOT_PATH % [hero, take]
			var shot: AudioStreamWAV = load(path) if ResourceLoader.exists(path) else null
			_check.call(shot != null, "%s has shot sound %d" % [hero, take])
			if shot == null:
				continue
			_check.call(shot.get_length() < 0.35, "%s %d is short" % [hero, take])
			_check.call(shot.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s %d ends" % [hero, take])
			heard[hash(shot.data)] = true
	var all := BalanceS.CHARACTERS.size() * SHOT_TAKES
	_check.call(heard.size() == all, "no two shot sounds are the same (%d)" % heard.size())


func _run(music, secs: float) -> void:
	for i in int(ceil(secs / DT)) + 1:
		music.step(DT)


func _heartbeat() -> void:
	var music := MusicS.new()
	music._ready()
	var clip := MusicS.heartbeat()
	_check.call(clip.get_length() > 0.30 and clip.get_length() < 60.0 / 162.0, "pulse fits")
	var level := -80.0
	var tempo := 0.0
	for hp in range(24, 0, -1):
		var amount := MusicS.danger_at(hp / 100.0)
		music._set_danger(amount)
		_check.call(music._heart.volume_db > level, "heartbeat gets louder at %d" % hp)
		_check.call(MusicS.beat_bpm(amount) > tempo, "heartbeat speeds up at %d" % hp)
		tempo = MusicS.beat_bpm(amount)
		level = music._heart.volume_db
	for hp in [0.25, 0.251, 0.7, 1.0, 0.0, -0.1]:
		music._set_danger(MusicS.danger_at(hp))
		_check.call(music._danger == 0.0 and music._beat_phase == 0.0, "pulse off at %s" % hp)
	music.free()
