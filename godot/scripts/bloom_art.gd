extends RefCounted
## Shared world-space geometry for the voxel and canvas boards. The game model
## owns eligibility, timing, targeting and the actual landing point.
const Boss = preload("res://scripts/wild_boss.gd")
const LEAF := Color("bbef71")
const LIGHT := Color("f1ffb0")
const BLINK := Color("deb2ff")
const SOIL := Color("194e3e")
const CROWN := Color("ffdf90")
const THORN := Color("ffaf78")
const BUD := Color("a3ffee")

var lines: Array[Dictionary] = []
var roots: Array[Dictionary] = []
var _key := ""
var _phase := ""
var _reveal := 0.0
var _sprout := 0.0
var box := -1
var shape := 0
var active := false
var landing := Vector2(-99,-99)

static func point(pos: Vector2, elevation: float) -> Vector3:
	return Vector3(pos.x-4.0,elevation,pos.y-4.0)

func refresh(run: RefCounted, dt: float, reduced: bool) -> bool:
	# Cache world geometry until a gameplay change. Camera motion only changes
	# the projection. Never forecast or inspect the wave on the Solve screen.
	var show_plan: bool = run.modern and run.phase in ["prep","battle"]
	var preview: bool = show_plan and run.phase == "prep"
	if preview and _phase == "solve" and not reduced: _reveal = 1.1
	_phase = run.phase
	_reveal = maxf(0.0, _reveal - dt) if preview and not reduced else 0.0
	var firing: bool = show_plan and run.bloom_used and run.bloom_remaining > 0.0
	# Use the wave clock to preserve the cascade through pause, fast-forward
	# and mid-Bloom saves. Reduced motion shows the full silhouette at once.
	_sprout = run.bloom_duration() - run.bloom_remaining if firing else 0.0
	var selected: int = run.bloom_box if show_plan and (not run.bloom_used or firing) else -1
	var key: String = "%s/%d/%d/%d/%d/%d" % [run.phase,run.round_no,selected,run.towers.size(),int(firing),run.bloom_shape] if show_plan else "hidden"
	if key == _key: return false
	_key = key
	box = selected
	shape = run.bloom_shape
	active = firing
	lines.clear()
	roots.clear()
	landing = Vector2(-99,-99)
	if not show_plan: return true
	var half: Vector2 = run.bloom_half_size()
	if preview:
		landing = run.prep_blink_landing()
		if landing.x >= 0.0: _mark_landing(landing)
		if run.boss_info().get("id","") in ["burrower","king"]:
			var exit: Vector2 = run.position_on_route(Boss.dig_landing(run))
			for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
				var tip := exit + corner*0.31
				_stroke(tip,tip-Vector2(corner.x*0.2,0),0.145,0.09,Boss.TINT.dig)
				_stroke(tip,tip-Vector2(0,corner.y*0.2),0.145,0.09,Boss.TINT.dig)
			_stroke(exit-Vector2(0.08,0),exit+Vector2(0.08,0),0.145,0.115,CROWN)
		for other: int in run.bloom_boxes():
			if other == box: continue
			# Small leaves at either end mark alternate planted formations.
			var center: Vector2 = run.bloom_center(other)
			for corner: Vector2 in [Vector2(-1,-1),Vector2(1,1)]:
				var tip := center + corner * (half - Vector2.ONE * 0.17)
				_stroke(tip,tip-corner*0.15,0.048,0.063,Color("6da67a"))
	if box >= 0:
		var origin: Vector2 = run.bloom_center(box)
		_brackets(origin,half)
		var segments: PackedVector2Array = run.bloom_segments(box)
		for i in range(0,segments.size(),2):
			_stroke(segments[i],segments[i+1],0.087,0.104,LIGHT if active else LEAF)
		if active:
			if shape == 0: _vines(point(origin,0.0))
			else: _line_roots(point(origin,0.0))
	return true

func highlights(cell: int) -> bool:
	if box < 0: return false
	if shape == 1: return cell / 9 == box
	if shape == 2: return cell % 9 == box
	return (cell/27)*3+(cell%9)/3 == box

func _stroke(a: Vector2, b: Vector2, elevation: float, width: float, color: Color) -> void:
	lines.append({"a":point(a,elevation),"b":point(b,elevation),"width":width,"color":color})

func _brackets(center: Vector2, half: Vector2) -> void:
	var tint := LIGHT if active else LEAF
	for x: int in [-1,1]:
		for z: int in [-1,1]:
			var corner := center + Vector2(x,z)*(half-Vector2.ONE*0.07)
			for direction: Vector2 in [Vector2(-x,0),Vector2(0,-z)]:
				var length := minf(0.70,half.dot(direction.abs())*0.80)
				_stroke(corner,corner+direction*length,0.045,0.092,Color("286548"))
				_stroke(corner,corner+direction*(length-0.10),0.108,0.072,tint)
			_stroke(corner-Vector2(x,z)*0.13,corner-Vector2(x,z)*0.27,0.081,0.105,tint)
	if shape == 0: return
	# Two broken rails keep long formations readable even when every square
	# carries a tower. The actual damage lane is the thicker solid line.
	var axis := Vector2.RIGHT if shape == 1 else Vector2.DOWN
	for side: int in [-1,1]:
		var edge := center + axis.orthogonal()*side*0.37
		for i in range(-3,4):
			_stroke(edge+axis*(i-0.32),edge+axis*(i+0.32),0.072,0.034,tint)

func _mark_landing(pos: Vector2) -> void:
	# The outline and inset pip remain readable against the gold lane even
	# without color perception. A diamond is distinct from all square cursors.
	var points := [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
	for i in range(4):
		var a: Vector2 = pos + points[i]*0.38
		var b: Vector2 = pos + points[(i+1)%4]*0.38
		_stroke(a,b,0.16,0.105,Color("462c64"))
		_stroke(a,b,0.222,0.058,BLINK)
	_stroke(pos-Vector2(0.07,0.07),pos+Vector2(0.07,0.07),0.213,0.14,BLINK)

func _part(base: Vector3, size: Vector3, color: Color, delay: float) -> void:
	roots.append({"base":base,"size":size,"color":color,"delay":delay})

func _line_roots(center: Vector3) -> void:
	# Grow a split hedge outward from the middle, or send a tangle of
	# alternating hooks down the board. Keep stems clear of tower bases.
	var row := shape == 1
	var axis := Vector3.RIGHT if row else Vector3.BACK
	for i in range(-4,5):
		var side := axis.cross(Vector3.UP) * (1 if i % 2 == 0 else -1)
		var t := absf(i)*0.065 if row else (i+4)*0.042
		var base := center + axis*i
		var bud := base + side*0.32 + axis*0.35
		_part(base+side*0.32,Vector3(0.10,0.13,0.10)+axis.abs()*0.91,Color("479565"),t)
		if i < 4:
			_part(base+axis*0.43,Vector3(0.12,0.16,0.12)+side.abs()*0.61,Color("63c576"),t+0.03)
		if row:
			_part(bud,Vector3(0.22,0.27,0.22),LEAF,t+0.06)
			_part(bud+Vector3.UP*0.27,Vector3(0.15,0.17,0.15),CROWN,t+0.09)
			_part(bud+Vector3.UP*0.44,Vector3(0.09,0.13,0.09),THORN,t+0.12)
		else:
			_part(bud,Vector3(0.12,0.42,0.12),Color("63c590"),t+0.05)
			_part(bud+Vector3.UP*0.36-side*0.12,Vector3(0.36,0.12,0.12),LEAF,t+0.08)
			_part(bud+Vector3.UP*0.26-side*0.27,Vector3(0.13,0.16,0.14),BUD,t+0.11)

func _vines(center: Vector3) -> void:
	# Axial shoots split into stems and opposing leaves. Stagger growth from
	# the middle to the tips; every shoot stays inside the selected square.
	for i in range(4):
		var axis: Vector3 = [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD][i]
		var side := axis.cross(Vector3.UP)
		var t := 0.014*i
		var joint := center + axis*0.55
		var fork := joint + side*0.49
		var tip := fork + axis*0.69
		_part(center+axis*0.28, Vector3(0.12,0.145,0.12)+axis.abs()*0.46,Color("479565"),t)
		_part(joint+side*0.245,Vector3(0.115,0.19,0.115)+side.abs()*0.45,Color("59c078"),t+0.036)
		_part(fork+axis*0.345,Vector3(0.105,0.14,0.105)+axis.abs()*0.65,Color("55b570"),t+0.07)
		_part(fork-side*0.07,Vector3(0.15,0.33,0.15),LEAF,t+0.08)
		_part(tip,Vector3(0.12,0.47,0.12),Color("68c974"),t+0.11)
		_part(tip+side*0.13+Vector3.UP*0.17,Vector3(0.15,0.115,0.15)+side.abs()*0.14,Color("94e67a"),t+0.15)
		_part(tip-side*0.10+Vector3.UP*0.31,Vector3(0.14,0.085,0.14)+side.abs()*0.10,LEAF,t+0.175)
		_part(tip+Vector3.UP*0.45,Vector3(0.17,0.15,0.17),CROWN,t+0.21)

func growth(part: Dictionary, remaining: float, reduced: bool) -> float:
	if reduced: return 1.0
	var start: float = part.delay
	return smoothstep(start,start+0.12,_sprout)*smoothstep(0.0,0.32,remaining)

func trace(run: RefCounted) -> Array[Vector3]:
	var trail: Array[Vector3] = []
	if _reveal <= 0.0: return trail
	for i in range(5):
		var f := (1.1-_reveal-0.10-i*0.019)/0.93
		if f < 0.0 or f > 1.0: continue
		trail.append(point(run.position_on_route(f*run.route_length),0.165))
	return trail

static func arc(origin: Vector2, destination: Vector2) -> Array[Vector3]:
	var blocks: Array[Vector3] = []
	for i in range(1,10):
		var t := i*0.1
		blocks.append(point(origin.lerp(destination,t),0.29+sin(t*PI)*0.52))
	return blocks
