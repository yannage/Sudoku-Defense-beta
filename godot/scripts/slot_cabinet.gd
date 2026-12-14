extends RefCounted
## Coordinates are in the reward screen's 1280 × 800 design space. The reel
## glass never clips the body or lever, only the moving strip of each drum.
const Paint = preload("res://scripts/reward_paint.gd")
const Loot = preload("res://scripts/loot.gd")
const SYMBOLS := {
	"bloom":preload("res://assets/rewards/slot_bloom.svg"),
	"chest":preload("res://assets/rewards/slot_chest.svg"),
	"credit":preload("res://assets/tray/credit.svg")
}
const DRUM := preload("res://assets/rewards/slot_drum.svg")
const STOPS := [0.52,0.83,1.16]
const FACE := Rect2(54,193,688,459)
const LEVER := Rect2(753,203,88,225)
const REEL_Y := 350.0
const STEP := 146.0
const TITLES := {"mixed":"FRAGMENTS","pair":"BOOST!","coins":"BIG WIN!","bloom":"RARE DROP","jackpot":"JACKPOT!"}
const SIGN := {
	"A":[14,17,17,31,17,17,17], "B":[30,17,17,30,17,17,30],
	"D":[30,17,17,17,17,17,30], "E":[31,16,16,30,16,16,31],
	"F":[31,16,16,30,16,16,16], "G":[15,16,16,23,17,17,15],
	"I":[31,4,4,4,4,4,31], "J":[31,2,2,2,2,18,12],
	"M":[17,27,21,21,17,17,17], "N":[17,25,25,21,19,19,17],
	"P":[30,17,17,30,16,16,16], "R":[30,17,17,30,20,18,17],
	"W":[17,17,17,21,21,21,10], "!":[4,4,4,4,4,0,4],
	"L":[16,16,16,16,16,16,31], "U":[17,17,17,17,17,17,14],
	"C":[15,16,16,16,16,16,15], "K":[17,18,20,24,20,18,17],
	"Y":[17,17,10,4,4,4,4], "S":[15,16,16,14,1,1,30],
	"O":[14,17,17,17,17,17,14], "T":[31,4,4,4,4,4,4]
}
const DARK := Color("081427")
const INSET := Color("0c2430")
const YELLOW := Color("ffdd7e")
const BRASS := Color("e58a35")
const PINK := Color("ff6d81")

var p: Paint
var c: Control

static func symbol(brush: Paint, key: String, rect: Rect2) -> void:
	brush.canvas.draw_texture_rect(SYMBOLS[key],rect,false)

# Cut brass shoulders, four bevels, deep bottom lip.
func _plate(r: Rect2, k: float, face: Color, hi: Color, low: Color, depth: float) -> void:
	var a := r.position
	var b := r.end
	var outline := PackedVector2Array([
		a+Vector2(k,0),Vector2(b.x-k,a.y),Vector2(b.x,a.y+k),b-Vector2(0,k),
		b-Vector2(k,0),Vector2(a.x+k,b.y),Vector2(a.x,b.y-k),a+Vector2(0,k)])
	var base := outline.duplicate()
	for i in base.size(): base[i].y += depth
	c.draw_colored_polygon(base,low)
	c.draw_colored_polygon(outline,face)
	c.draw_polyline(PackedVector2Array([outline[7],outline[0],outline[1],outline[2]]),hi,3.0,true)
	c.draw_line(outline[6],outline[7],hi.darkened(0.12),3.0)
	c.draw_line(outline[2],outline[3],low,3.0)

func _gem(v: Vector2, r: float, color: Color) -> void:
	var a := v-Vector2(r,0)
	var b := v+Vector2(r,0)
	var t := v-Vector2(0,r*0.75)
	var bottom := v+Vector2(0,r*0.75)
	c.draw_colored_polygon(PackedVector2Array([a,t,b,bottom]),color)
	c.draw_colored_polygon(PackedVector2Array([a,t,b]),color.lightened(0.6))
	c.draw_colored_polygon(PackedVector2Array([v,b,bottom]),color.darkened(0.28))

func _leaf(root: Vector2, tip: Vector2, w: float, tint: Color) -> void:
	var axis := tip-root
	var side := axis.normalized().orthogonal()*w
	var a := root + 0.36*axis
	var b := root + 0.72*axis
	c.draw_colored_polygon(PackedVector2Array([root,a+side,b+side*0.75,tip]),tint)
	c.draw_colored_polygon(PackedVector2Array([root,a-side,b-side*0.74,tip]),tint.darkened(0.42))
	c.draw_colored_polygon(PackedVector2Array([root,b+side*0.75,tip]),tint.lightened(0.25))

func _spray(q: Vector2, side: int) -> void:
	_leaf(q,q+Vector2(33*side,-80),16,Color("13a588"))
	_leaf(q,q+Vector2(84*side,-57),20,Color("1fb192"))
	_leaf(q,q+Vector2(92*side,-12),15,Color("69d986"))
	_leaf(q,q+Vector2(53*side,-20),12,Color("b9e969"))
	_gem(q+Vector2(65*side,-21),9,PINK)
	_gem(q+Vector2(50*side,-12),7,PINK)

func _lamp(center: Vector2, tint: Color, light: float) -> void:
	c.draw_rect(Rect2(center-Vector2(7,6),Vector2(14,15)),DARK)
	c.draw_rect(Rect2(center-Vector2(5,5),Vector2(10,11)),tint.darkened(0.48*(1.0-light)))
	c.draw_rect(Rect2(center-Vector2(4,4),Vector2(7,5)),Color(1,1,0.87,0.36+0.64*light))
	c.draw_texture_rect(p._halo,Rect2(center-Vector2(19,19),Vector2(38,38)),false,Color(tint,0.58*light))

func _marquee(result: String, accent: Color, clock: float) -> void:
	for sign_dir in [-1,1]:
		_spray(Vector2(398+sign_dir*251,198),sign_dir)
	_plate(Rect2(126,119,544,92),23,Color("ef9d3b"),Color("fff2b3"),Color("914d2b"),7)
	_plate(Rect2(134,126,528,76),18,Color("123642"),Color("90572b"),Color("ffda7e"),3)
	var title: String = TITLES.get(result,"LUCKY SLOTS")
	if not result.is_empty():
		c.draw_texture_rect(p._halo,Rect2(132,119,532,96),false,Color(accent,0.22))
		# Bright chevrons attract attention at the top without covering the line.
		for side in [-1,1]:
			for j in 2:
				var x0: int = 398+side*(201+17*j)
				var pts := PackedVector2Array([Vector2(x0,149),Vector2(x0-side*9,164),Vector2(x0,179)])
				c.draw_polyline(pts,Color(accent,0.7+0.3*cos(4*clock+j*PI)),5.0,true)
	var width := title.length()*42 - title.count(" ")*12
	var x := 398.0-width*0.5+2
	for ch in title:
		if ch == " ":
			x += 30
			continue
		var aqua := x < 398
		var shade := Color("42e0ac") if aqua else Color("ffad40")
		if not result.is_empty(): shade = accent
		var light := shade.lightened(0.72)
		var bevel := shade.darkened(0.48)
		var rows: Array = SIGN[ch]
		for row in 7:
			var col := 0
			while col < 5:
				if not (rows[row] & (16 >> col)):
					col += 1
					continue
				var start := col
				while col < 5 and rows[row] & (16 >> col): col += 1
				var r := Rect2(x+7*start,138+row*7,7*(col-start)+2,7)
				c.draw_rect(Rect2(r.position+Vector2(0,5),r.size),bevel)
				c.draw_rect(r,light.lerp(shade,float(row)/6.0))
		x += 42
	for xx in [154,642]: p._spark(Vector2(xx,164),12,YELLOW)

func _lever(pull: float, hot: bool) -> void:
	var y := 248.0+225.0*pull
	var x := 795.0+7.0*sin(pull*PI)
	_plate(Rect2(726,350,61,66),9,Color("297378"),Color("74bda8"),Color("11243b"),7)
	_plate(Rect2(766,356,48,53),8,BRASS,YELLOW,Color("9e4e22"),6)
	var pivot := Vector2(790,380)
	var knob := Vector2(x,y)
	for layer in [[27,DARK],[20,Color("c88238")],[12,YELLOW],[5,Color("fff9ba")]]:
		c.draw_line(pivot,knob,layer[1],layer[0],true)
	c.draw_circle(pivot,12,DARK)
	_gem(pivot,9,YELLOW)
	if hot: c.draw_texture_rect(p._halo,Rect2(knob-Vector2(64,64),Vector2(128,128)),false,Color("ffcb7fac"))
	_plate(Rect2(x-34,y-32,68,60),16,Color("e13957"),Color("ffaf93") if not hot else Color.WHITE,Color("871e4c"),9)
	_plate(Rect2(x-29,y-29,52,40),11,Color("ff6b6c"),Color("ffaf93"),Color("f3435c"),3)
	c.draw_rect(Rect2(x-21,y-20,17,10),Color("fff0be"))
	c.draw_rect(Rect2(x-22,y-10,7,6),Color("ffb786"))

func _drum(idx: int, time: float, old: String, target: String, glow: Color) -> void:
	var x := 190.0+208*idx
	var pane := Rect2(x-95,REEL_Y-125,190,250)
	var dt: float = time-STOPS[idx]
	var stop := dt >= 0
	var bounce := 0.0
	if stop and dt < 0.17: bounce = 8.0*sin(dt*38.0)*exp(-dt*14.0)
	_plate(pane.grow(6),6,Color("7a4530"),Color("40252b"),Color("ffce6c"),3)
	c.draw_texture_rect(DRUM,pane,false)
	# The previous line moves continuously onto a cylindrical strip. Its length
	# accounts for the distance from the old symbol to the paid symbol.
	var start := Loot.SLOT_SYMBOLS.find(old)
	var end := Loot.SLOT_SYMBOLS.find(target)
	var steps := 3*(1+idx)+posmod(end-start,3)
	var t := clampf((time-0.06)/(STOPS[idx]-0.06),0.0,1.0)
	var pos: float = steps*(1.0-pow(1.0-t,1.7))
	var center := roundi(pos)
	for cell in range(center-1,center+2):
		var off := (pos-cell)*STEP+bounce
		var wrap := clampf(absf(off)/STEP,0,1)
		var wh := Vector2(142,142)*Vector2(1.0-wrap*0.08,1.0-wrap*wrap*0.38)
		var mid := Vector2(x,REEL_Y+off)
		var r := Rect2(mid-wh*0.5,wh)
		var shown := pane.intersection(r)
		if not shown.has_area(): continue
		var key: String = Loot.SLOT_SYMBOLS[posmod(cell+start,3)]
		var tex: Texture2D = SYMBOLS[key]
		var src := Rect2((shown.position-r.position)/wh*tex.get_size(),shown.size/wh*tex.get_size())
		var alpha := 1.0-0.65*smoothstep(0.12,0.98,wrap)
		if stop and cell == center:
			c.draw_texture_rect(tex,Rect2(r.position+Vector2(0,5),wh),false,Color("622d2439"))
		c.draw_texture_rect_region(tex,shown,src,Color(1,1,1,alpha))
	for side in [-1,1]:
		c.draw_rect(Rect2(x-95,REEL_Y+side*74-1,190,2),Color("a469344d"))
	if stop:
		if dt < 0.14: c.draw_rect(pane,Color(1,0.95,0.70,0.24*(1-dt/0.14)))
		if glow.a > 0:
			c.draw_rect(pane.grow(3),glow,false,5)
		_lamp(Vector2(x,495),glow if glow.a>0 else YELLOW,1.0)
	else:
		_lamp(Vector2(x,495),BRASS,0.0)

func draw(brush: Paint, old: Array, line: Array, time: float, clock: float, accent: Color, hover: bool, result: String) -> void:
	p = brush
	c = p.canvas
	c.draw_texture_rect(p._halo,Rect2(-75,51,935,640),false,Color("16768994"))
	var pull := smoothstep(0,0.14,time)-smoothstep(0.14,0.42,time)
	_lever(pull,hover)
	_plate(FACE.grow(6),27,DARK,Color("254952"),DARK,13)
	_plate(FACE,25,Color("197677"),Color("71e7c2"),Color("0b3945"),13)
	_plate(FACE.grow(-7),21,Color("21545b"),Color("25938a"),Color("1e8880"),4)
	_plate(Rect2(74,207,648,281),16,Color("e9ab4a"),Color("ffed9d"),Color("884629"),6)
	_plate(Rect2(81,213,634,270),10,DARK,Color("75442a"),Color("955827"),3)
	_marquee(result,accent,clock)
	for i in 3:
		var lit: bool = result != "pair" or line.count(line[i]) == 2
		_drum(i,time,old[i],line[i],accent if lit else Color.TRANSPARENT)
	for d in [-1,1]:
		var edge: int = 398+332*d
		for j in 11:
			if j==5: continue
			var intensity := 0.56+0.44*cos(clock*(12.0 if time<1.24 else 4.0)-j*0.94)
			_lamp(Vector2(edge,220+j*26),YELLOW if j%2==0 else Paint.MINT,intensity)
		var point := Vector2(edge-d*26,REEL_Y)
		var base := Vector2(edge+d*12,REEL_Y)
		c.draw_colored_polygon(PackedVector2Array([base+Vector2(0,-20),point,base+Vector2(0,20)]),Color("94233e"))
		c.draw_colored_polygon(PackedVector2Array([base+Vector2(0,-16),point-Vector2(-4*d,0),base+Vector2(0,13)]),PINK)
		c.draw_line(base+Vector2(0,-16),point+Vector2(4*d,0),Color("ffcab1"),3,true)
		for i in 3:
			_gem(Vector2(398+d*(56+i*14),496),5,YELLOW)
	_plate(Rect2(70,512,656,128),16,Color("122238"),Color("0a162a"),Color("42908a"),5)
	_plate(Rect2(76,518,644,115),12,INSET,Color("1f4b54"),Color("0c1829"),2)
	if accent.a > 0: c.draw_texture_rect(p._halo,Rect2(74,505,648,145),false,Color(accent,0.13))
