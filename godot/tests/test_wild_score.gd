extends SceneTree
## Exercise real AudioStreamPlayers with the dummy audio driver. No game saves.
const Sound = preload("res://scripts/sound.gd")
const Score = preload("res://scripts/wild_score.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func exercise() -> void:
	var sound = Sound.new()
	root.add_child(sound)
	if sound._headless:
		# Headless mode skips audio initialization. Supply a local substitute for
		# the clock without requiring a display or generation of imported WAVs.
		sound._headless = false
		sound._score = Score.new()
		sound.add_child(sound._score)
		sound._music = AudioStreamPlayer.new()
		sound.add_child(sound._music)
		var stream := AudioStreamWAV.new()
		var bytes := PackedByteArray()
		bytes.resize(64000)
		stream.data = bytes
		stream.mix_rate = 8000
		sound._music.stream = stream
		var voice := AudioStreamPlayer.new()
		sound.add_child(voice)
		sound._voices.append(voice)
	var run := {"phase":"solve", "round_no":1, "wave_damage":0, "enemies":[], "overgrowth":false}
	var score = sound._score
	for biome in 5:
		run.round_no = 1+biome*10
		for i in 60: sound.sync_wild(run, 0.016)
		check(score._samples.has(Score.LEADS[biome]), "Instrument ready at round %d" % run.round_no)
		check(score._samples[Score.LEADS[biome]].get_length()>0.0, "Instrument has audio data")
	check(score._samples.size() == Score.LENGTHS.size(), "All instruments generated")
	check(not sound._music.playing, "No playback before an interaction")
	sound.click()
	sound.sync_wild(run, 0.016)
	check(sound._music.playing, "Base loop starts with input")
	check(score._players.any(func(v): return v.playing), "Music pool responds to the garden loop")
	sound.set_effects_volume(0.0)
	check(score._players.any(func(v): return v.playing), "Muting effects preserves music")
	sound.set_volume(0.6)
	sound.set_music_volume(0.5)
	for v in score._players:
		if v.playing:
			check(is_equal_approx(v.volume_linear, 0.30*v.get_meta("gain")), "Playing notes follow both sliders")
	run.phase = "battle"
	score.sync(run, 1.0, false, 0.25)
	var quiet: float = score._pressure
	run.enemies.resize(9)
	score.sync(run, 1.0, false, 0.5)
	check(score._pressure > quiet, "Larger groups increase musical pressure")
	run.overgrowth = true
	run.enemies.clear()
	score.sync(run, 1.0, false, 0.75)
	check(score._pressure == 1.0, "Overgrowth retains its beat until the last enemy")
	score.sync(run, 1.0, true, 1.0)
	check(score._volume < 0.5, "Workshop softens combat music")
	run.phase = "loot"
	score.sync(run, 0.12, true, 1.25)
	check(score._cadence > 0.0, "Wave clear triggers a musical cadence")
	sound.set_music_enabled(false)
	check(not score._players.any(func(v): return v.playing), "Music off silences notes immediately")
	sound.set_effects_volume(1.0)
	sound.play_event({"type":"boss_warn","ability":"dig"})
	check(sound._voices.any(func(v): return v.playing and v.stream == sound._clips.warning), "Warning survives disabled music")
	sound.set_muted(true)
	sound.set_music_enabled(true)
	sound.sync_wild(run, 0.25)
	check(score._mix == 0.0 and not sound._voices.any(func(v): return v.playing), "Global mute covers music and boss effects")
	sound.set_muted(false)
	sound.sync_wild(run, 0.25)
	check(score._cadence < 0.0 and score._mix > 0.0, "Resuming does not replay an old flourish")
	sound.set_muted(true)
	for player in score._players + sound._voices + [sound._music]:
		player.stop()
		player.stream = null
	sound._clips.clear()
	score._samples.clear()
	await create_timer(0.25).timeout
	sound.queue_free()
	await process_frame
	print("WILD_SCORE_PASS %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)
