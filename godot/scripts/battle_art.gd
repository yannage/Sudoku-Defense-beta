extends RefCounted
## Shared voxel silhouettes and timing. Visuals never advance the encounter
## or draw from the run's random stream.
const GOLD := Color("ffda74")
const CORE := Color("fff3b1")
const PETAL := Color("f39abd")
const BURST_GAP := 0.115
const FLOWER_END := 1.15

static func tier(run, tower: Dictionary) -> int:
	return clampi(int(tower.level) + int(run.family_levels[int(tower.number)]) - 1, 1, 5)

static func windup(tower: Dictionary, level: int) -> float:
	if (level == 1 and tower.attachments.is_empty()) or float(tower.cooldown) <= 0.0: return 0.0
	return 1.0 - smoothstep(0.0, 0.28, float(tower.cooldown))

# Accentuate an actual high-damage tower strike. No extra roll, hit or modifier.
static func heavy_hit(event: Dictionary) -> bool:
	var amount := float(event.get("amount", 0.0))
	return int(event.get("source_cell", -1)) >= 0 and amount >= 14.5 and amount >= minf(23.0, float(event.get("max_hp", 0.0)) * 0.14)

# Each upgrade opens a new pair of leaves or petals. Keep the face, number,
# module layers and colored cap visible, even on a five-module tower.
static func leaves(level: int, color: Color) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	if level < 2: return blocks
	for side in [-1,1]:
		blocks.append({"pos":Vector3(0.222*side,0,-0.042),"size":Vector3(0.15,0.094,0.175),"color":Color("3c976f")})
		blocks.append({"pos":Vector3(0.313*side,0.071,-0.084),"size":Vector3(0.137,0.09,0.159),"color":Color("92d877")})
		if level >= 3:
			blocks.append({"pos":Vector3(0.209*side,0.128,-0.106),"size":Vector3(0.154,0.12,0.151),"color":color})
		if level >= 4:
			blocks.append({"pos":Vector3(0.131*side,0.181,-0.205),"size":Vector3(0.176,0.175,0.13),"color":color.lightened(0.21)})
		if level >= 5:
			blocks.append({"pos":Vector3(0.266*side,0.232,-0.16),"size":Vector3(0.089,0.128,0.107),"color":GOLD})
	if level >= 5:
		blocks.append({"pos":Vector3(0,0.277,-0.209),"size":Vector3(0.108,0.191,0.12),"color":CORE})
	return blocks

static func flowering(age: float, cell: int) -> float:
	if age < 0.0 or age >= FLOWER_END: return 0.0
	var t := age - Vector2(cell % 9 - 4, cell / 9 - 4).length() * 0.028
	return (smoothstep(0.0,0.14,t) + 0.1 * sin(clampf((t-0.1)/0.14,0.0,1.0) * PI)) * (1.0-smoothstep(0.61,0.98,t))

static func flower(color: Color) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = [
		{"pos":Vector3(0,0.145,0),"size":Vector3(0.066,0.29,0.066),"color":Color("72ca79")},
		{"pos":Vector3(0,0.31,0),"size":Vector3(0.139,0.149,0.139),"color":CORE}
	]
	var tint := color.lerp(PETAL,0.2).lightened(0.11)
	for axis in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]:
		blocks.append({"pos":axis * 0.148 + Vector3.UP * 0.276,"size":Vector3(0.159,0.108,0.159),"color":tint})
	return blocks

static func make_sprig(board, parent: Node3D, parts: Array[Dictionary]) -> Node3D:
	var sprig := Node3D.new()
	parent.add_child(sprig)
	for part in parts:
		var leaf: MeshInstance3D = board._box(sprig,part.pos,part.size,part.color,part.color in [CORE,GOLD])
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sprig

# One bounded particle pool shared with other combat effects. The distinct
# dimensions let a flying plate, golden spike and a spark read differently.
static func _shard(board, pos: Vector3, velocity: Vector3, size: Vector3, tone: Color, life: float) -> void:
	if board._particles.size() >= 220: return
	var shard: MeshInstance3D = board._box(board._fx_root,pos,size,tone,true)
	shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board._particles.append({"node":shard, "velocity":velocity, "life":life, "size":1.0, "shape":size})

static func shed_plate(board, pos: Vector3, yaw: float) -> void:
	if board.reduced_motion: return
	for sign_x in [-1,1]:
		var side := Vector3(sign_x,0,0).rotated(Vector3.UP,yaw)
		_shard(board,pos+Vector3.UP*0.26+side*0.23,side*0.82+Vector3.UP*0.75,Vector3(0.12,0.215,0.31),Color("d396bc"),0.49)
		_shard(board,pos+Vector3.UP*0.25+side*0.17,side*1.31+Vector3.UP*1.25,Vector3.ONE*0.078,CORE,0.32)

static func heavy_burst(board, pos: Vector3, tone: Color) -> void:
	for i in range(6):
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i * TAU / 6.0)
		_shard(board,pos+axis*0.1,axis*1.24+Vector3.UP*(0.58+0.54*(i%2)),Vector3(0.092,0.147,0.083),CORE if i%2 else tone,0.34)
	_shard(board,pos,Vector3.UP*0.48,Vector3.ONE*0.25,CORE,0.18)

static func crown_burst(board, pos: Vector3) -> void:
	for i in range(8):
		var axis := Vector3.FORWARD.rotated(Vector3.UP,i * TAU / 8.0)
		_shard(board,pos+axis*0.23,axis*1.75+Vector3.UP*(0.86+0.5*(i%2)),Vector3(0.105,0.23,0.115),GOLD if i%2 else CORE,0.68)
