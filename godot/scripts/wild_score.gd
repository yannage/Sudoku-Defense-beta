extends Node
## Original counterpoint to garden_loop. Its 8 s A / D / G phrase is our clock.
## All rhythms use wall time, even at 8x cleanup. Only audible notes are started.
## Music has a separate voice pool so a busy wave cannot steal a warning sound.

const LEADS := ["flute", "marimba", "lute", "glass", "choir"]
# The garden answers in a different voice every ten rounds. Numbers are MIDI
# notes indexed by eighth note. Each line leaves space for the base melody.
const THEMES := [
	{0:64, 3:69, 6:71, 9:69, 12:66, 15:64, 18:62, 22:59, 25:62, 28:64, 31:69},
	{0:57, 2:64, 5:69, 7:61, 10:62, 11:66, 14:69, 17:57, 20:62, 22:55, 24:59, 27:67, 30:64},
	{0:69, 3:64, 5:61, 7:59, 9:57, 11:62, 14:66, 18:69, 21:67, 24:62, 27:59, 29:57},
	{0:76, 5:71, 8:73, 11:69, 15:74, 19:78, 22:71, 26:67, 29:74},
	{0:57, 4:61, 7:64, 10:66, 14:69, 18:66, 22:67, 26:62, 29:59},
]
const ROOTS := [[45,38,43], [42,47,40], [45,38,43], [49,47,43]]
const MOTIFS := [[57,64,69,73], [62,66,69,74], [55,62,67,71]]
const LENGTHS := {"flute":0.86,"marimba":0.34,"lute":0.65,"glass":1.2,"choir":1.1,
	"bass":0.48,"kick":0.24,"brush":0.12,"rim":0.16}
const RATE := 12000

var _players: Array[AudioStreamPlayer] = []
var _samples := {}
var _warmed_lead := ""
var _mix := 0.0
var _last_tick := -1
var _phrase := 0
var _pressure := 0.0
var _phase := ""
var _cadence := -1.0
var _note_index := 0
var _volume := 1.0

func _ready() -> void:
	for i in 12:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)

func set_mix(level: float) -> void:
	_mix = level
	for player in _players:
		if level <= 0.0: player.stop()
		elif player.playing: player.volume_linear = float(player.get_meta("gain", 1.0))*level

func sync(run, dt: float, paused: bool, clock: float) -> void:
	var biome := clampi((int(run.round_no)-1)/10, 0, 4)
	var lead: String = LEADS[biome]
	# Build just the current instruments, in small slices outside startup.
	if _warmed_lead != lead:
		_warmed_lead = lead
		for key in [lead,"bass","kick","brush","rim","marimba","glass"]:
			if not _samples.has(key):
				_render_slice(key)
				_warmed_lead = ""
				break
	var fighting: bool = run.phase == "battle"
	var finished: bool = run.phase in ["loot","won"]
	var changed: bool = _phase != run.phase
	var silent := _mix <= 0.0 or clock < 0.0
	if changed:
		_cadence = -1.0
		if _phase == "battle" and finished and not silent:
			_cadence = 0.0
			_note_index = 0
		_phase = run.phase
	if silent:
		_cadence = -1.0
		return
	var soften := paused and not finished
	_volume = move_toward(_volume, 0.35 if soften else 1.0, dt*2.5)
	var density := minf(1.0, run.enemies.size()/10.0) if fighting else 0.0
	var surge: bool = fighting and run.overgrowth
	var intensity := 1.0 if surge else (0.28+0.72*density if fighting else 0.0)
	_pressure = move_toward(_pressure, intensity, dt*2.7)
	if changed and surge:
		_play("kick", 57, 0.31)
		_play("bass", 45, 0.29)
		_play("marimba", 69, 0.23)
	# Ascending A6/9 flourish for securing a wave. Let the tails ring through
	# the results overlay, then leave room for chest and workshop cues.
	if _cadence >= 0.0:
		if _note_index < 5 and _cadence >= _note_index*0.104:
			if _note_index == 0: _play("bass", 45, 0.26)
			_play("glass", [57,64,69,71,78 if run.wave_damage == 0 else 76][_note_index], 0.21)
			_note_index += 1
		_cadence += dt
		if _cadence < 1.4: return
		_cadence = -1.0
	# Rejoin the exact current sixteenth after a slow frame or resume. Never
	# replay a backlog of drum strikes after a hitch.
	var tick := floori(clock*8.0) % 64
	if tick == _last_tick: return
	if tick < _last_tick: _phrase = (_phrase+1)%4
	_last_tick = tick
	var part := 0 if tick < 20 else (1 if tick < 42 else 2)
	var eighth := tick/2
	var theme: Dictionary = THEMES[biome]
	var root: int = ROOTS[_phrase][part]
	if tick % 2 == 0 and theme.has(eighth):
		# A sparser answer every fourth bar keeps longer solves quieter.
		if fighting or _phrase%2 == 0 or eighth%3 != 0:
			_play(lead, int(theme[eighth]), (0.15 if lead != "glass" else 0.115)+0.04*_pressure)
	if tick in [0,20,42,58]:
		_play("bass", root if tick < 58 else 45, 0.12+0.10*_pressure)
	if not fighting: return
	var beat := tick%16
	if beat in [0,8] or (beat in [6,14] and _pressure > 0.54):
		_play("kick", 64, 0.13+0.16*_pressure)
	if beat in [4,12]:
		_play("rim", 64, 0.09+0.11*_pressure)
	if beat%4 == 2 or (surge and beat%4 == 3):
		_play("brush", 64, 0.09+0.10*_pressure)
	if beat in [6,10] and _pressure > 0.35:
		_play("bass", root+(7 if beat == 6 else 0), 0.17)
	if _pressure > 0.62 and (beat%4 == 2 or (surge and beat%4 == 1)):
		_play("marimba", MOTIFS[part][(beat/4+beat%2)%4], 0.135)

func _play(key: String, note: int, gain: float) -> void:
	if not _samples.has(key): return
	for player in _players:
		if player.playing: continue
		player.stream = _samples[key]
		player.pitch_scale = pow(2.0, (note-(45 if key == "bass" else 64))/12.0)
		player.set_meta("gain", gain*_volume)
		player.volume_linear = gain*_volume*_mix
		player.play()
		break

# Single-note sampler. Bound synthesis work to 1,536 samples per frame and
# keep the playback pool separate from the simulation and its random stream.
var _key := ""
var _data := PackedByteArray()
var _cursor := 0
var _rng := RandomNumberGenerator.new()
var _last_noise := 0.0

func _render_slice(key: String) -> void:
	var length: float = LENGTHS[key]
	var count := roundi(length*RATE)
	if _key != key:
		_key = key
		_rng.seed = 724
		_last_noise = 0.0
		_cursor = 0
		_data.resize(2*count)
	var end := mini(count, _cursor+1536)
	for i in range(_cursor, end):
		var t := float(i)/RATE
		var p := TAU*329.62756*t
		var x := 0.0
		match key:
			"flute":
				p += 0.16*sin(TAU*5.0*t)
				x = (0.49*sin(p)+0.10*sin(2*p)+0.04*sin(3*p))*smoothstep(0.0,0.05,t)*exp(-3.6*t)
			"marimba":
				x = (0.58*sin(p)+0.20*sin(3.99*p)*exp(-39*t))*exp(-12*t)
			"lute":
				x = (0.41*sin(p)+0.19*sin(2.003*p)+0.11*sin(3*p)*exp(-6*t))*exp(-5.8*t)
			"glass":
				x = (0.34*sin(p)+0.21*sin(2.002*p)+0.12*sin(2.98*p)*exp(-6*t))*exp(-2.6*t)
			"choir":
				x = (0.23*sin(p*0.997)+0.23*sin(p*1.003)+0.09*sin(2*p)+0.08*sin(3*p))*smoothstep(0.0,0.13,t)*exp(-2.0*t)
			"bass":
				p = TAU*110.0*t
				x = (0.49*sin(p)+0.17*sin(2*p)+0.04*sin(3*p))*exp(-7.0*t)
			"kick":
				p = TAU*(62.0*t+2.5*(1.0-exp(-54*t)))
				x = (0.68*sin(p)+0.16*sin(2*p))*exp(-18*t)
			"brush","rim":
				var noise := _rng.randf_range(-1.0,1.0)
				x = 0.31*(noise-_last_noise)*exp(-37*t)
				_last_noise = noise
				if key == "rim": x += 0.38*sin(p*0.66)*exp(-24*t)
		x *= smoothstep(0.0,0.003,t)*smoothstep(0.0,0.045,length-t)
		_data.encode_s16(i*2, roundi(32767.0*x))
	_cursor = end
	if end == count:
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = RATE
		sample.data = _data
		_samples[key] = sample
		_data = PackedByteArray()
		_key = ""
