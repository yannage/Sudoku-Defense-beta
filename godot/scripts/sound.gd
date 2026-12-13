class_name DefenseSound
extends Node
## Original, softly mixed garden-tech sounds. No external music or audio middleware.
## Add this node to the tree; play_event(), click() and set_muted() are the public API.

const AUDIO_ROOT: String = "res://assets/audio/"
const VOICE_COUNT: int = 14
const SHOT_INTERVAL: float = 0.075
const KILL_INTERVAL: float = 0.055
const CLIPS: Array[String] = ["click", "plant", "illegal", "shot", "electric", "frost", "blast", "kill", "leak", "phase", "loot", "equip", "upgrade", "chest", "chest_rare", "victory", "error", "garden_loop"]

var muted: bool = false
var music_enabled: bool = true
var master_volume: float = 0.85
var music_volume: float = 1.0
var effects_volume: float = 1.0
var _clips: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _initialized: bool = false
var _headless: bool = false
var _has_interaction: bool = false
var _voice_cursor: int = 0
var _last_shot: float = -100.0
var _last_kill: float = -100.0
var _last_hit: float = -100.0
var _last_jump := -100.0
var _last_crack := -100.0
var _last_solve := -100.0
var _last_bloom := -100.0

func _ready() -> void:
	setup()

func setup() -> void:
	if _initialized:
		return
	_initialized = true
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		return
	for clip_name: String in CLIPS:
		var path: String = AUDIO_ROOT + clip_name + ".wav"
		if ResourceLoader.exists(path):
			_clips[clip_name] = load(path)
	# Synthesize short original one-shots once. Playback uses the same voice
	# pool and device volume settings as the existing sounds.
	for cue: String in ["bloom","jump","crack","solved"]:
		_clips[cue] = _garden_cue(cue)
	for i: int in VOICE_COUNT:
		var voice := AudioStreamPlayer.new()
		voice.name = "EffectVoice%02d" % i
		add_child(voice)
		_voices.append(voice)
	_music = AudioStreamPlayer.new()
	_music.name = "GardenAmbience"
	_music.volume_db = -18.0
	add_child(_music)
	if _clips.has("garden_loop"):
		var loop_stream: AudioStreamWAV = (_clips["garden_loop"] as AudioStreamWAV).duplicate() as AudioStreamWAV
		loop_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop_stream.loop_begin = 0
		loop_stream.loop_end = int(loop_stream.get_length() * float(loop_stream.mix_rate))
		_music.stream = loop_stream

func click() -> void:
	_begin_interaction()
	_play("click", -9.0)

func set_muted(value: bool) -> void:
	muted = value
	if not _initialized:
		setup()
	if _headless:
		return
	for voice: AudioStreamPlayer in _voices:
		if muted:
			voice.stop()
	_update_music()

func set_music_enabled(value: bool) -> void:
	music_enabled = value
	_update_music()

func set_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_update_mix()

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_update_music()

func set_effects_volume(value: float) -> void:
	effects_volume = clampf(value, 0.0, 1.0)
	_update_mix()

func _update_mix() -> void:
	for voice: AudioStreamPlayer in _voices:
		if master_volume * effects_volume <= 0.0:
			voice.stop()
		else:
			voice.volume_db = float(voice.get_meta("gain_db", -6.0)) + linear_to_db(master_volume * effects_volume)
	_update_music()

func _update_music() -> void:
	if is_instance_valid(_music):
		var level := master_volume * music_volume
		var silent := muted or not music_enabled or level <= 0.0
		_music.volume_db = -18.0 + linear_to_db(maxf(level, 0.0001))
		_music.stream_paused = silent
		if not silent and _has_interaction and _music.stream != null and not _music.playing:
			_music.play()

func play_event(event: Dictionary) -> void:
	if not _initialized:
		setup()
	if muted or _headless:
		return
	var event_type: String = str(event.get("type", ""))
	var now: float = Time.get_ticks_msec() * 0.001
	match event_type:
		"bloom":
			_last_bloom = now
			_play("bloom",-3.0)
		"grid_complete":
			_last_solve = now
			_play("solved",-4.0)
		"shield_break":
			if now - _last_crack < 0.085: return
			_last_crack = now
			_play("crack",-7.0)
		"blink":
			if now - _last_jump < 0.09: return
			_last_jump = now
			_play("jump",-6.0)
		"spawn":
			if event.get("kind") == "boss": _play("blast",-7.0,0.58)
		"plant", "seed":
			_begin_interaction()
			var number: int = int(event.get("number", 1))
			var pitch: float = pow(2.0, float([0, 2, 4, 7, 9][posmod(number - 1, 5)]) / 24.0)
			_play("illegal" if bool(event.get("illegal", false)) else "plant", -3.0, pitch)
		"shot":
			if now - _last_shot < SHOT_INTERVAL or now - _last_bloom < 0.13:
				return
			_last_shot = now
			var kind: String = str(event.get("kind", ""))
			var clip_name: String = kind if kind in ["electric", "frost", "blast"] else "shot"
			_play(clip_name, -10.0, 0.94 + float(posmod(int(event.get("cell", 0)), 5)) * 0.035, false)
		"kill":
			if event.get("kind") == "boss":
				_play("chest_rare",-6.0,0.82)
				_play("blast",-6.0,0.75)
				return
			if now - _last_kill < KILL_INTERVAL:
				return
			_last_kill = now
			_play("kill", -7.5, 0.96 + float(posmod(int(event.get("cell", 0)), 4)) * 0.05, false)
		"hit":
			# Shot + crystal collect carry combat; hit spam deliberately stays quiet.
			if str(event.get("kind", "")) == "blast" and now - _last_hit > 0.22:
				_last_hit = now
				_play("blast", -12.0, 0.9, false)
		"leak":
			_play("leak", -4.0)
		"phase":
			var phase: String = str(event.get("phase", event.get("text", ""))).to_lower()
			if phase == "prep" and now - _last_solve < 0.65: return
			_play("victory" if phase == "won" else "loot" if phase == "loot" else "phase", -4.5)
		"loot", "chest_drop", "chestDrop":
			_play("loot", -7.0)
		"chest_open", "chestOpen":
			_begin_interaction()
			var rarity: String = str(event.get("rarity", "common"))
			_play("chest_rare" if rarity in ["rare", "epic", "legendary"] else "chest", -2.0)
		"upgrade":
			_begin_interaction()
			_play("upgrade", -4.0)
		"equip", "unequip":
			_begin_interaction()
			_play("equip", -3.0)
		"item_used", "itemUsed", "consumable":
			_begin_interaction()
			_play("upgrade", -5.0, 1.12)
		"error", "invalid":
			_play("error", -6.0)
		"win", "won":
			_play("victory", -2.5)

func _begin_interaction() -> void:
	if not _initialized:
		setup()
	_has_interaction = true
	if not _headless: _update_music()

func _play(clip_name: String, gain_db: float = -6.0, pitch: float = 1.0, important: bool = true) -> void:
	if muted or master_volume * effects_volume <= 0.0 or _headless or not _clips.has(clip_name) or _voices.is_empty():
		return
	var chosen: AudioStreamPlayer = null
	for offset: int in _voices.size():
		var candidate: AudioStreamPlayer = _voices[(_voice_cursor + offset) % _voices.size()]
		if not candidate.playing:
			chosen = candidate
			_voice_cursor = (_voice_cursor + offset + 1) % _voices.size()
			break
	if chosen == null:
		if not important:
			return
		chosen = _voices[_voice_cursor]
		_voice_cursor = (_voice_cursor + 1) % _voices.size()
	chosen.stop()
	chosen.stream = _clips[clip_name] as AudioStream
	chosen.set_meta("gain_db", gain_db)
	chosen.volume_db = gain_db + linear_to_db(master_volume * effects_volume)
	chosen.pitch_scale = pitch
	chosen.play()

# A low wooden knock and rising plucked fifth for roots, a downward glass
# sweep for a jump, short brittle overtones for shield shards and a four-note
# cadence for a complete grid. Sound generation never advances the run RNG.
static func _garden_cue(cue: String) -> AudioStreamWAV:
	const RATE := 16000
	var length: float = {"bloom":0.62,"jump":0.22,"crack":0.14,"solved":0.84}[cue]
	var data := PackedByteArray()
	var size := roundi(length*RATE)
	data.resize(size*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 719
	var notes := PackedFloat32Array([392.0,493.88,587.33,783.99])
	for i in range(size):
		var t := float(i)/RATE
		var value := 0.0
		match cue:
			"bloom":
				var phase := TAU*(82.0*t+4.1*(1.0-exp(-36.0*t)))
				value = (0.61*sin(phase)+0.19*sin(phase*2.01))*exp(-8.5*t)
				value += 0.12*rng.randf_range(-1.0,1.0)*exp(-40.0*t)
				for j in range(2):
					var age := t-0.047-j*0.064
					if age > 0:
						var hz := 392.0 if j == 0 else 587.33
						value += 0.22*sin(TAU*hz*age)*smoothstep(0.0,0.009,age)*exp(-9.0*age)
			"jump":
				value = (0.34*sin(TAU*t*(1280.0-2310.0*t))+0.12*sin(TAU*t*(650.0-930.0*t)))*exp(-10.0*t)
			"crack":
				value = 0.53*rng.randf_range(-1.0,1.0)*exp(-93.0*t)
				value += (0.34*sin(TAU*1740.0*t)+0.21*sin(TAU*2851.0*t))*exp(-27.0*t)
			"solved":
				for j in range(notes.size()):
					var age := t-0.076*j
					if age < 0.0: break
					var phase := TAU*age*notes[j]
					value += (0.30*sin(phase)+0.08*sin(2.01*phase))*smoothstep(0.0,0.009,age)*exp(-5.4*age)
		value *= smoothstep(0.0,0.002,t)*smoothstep(0.0,0.035,length-t)
		data.encode_s16(i*2,roundi(32767.0*clampf(value,-0.99,0.99)))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	sample.data = data
	return sample
