extends RefCounted
## A set of floating satellite gardens. All coordinates are in board space.
## Keep gameplay, reward generation, and even the effects RNG independent.

enum { MEADOW, SPORES, AUTUMN, CRYSTAL, SANCTUARY }
const SKY := [Color("091820"),Color("111629"),Color("1b151e"),Color("0a1226"),Color("091c20")]
const RIM := [Color("70c9d0"),Color("ce99fd"),Color("ffac6e"),Color("86b2ff"),Color("ffdb88")]
const MOSS := [Color("4b8766"),Color("416466"),Color("956244"),Color("45517b"),Color("42765c")]
const MOTES := [Color("f1ce7e"),Color("fda5cb"),Color("f48e55"),Color("86e2ff"),Color("ffe89b")]
const LEAF := Color("69a879")
const STEM := Color("386b54")
const STONE := Color("28414b")
const DUST_COUNT := 20

var chapter := -1
var pieces: Array[Dictionary] = []
var ledge_count := 0
var _stage := -1
var _tone := 1.0

static func chapter_at(round_no: int) -> int:
	return clampi((round_no - 1) / 10, MEADOW, SANCTUARY)

# A narrow portrait layout or expanded dock can leave no free space.
# Retain ledge flowers and lighting while keeping the HUD readable.
static func room_for_islands(area: Rect2, scale: float, span: float = 16.1) -> bool:
	return not area.has_area() or area.size.x >= scale * span

func refresh(round_no: int) -> bool:
	var new_chapter := chapter_at(round_no)
	var new_stage := (maxi(1,round_no)-1) % 10 / 2
	if chapter == new_chapter and _stage == new_stage: return false
	chapter = new_chapter
	_stage = new_stage
	pieces.clear()
	for side: int in [-1,1]:
		# New flowers appear along the island's outer ledge every two rounds.
		_tone = 0.94
		for i in range(_stage+1):
			var corner := Vector3(4.91*side,-0.18,(float(i)-2)*1.62*side)
			_block(corner,Vector3(0.32,0.22,0.44),MOSS[chapter])
			_block(corner+Vector3(0,0.16,0),Vector3(0.13,0.15,0.13),MOTES[chapter])
			_block(corner+Vector3(0,0.11,0.14),Vector3(0.17,0.08,0.12),LEAF)
	ledge_count = pieces.size()
	for side: int in [-1,1]:
		# Tall silhouettes outside the tile and camera picking footprint.
		_tone = 0.88
		var p := Vector3(7.03*side,-0.66,-side*1.84)
		_island(p,1.0)
		_landmark(p,side)
		# Smaller companion islets sit lower, with a dimmer palette for depth.
		_tone = 0.68
		var q := Vector3(7.02*side,-0.84,2.91*side)
		_island(q,0.58)
		_sapling(q,side)
	return true

func _block(pos: Vector3, size: Vector3, color: Color) -> void:
	pieces.append({"pos":pos,"size":size,"color":color.darkened(1.0-_tone)})

func _island(p: Vector3, s: float) -> void:
	var moss: Color = MOSS[chapter]
	# Overlapping shelves, a broken stone keel, and small hanging roots.
	_block(p+Vector3(0,-0.48,0)*s,Vector3(1.33,0.65,1.35)*s,STONE.darkened(0.16))
	_block(p+Vector3(-0.08,-0.92,0.14)*s,Vector3(0.78,0.54,0.69)*s,STONE.darkened(0.31))
	_block(p+Vector3(0.28,-0.61,-0.25)*s,Vector3(0.71,0.62,0.65)*s,STONE)
	_block(p+Vector3(0,-0.2,0)*s,Vector3(1.86,0.35,1.22)*s,STONE)
	_block(p+Vector3(0,-0.07,0)*s,Vector3(1.93,0.14,1.25)*s,moss)
	for end: float in [-1.0,1.0]:
		_block(p+Vector3(0.08,-0.23,0.77*end)*s,Vector3(1.16,0.42,0.34)*s,STONE)
		_block(p+Vector3(0.08,-0.05,0.795*end)*s,Vector3(1.17,0.15,0.34)*s,moss.lightened(0.04))
	for i in range(3):
		var vine := p+Vector3(-0.34+0.23*i,0,0.94)*s
		var h: float = [0.46,0.74,0.28][i]
		_block(vine+Vector3(0,-h*0.5,0)*s,Vector3(0.13,h,0.12)*s,STEM)
		_block(vine+Vector3(-0.048,-h,0.02)*s,Vector3(0.19,0.14,0.12)*s,LEAF)
	for i in range(4):
		var leaf := Vector3((0.11*i-0.24),0.11 if i%2 == 0 else 0.09,0.78 if i%2 == 0 else -0.81)
		_block(p+leaf*s,Vector3(0.13,0.09,0.15)*s,MOTES[chapter].darkened(0.12*i))
	for i in range(6):
		var offset := Vector3(-0.78 if i%2 else 0.8,0.07,float(i/2-1)*0.39)
		_block(p+offset*s,Vector3(0.16,0.13+0.06*(i%3),0.17)*s,moss.lightened(0.07+0.035*i))

func _landmark(p: Vector3, side: int) -> void:
	match chapter:
		MEADOW:
			_flower(p+Vector3(0.25*side,0,-0.33),1.0,Color("ffe5ae"))
			_flower(p+Vector3(-0.39*side,0,0.28),0.68,Color("f4827f"))
			_flower(p+Vector3(0.32*side,0,0.50),0.51,Color("e9aa61"))
		SPORES:
			_cap(p+Vector3(0.2*side,0,-0.23),1.0,Color("df6674"))
			_cap(p+Vector3(-0.46*side,0,0.28),0.58,Color("c079c9"))
			_cap(p+Vector3(0.24*side,0,0.55),0.39,Color("f19b70"))
		AUTUMN:
			_tree(p,1.0,Color("d76c40") if side < 0 else Color("e29440"))
		CRYSTAL:
			_crystal(p+Vector3(0,0,-0.18),1.15,Color("64b2db"))
			_crystal(p+Vector3(-0.43,0,0.24),0.71,Color("9487ef"))
			_crystal(p+Vector3(0.46,0,0.13),0.80,Color("6bdcda"))
			_crystal(p+Vector3(0.16,0,0.6),0.43,Color("ab98ee"))
		SANCTUARY:
			_arch(p,side)

func _sapling(p: Vector3, side: int) -> void:
	match chapter:
		MEADOW: _flower(p,0.76,Color("f69c85") if side > 0 else Color("ffdc79"))
		SPORES: _cap(p,0.71,Color("bd82dc"))
		AUTUMN: _tree(p,0.58,Color("eaaf58"))
		CRYSTAL:
			_crystal(p,0.8,Color("9387ef"))
			_crystal(p+Vector3(0.3,0,0.2),0.4,Color("96eff5"))
		SANCTUARY:
			_column(p,0.72)
			_flower(p+Vector3(0.24,0,0.28),0.44,Color("ffdc8a"))

func _flower(p: Vector3, s: float, tint: Color) -> void:
	_block(p+Vector3(0,0.43,0)*s,Vector3(0.12,0.86,0.12)*s,STEM)
	_block(p+Vector3(-0.21,0.27,-0.08)*s,Vector3(0.44,0.12,0.28)*s,LEAF)
	_block(p+Vector3(0.17,0.43,0.03)*s,Vector3(0.32,0.14,0.22)*s,LEAF.lightened(0.12))
	for delta: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		_block(p+(Vector3.UP*0.85+delta*0.27)*s,Vector3(0.30,0.2,0.30)*s,tint)
	_block(p+Vector3.UP*0.91*s,Vector3(0.31,0.26,0.31)*s,Color("f5bb59"))

func _cap(p: Vector3, s: float, tint: Color) -> void:
	_block(p+Vector3.UP*0.38*s,Vector3(0.32,0.76,0.32)*s,Color("e4b3a2"))
	_block(p+Vector3.UP*0.71*s,Vector3(1.0,0.13,1.0)*s,Color("ffd19d"))
	_block(p+Vector3.UP*0.88*s,Vector3(1.2,0.25,1.12)*s,tint.darkened(0.14))
	_block(p+Vector3.UP*1.09*s,Vector3(0.86,0.25,0.82)*s,tint)
	_block(p+Vector3.UP*1.22*s,Vector3(0.53,0.14,0.50)*s,tint.lightened(0.12))
	for spot: Vector3 in [Vector3(-0.12,1.29,0.09),Vector3(0.31,1.21,-0.19),Vector3(-0.32,1.21,-0.27),Vector3(0.15,1.08,0.41)]:
		_block(p+spot*s,Vector3(0.15,0.10,0.14)*s,Color("fff2ce"))

func _tree(p: Vector3, s: float, tint: Color) -> void:
	_block(p+Vector3.UP*0.48*s,Vector3(0.31,0.96,0.32)*s,Color("7e4940"))
	_block(p+Vector3.UP*0.73*s,Vector3(0.85,0.16,0.22)*s,Color("975842"))
	_block(p+Vector3(0,0.95,0)*s,Vector3(1.10,0.45,1.18)*s,tint.darkened(0.25))
	_block(p+Vector3(-0.43,1.16,-0.12)*s,Vector3(0.76,0.64,0.92)*s,tint)
	_block(p+Vector3(0.46,1.1,0.13)*s,Vector3(0.80,0.59,1.1)*s,tint.lightened(0.11))
	_block(p+Vector3(-0.08,1.37,0.4)*s,Vector3(0.87,0.48,0.85)*s,tint.lerp(Color("ffdc64"),0.42))
	_block(p+Vector3(0.16,1.63,-0.19)*s,Vector3(0.79,0.61,0.74)*s,tint)
	_block(p+Vector3(-0.12,1.87,-0.11)*s,Vector3(0.48,0.28,0.44)*s,tint.lightened(0.26))

func _crystal(p: Vector3, s: float, tint: Color) -> void:
	_block(p+Vector3.UP*0.56*s,Vector3(0.39,1.12,0.41)*s,tint.darkened(0.13))
	_block(p+Vector3(0.16,0.64,0.15)*s,Vector3(0.13,1.01,0.18)*s,tint.lightened(0.17))
	_block(p+Vector3.UP*1.22*s,Vector3(0.26,0.23,0.27)*s,tint)
	_block(p+Vector3.UP*1.4*s,Vector3(0.12,0.14,0.12)*s,tint.lightened(0.48))

func _column(p: Vector3, s: float) -> void:
	_block(p+Vector3.UP*0.14*s,Vector3(0.49,0.28,0.49)*s,Color("798679"))
	_block(p+Vector3.UP*0.74*s,Vector3(0.30,1.04,0.31)*s,Color("b0bfaa"))
	_block(p+Vector3.UP*1.23*s,Vector3(0.4,0.14,0.4)*s,Color("ddac64"))
	_block(p+Vector3.UP*1.36*s,Vector3(0.49,0.17,0.49)*s,Color("80a4a0"))

func _arch(p: Vector3, side: int) -> void:
	for x: float in [-0.52,0.52]:
		_column(p+Vector3(x,0,0),1.0)
	_block(p+Vector3.UP*1.52,Vector3(1.77,0.18,0.56),Color("b3baa0"))
	_block(p+Vector3.UP*1.64,Vector3(1.6,0.09,0.58),LEAF)
	_block(p+Vector3.UP*1.76,Vector3(0.46,0.20,0.48),Color("efc069"))
	_block(p+Vector3.UP*0.77,Vector3.ONE*0.31,Color("ffdc72"))
	_block(p+Vector3(0,0.16,0.5),Vector3(0.72,0.30,0.37),Color("7f9b8b"))
	for i in range(5):
		_block(p+Vector3(side*(0.45+0.07*(i%2)),1.54-0.14*i,0.30),Vector3(0.16,0.19,0.14),LEAF)

# Motions stay outside the board. No gameplay RNG and no moving particles
# during Solve or reduced-motion play.
func mote(index: int, clock: float) -> Transform3D:
	var side := 1.0 if index%2 else -1.0
	var offset := float(index)*2.39996
	var life := fposmod(offset+clock*(0.095+0.016*(index%3)),1.0)
	var pos := Vector3(side*(6.46+cos(offset)*0.62),-1.57+life*1.95,5.0*sin(offset))
	pos.x += 0.18*sin(offset+clock*0.67)
	var extent := Vector3.ONE*(0.045+0.017*(index%3))*maxf(0.01,sin(PI*life))
	var turn := 0.0
	if chapter == AUTUMN:
		pos.y = -1.5-pos.y
		extent *= Vector3(1.85,0.58,1.23)
		turn = sin(clock+offset)*1.1
	return Transform3D(Basis(Vector3.UP,turn).scaled(extent),pos)
