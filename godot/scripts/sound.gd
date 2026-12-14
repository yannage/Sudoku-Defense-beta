class_name DefenseSound
extends Node
## Original, softly mixed garden-tech sounds. No external music or audio middleware.
## Use play_event() for one-shots, sync_wild() for the real-time score.

const WildScore = preload("res://scripts/wild_score.gd")
const AUDIO_ROOT: String = "res://assets/audio/"
const VOICE_COUNT: int = 14
const SHOT_INTERVAL: float = 0.075
const KILL_INTERVAL: float = 0.055
const CLIPS: Array[String] = ["click", "plant", "illegal", "shot", "electric", "frost", "blast", "kill", "leak", "phase", "loot", "equip", "upgrade", "chest", "chest_rare", "victory", "error", "garden_loop"]

const SLOT_GAINS := {"pull":-4.0, "tick":-12.0, "stop1":-5.0, "stop2":-4.5, "stop3":-4.0,
	"mixed":-5.5, "pair":-5.5, "coins":-3.0, "bloom":-4.0, "jackpot":-3.0}
# A ratchet, the lever spring winding up and three catches tuned to D, A, D.
# The prize phrases answer them in the garden score's pentatonic scale.
const SLOT_RATE := 16000
const SLOT_PHRASES := {
	# Each row gives the onset in 32nd notes at 120 BPM, MIDI note, then gain.
	"mixed":[[0,76,0.16],[2,74,0.13]],
	"pair":[[0,69,0.18],[2,74,0.18],[4,78,0.16]],
	"coins":[[0,81,0.17],[1,86,0.14],[2,81,0.14],[3,86,0.13],[5,88,0.14],[7,93,0.12]],
	"bloom":[[0,62,0.19],[1,66,0.14],[2,69,0.15],[4,74,0.17],[6,78,0.15],[8,81,0.14]],
	"jackpot":[[0,62,0.22],[0,69,0.14],[1,74,0.16],[2,78,0.14],[3,81,0.14],[5,83,0.14],
		[7,81,0.13],[9,62,0.18],[9,74,0.11],[9,78,0.10],[9,86,0.14],[11,93,0.08]]
}

var muted: bool = false
var music_enabled: bool = true
var master_volume: float = 0.85
var music_volume: float = 1.0
var effects_volume: float = 1.0
var _clips: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _score: WildScore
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
var _last_warning := -100.0
var _last_cast := -100.0
var _last_leak := -100.0

var _slot_phrase := ""
var _slot_step := 0
var _slot_elapsed := 0.0

func _ready() -> void:
	set_process(false)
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
		_score = WildScore.new()
		_score.name = "WildGrowthScore"
		add_child(_score)
		_update_music()

func sync_wild(run, dt: float, paused: bool = false) -> void:
	if _score == null: return
	var clock := _music.get_playback_position() if _music.playing and not _music.stream_paused else -1.0
	_score.sync(run, dt, paused, clock)

func click() -> void:
	_begin_interaction()
	_play("click", -9.0)

func chest_reveal(tier: int) -> void:
	_begin_interaction()
	_play("chest_rare" if tier >= 2 else "chest",-3.0,0.92 + 0.07*clampi(tier,0,4))
	if tier == 4: _play("loot",-8.0,1.35)

# Reel cues follow the animation. Each payout plays a single short phrase.
func slot_cue(cue: String) -> void:
	if not SLOT_GAINS.has(cue): return
	if not _has_interaction: _begin_interaction()
	if muted or _headless or master_volume * effects_volume <= 0.0: return
	if cue == "pull": set_process(false)
	if SLOT_PHRASES.has(cue):
		# A single mallet sample pitched by the mixer keeps the first jackpot
		# as responsive as a fragment. A new pull cuts off future notes.
		if not _clips.has("slot_bell"): _clips.slot_bell = _slot_sample("bell")
		_slot_phrase = cue
		_slot_elapsed = 0.0
		_slot_step = 0
		set_process(true)
		_process(0.0)
		return
	var key := "slot_" + cue
	if not _clips.has(key): _clips[key] = _slot_sample(cue)
	_play(key, SLOT_GAINS[cue], 1.0, cue != "tick")

func _process(delta: float) -> void:
	if _slot_phrase.is_empty(): return
	var phrase: Array = SLOT_PHRASES[_slot_phrase]
	_slot_elapsed += delta
	while _slot_step < phrase.size():
		var note: Array = phrase[_slot_step]
		var age: float = _slot_elapsed - note[0]*0.0625
		if age < 0: return
		_slot_step += 1
		if age > 0.08: continue # Avoid stacking missed notes after a frame hitch.
		var pitch := pow(2.0,(note[1]-74)/12.0)
		_play("slot_bell", SLOT_GAINS[_slot_phrase]+linear_to_db(note[2]), pitch)
	set_process(false)

func set_muted(value: bool) -> void:
	muted = value
	if not _initialized:
		setup()
	if _headless:
		return
	if muted: set_process(false)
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
	if master_volume * effects_volume <= 0.0: set_process(false)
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
		if _score != null: _score.set_mix(0.0 if silent else level)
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
		"boss_warn":
			# One distinctive warning per ability, ahead of the visual attack.
			if now-_last_warning < 0.18: return
			_last_warning = now
			var cue: String = str(event.get("ability",""))
			var tone: float = {"dig":0.75, "spores":1.25, "armor":0.89, "vine":1.0}.get(cue, 1.0)
			if not _clips.has("warning"): _clips.warning = _garden_cue("warning")
			_play("warning", -5.0, tone)
		"boss_cast":
			if now-_last_cast < 0.18: return
			_last_cast = now
			match event.get("ability",""):
				"dig": _play("blast",-3.0,0.52)
				"spores": _play("plant",-4.0,1.25)
				"armor": _play("crack",-8.0,0.64)
				"vine": _play("equip",-4.0,0.64)
		"spawn":
			if event.get("kind") == "boss": _play("blast",-7.0,0.58)
		"plant", "seed":
			_begin_interaction()
			var number: int = int(event.get("number", 1))
			var pitch: float = pow(2.0, float([0, 2, 4, 7, 9][posmod(number - 1, 5)]) / 24.0)
			_play("illegal" if bool(event.get("illegal", false)) else "plant", -3.0, pitch)
		"shot":
			if now - _last_shot < SHOT_INTERVAL or now - _last_bloom < 0.13 or now - _last_warning < 0.15:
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
			if now-_last_leak < 0.085: return
			_last_leak = now
			_play("leak", -4.0)
		"phase":
			var phase: String = str(event.get("phase", event.get("text", ""))).to_lower()
			if phase == "battle": _begin_interaction()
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

static func _slot_sample(cue: String) -> AudioStreamWAV:
	var pull := cue == "pull"
	var hz: float = {"stop1":293.66,"stop2":440.0,"stop3":587.33}.get(cue,0.0)
	var length: float = {"tick":0.041,"pull":0.46,"bell":0.43}.get(cue,0.24)
	var size := roundi(length*SLOT_RATE)
	var pcm := PackedByteArray()
	pcm.resize(size*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 719
	for i in size:
		var t := float(i)/SLOT_RATE
		var value := 0.0
		if cue == "bell":
			var p := TAU*587.33*t
			value = (0.78*sin(p) + 0.25*sin(p*2.005) + 0.14*sin(p*3.98)*exp(-24*t))*exp(-11*t)
		elif cue == "tick":
			value = (0.14*rng.randf_range(-1.0,1.0) + 0.17*sin(TAU*1730*t) + 0.09*sin(TAU*810*t))*exp(-137*t)
		else:
			var noise := rng.randf_range(-1.0,1.0)
			var age := t-0.051 if pull and t >= 0.051 else t
			var p := TAU*(112.0*age + 1.6*(1.0-exp(-84*age)))
			value = (0.31*sin(p)+0.13*sin(2.04*p))*exp(-32*age) + 0.26*noise*exp(-145*age)
			if pull:
				var wind := TAU*(84*t+230*t*t)
				value += (0.06*sin(wind)+0.03*sin(wind*3)+0.046*noise)*sin(PI*t/0.46)
			elif t >= 0.014:
				var bell := TAU*hz*(t-0.014)
				value += (0.20*sin(bell)+0.07*sin(2*bell))*exp(-14*(t-0.014))
		value *= smoothstep(0.0,0.001,t)*smoothstep(0.0,0.01,length-t)
		pcm.encode_s16(i*2,roundi(32767.0*clampf(value,-0.99,0.99)))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = SLOT_RATE
	sample.data = pcm
	return sample

# A low wooden knock and rising plucked fifth for roots, a downward glass
# sweep for a jump, short brittle overtones for shield shards and a four-note
# cadence for a complete grid. Sound generation never advances the run RNG.
static func _garden_cue(cue: String) -> AudioStreamWAV:
	const RATE := 16000
	var length: float = {"bloom":0.62,"jump":0.22,"crack":0.14,"solved":0.84,"warning":0.25}[cue]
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
			"warning":
				# Two short horn calls. A different contour from the sliding blink.
				var age := t if t < 0.11 else t-0.11
				var phase := TAU*age*(293.66 if t < 0.11 else 440.0)
				value = (0.25*sin(phase)+0.15*sin(2.0*phase)+0.07*sin(3.0*phase))
				value *= smoothstep(0.0,0.008,age)*smoothstep(0.0,0.045,0.11-age)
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
