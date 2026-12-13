extends RefCounted
## Shared world-space geometry for the voxel and canvas boards. The game model
## owns eligibility, timing, targeting and the actual landing point.
const LEAF := Color("bbef71")
const LIGHT := Color("f1ffb0")
const BLINK := Color("deb2ff")
const SOIL := Color("194e3e")
const CROWN := Color("ffdf90")

var lines: Array[Dictionary] = []
var roots: Array[Dictionary] = []
var _key := ""
var _phase := ""
var _reveal := 0.0
var _sprout := 0.0
var box := -1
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
	if firing and not active: _sprout = 0.0
	_sprout = minf(1.0,_sprout + dt) if not reduced else 1.0
	var selected: int = run.bloom_box if show_plan and (not run.bloom_used or firing) else -1
	var key: String = "%s/%d/%d/%d/%d" % [run.phase,run.round_no,selected,run.towers.size(),int(firing)] if show_plan else "hidden"
	if key == _key: return false
	_key = key
	box = selected
	active = firing
	lines.clear()
	roots.clear()
	landing = Vector2(-99,-99)
	if not show_plan: return true
	if preview:
		landing = run.prep_blink_landing()
		if landing.x >= 0.0: _mark_landing(landing)
		for other: int in run.bloom_boxes():
			if other == box: continue
			# Small leaves at the outside corners distinguish available boxes
			# from the large split brackets around the armed one.
			var center: Vector2 = run.bloom_center(other)
			for corner: Vector2 in [Vector2(-1,-1),Vector2(1,1)]:
				var tip := center + corner * 1.33
				_stroke(tip,tip-corner*0.15,0.048,0.063,Color("6da67a"))
	if box >= 0:
		var origin: Vector2 = run.bloom_center(box)
		_brackets(origin)
		_covered_route(run.route,origin)
		if active: _vines(point(origin,0.0))
	return true

func highlights(cell: int) -> bool:
	return box >= 0 and (cell/27)*3+(cell%9)/3 == box

func _stroke(a: Vector2, b: Vector2, elevation: float, width: float, color: Color) -> void:
	lines.append({"a":point(a,elevation),"b":point(b,elevation),"width":width,"color":color})

func _brackets(center: Vector2) -> void:
	var tint := LIGHT if active else LEAF
	for x: int in [-1,1]:
		for z: int in [-1,1]:
			var corner := center + Vector2(x,z)*1.43
			for direction: Vector2 in [Vector2(-x,0),Vector2(0,-z)]:
				_stroke(corner,corner+direction*0.70,0.045,0.092,Color("286548"))
				_stroke(corner,corner+direction*0.54,0.108,0.072,tint)
			_stroke(corner-Vector2(x,z)*0.13,corner-Vector2(x,z)*0.27,0.081,0.105,tint)

func _covered_route(route: Array, center: Vector2) -> void:
	# Lane segments are horizontal/vertical. Clip to the exact box, including
	# shared boundaries. Lay a mint line over the normal amber route.
	var low := center - Vector2.ONE*1.5
	var high := center + Vector2.ONE*1.5
	for i in range(1,route.size()):
		var a: Vector2 = route[i-1]
		var b: Vector2 = route[i]
		if a.max(b).x < low.x or a.min(b).x > high.x or a.max(b).y < low.y or a.min(b).y > high.y: continue
		a = a.clamp(low,high)
		b = b.clamp(low,high)
		if a.distance_squared_to(b) <= 0.0001: continue
		_stroke(a,b,0.087,0.104,LIGHT if active else LEAF)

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
