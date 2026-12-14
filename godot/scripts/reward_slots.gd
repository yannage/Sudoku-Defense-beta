extends RefCounted
## Never roll in the renderer. A successful press commits one real receipt.
## Until the last reel stops, the counters show only the visible stake.
const Paint = preload("res://scripts/reward_paint.gd")
const Cabinet = preload("res://scripts/slot_cabinet.gd")
const Loot = preload("res://scripts/loot.gd")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const REVEAL := 1.24
const GUARD := 0.22
const VIEW := Rect2(531,544,171,62)
const FEEDBACK := {
	"mixed":Color("7af5cd"),"pair":Color("bcb3ff"),"coins":Color("ffce65"),
	"bloom":Color("91d3ff"),"jackpot":Color("ffcd5b")
}
const INITIAL := ["chest","credit","bloom"]
signal cue(name: String)

var hover := ""
var _cabinet := Cabinet.new()
var _run
var _index := -1
var _time := 10.0
var _previous := INITIAL
var _clock := 0.0
var _reduced := false
var _rolling := false
var _countdown := 0.0

func setup(run, reduced: bool) -> void:
	_run = run
	_reduced = reduced
	_rolling = false
	_countdown = 0.0
	_clock = 0.0
	_time = 10.0
	_index = run.slot_history.size()-1
	hover = ""

func busy() -> bool:
	return _rolling

func current() -> Dictionary:
	if _index < 0 or _index >= _run.slot_history.size(): return {}
	return _run.slot_history[_index]

func remaining() -> int:
	return Loot.SLOT_LIMIT - _run.slot_history.size()

func disabled() -> bool:
	return not busy() and (remaining() == 0 or _run.credits < Loot.SLOT_COST)

func locked() -> bool:
	return _countdown > 0.0

func spin() -> Dictionary:
	if locked() or busy() or disabled(): return {"ok":false,"message":"Spin unavailable."}
	_previous = current().get("reels",INITIAL)
	var result: Dictionary = _run.spin_slots()
	if not result.ok: return result
	_index = _run.slot_history.size()-1
	_rolling = true
	_time = 0.0
	if _reduced: finish()
	else: cue.emit("pull")
	return result

func finish() -> void:
	if not busy(): return
	_rolling = false
	_countdown = GUARD
	_time = 10.0 if _reduced else REVEAL
	cue.emit(current().id)

func update(delta: float) -> bool:
	_countdown = maxf(0.0,_countdown-delta)
	if not _reduced: _clock += delta
	var prev := _time
	_time += delta
	if busy():
		if _time >= REVEAL:
			finish()
			_countdown = maxf(0.0,GUARD-(prev+delta-REVEAL))
		else:
			var sound := ""
			if _time < Cabinet.STOPS[2] and floori(_time*12.0) > floori(prev*12.0): sound = "tick"
			for i in 3:
				if prev < Cabinet.STOPS[i] and _time >= Cabinet.STOPS[i]: sound = "stop"+str(i+1)
			if not sound.is_empty(): cue.emit(sound)
	# Resting lights only need a few frames per second.
	return prev < REVEAL+1.55 or (not _reduced and floori((_clock-delta)*12.0) != floori(_clock*12.0))

func visible_credits() -> int:
	return int(current().before)-Loot.SLOT_COST if busy() else int(_run.credits)

func visible_fragments() -> int:
	return int(_run.fragments)-(int(current().fragments) if busy() else 0)

func move(dir: Vector2i) -> void:
	if busy() or _run.slot_history.size() < 2: return
	see(posmod(_index+dir.x+dir.y,_run.slot_history.size()))

func see(index: int) -> void:
	if not busy() and index >= 0 and index < _run.slot_history.size():
		_index = index
		_time = 10.0

static func ticket(i: int) -> Rect2:
	return Rect2(874+117*i,564,107,74)

func hit(pos: Vector2) -> String:
	if Cabinet.LEVER.has_point(pos) and not disabled(): return "lever"
	if busy(): return ""
	if VIEW.has_point(pos) and not current().is_empty() and current().id != "coins": return "x"
	for i in _run.slot_history.size():
		if ticket(i).has_point(pos): return "ticket:"+str(i)
	return ""

func footer() -> Dictionary:
	if busy():
		return {"primary":"Reveal now","caption":"Spin %d of %d" % [_index+1,Loot.SLOT_LIMIT],"note":"%d credits spent. Reveal is free." % Loot.SLOT_COST}
	var price := "Spin   ·   %d" % Loot.SLOT_COST
	if remaining() == 0: price = "All spins used"
	elif _run.credits < Loot.SLOT_COST: price = "Need %d more" % (Loot.SLOT_COST-_run.credits)
	var caption := "%d spin%s left" % [remaining(),"" if remaining()==1 else "s"]
	var note := "%d credits per spin. Prizes go straight to your run." % Loot.SLOT_COST
	if disabled(): note = "Clear another wave to earn more spins." if remaining()==0 else "Credits also buy upgrades in Camp."
	if not current().is_empty():
		var win := current()
		var net: int = win.after-win.before
		caption = "Credits    %d  →  %d    (%s%d)" % [win.before,win.after,"+" if net>0 else "",net]
		var gain := "%d credits won" % win.credits
		if win.fragments: gain = "%d fragments added" % win.fragments
		elif not win.item.is_empty():
			gain = "Boost added" if win.id=="pair" else "Module added"
			if win.credits: gain += "  +  %d credits" % win.credits
		note = "Spin %d   ·   %d spent   ·   %s" % [_index+1,win.cost,gain]
	return {"primary":price,"caption":caption,"note":note}

static func _key(receipt: Dictionary) -> String:
	if not receipt.item.is_empty(): return receipt.item.kind
	return "fragment" if receipt.fragments else "credit"

func draw(p: Paint, hints: Dictionary) -> void:
	var win := current()
	var line: Array = win.get("reels",INITIAL)
	var revealed := not busy() and not win.is_empty()
	var accent: Color = FEEDBACK[win.id] if revealed else Color.TRANSPARENT
	_cabinet.draw(p,_previous,line,_time,_clock,accent,hover=="lever",win.id if revealed else "")
	_paytable(p,win if revealed else {})
	if revealed:
		_prize(p,hints,win,accent)
		_burst(p,win.id,accent,_time-REVEAL)
	else:
		var title := "Pull the lever"
		var sub := "The center row decides your prize."
		if busy():
			title = "Spinning…"
			sub = "Spin %d of %d" % [_index+1,Loot.SLOT_LIMIT]
		elif disabled():
			title = "Need %d more credits" % (Loot.SLOT_COST-_run.credits)
			sub = "Win credits by defending your core."
		for x in [126,670]:
			p._spark(Vector2(x,574),15+3*sin(_clock*3),Cabinet.YELLOW)
		p.text(Rect2(149,528,498,52),title,34,Cabinet.YELLOW,CENTER)
		p.text(Rect2(149,582,498,35),sub,21,Paint.TEXT,CENTER,false)

func _prize(p: Paint, hints: Dictionary, win: Dictionary, accent: Color) -> void:
	var label := ""
	var title := ""
	var sub := ""
	var link := ""
	match str(win.id):
		"mixed":
			label = "ADDED TO YOUR BALANCE"
			title = "+%d fragments" % win.fragments
			sub = "Spend these to open chests."
			link = "Chests"
		"pair":
			label = "PAIR   /   BOOST ADDED"
			title = p.name_for(win.item.kind)
			sub = p.effect(win.item)
			link = "Boosts"
		"coins":
			label = "ADDED TO YOUR BALANCE"
			title = "+%d credits" % win.credits
			sub = "You gained %d after the spin cost." % (win.credits-win.cost)
		"bloom","jackpot":
			var jackpot: bool = win.id == "jackpot"
			label = "JACKPOT   /   +%d CREDITS" % win.credits if jackpot else "TRIPLE BLOOM   /   MODULE ADDED"
			title = win.item.rarity.capitalize()+" "+p.name_for(win.item.kind)
			sub = p.effect(win.item)
			link = "Modules"
	var pop := 1.0+0.19*sin(clampf((_time-REVEAL)*4.0,0,1)*PI)
	var size := Vector2.ONE*101*pop
	p.canvas.draw_texture_rect(p._halo,Rect2(86,514,137,126),false,Color(accent,0.4))
	p.art(Rect2(Vector2(154,576)-size*0.5,size),_key(win))
	var width := 475 if link.is_empty() else 306
	p.text(Rect2(214,526,width,25),label,16,accent)
	p.text(Rect2(214,550,width,45),title,36,Paint.TEXT)
	p.text(Rect2(214,596,width,28),sub,20,accent,HORIZONTAL_ALIGNMENT_LEFT,false)
	if not link.is_empty():
		p.panel(VIEW,Color("2d5060") if hover=="x" else Color("1d3647"),accent,11,2)
		p.key(VIEW.position+Vector2(28,31),hints.get("X","X"),31)
		p.text(Rect2(VIEW.position+Vector2(51,0),Vector2(105,62)),link,19,Paint.TEXT,CENTER)

func _paytable(p: Paint, win: Dictionary) -> void:
	p.panel(Rect2(852,119,393,539),Color("102234"),Color("335468"),18,2)
	p.text(Rect2(875,135,242,41),"Prizes",30)
	p.text(Rect2(1116,143,104,32),"CHANCE",16,Paint.MUTED,RIGHT)
	for i in Loot.SLOT_TABLE.size():
		var row: Dictionary = Loot.SLOT_TABLE[Loot.SLOT_TABLE.size()-1-i]
		var key: String = row.id
		var text := ""
		var note := ""
		match key:
			"mixed":
				text = "All different"
				note = "+%d fragments" % row.fragments
			"pair":
				text = "Any pair"
				note = "One-use boost"
			"coins":
				text = "Three cubes"
				note = "+%d credits" % row.credits
			"bloom":
				text = "Three blooms"
				note = "Rare module"
			"jackpot":
				text = "Jackpot"
				note = "Legendary module + %d credits" % row.credits
		var y := 186+65*i
		var color: Color = FEEDBACK[key]
		var active: bool = win.get("id","") == key
		if active:
			p.panel(Rect2(864,y,369,63),Color(color,0.12),color,9,2)
		else:
			p.canvas.draw_line(Vector2(874,y),Vector2(1221,y),Color("284357"))
		var keys := [row.symbol,row.symbol,row.symbol]
		if key == "mixed": keys = INITIAL
		if key == "pair": keys = ["bloom","bloom","credit"]
		if active: keys = win.reels
		for j in 3:
			Cabinet.symbol(p,keys[j],Rect2(875+33*j,y+14,34,34))
		p.text(Rect2(988,y+3,165,30),text,19,color if active or key=="jackpot" else Paint.TEXT)
		p.text(Rect2(988,y+32,231,26),note,17,Paint.TEXT if active else Paint.MUTED,HORIZONTAL_ALIGNMENT_LEFT,false)
		p.text(Rect2(1156,y+4,62,29),"%d%%" % row.percent,18,color if active else Paint.MINT,RIGHT)
	p.canvas.draw_line(Vector2(874,515),Vector2(1221,515),Color("385668"),2)
	p.text(Rect2(875,522,225,35),"‹   Review spins   ›" if _run.slot_history.size()>1 and not busy() else "This wave",19)
	p.text(Rect2(1084,524,137,31),"%d spin%s left" % [remaining(),"" if remaining()==1 else "s"],17,Paint.MUTED,RIGHT)
	for i in Loot.SLOT_LIMIT:
		var r := ticket(i)
		var paid: bool = i < _run.slot_history.size()
		var active := i == _index
		var color: Color = FEEDBACK[_run.slot_history[i].id] if paid and not (active and busy()) else Paint.MUTED
		var hot := hover == "ticket:"+str(i)
		p.panel(r,Color("233d50") if hot or active else Paint.INK,color if active or hot else Color("385162"),10,2)
		if active and busy():
			p.text(r,"•".repeat(1+int(_time*6)%3),26,Paint.GOLD,CENTER)
		elif paid:
			var item: Dictionary = _run.slot_history[i]
			var quantity := "+1"
			if item.item.is_empty(): quantity = "+%d" % maxi(item.fragments,item.credits)
			p.art(Rect2(r.position+Vector2(7,14),Vector2(46,46)),_key(item))
			p.text(Rect2(r.position+Vector2(53,0),Vector2(46,74)),quantity,20,color,CENTER)
		else:
			p.text(r,str(i+1),23,Color("708b9e"),CENTER)

func _burst(p: Paint, key: String, accent: Color, t: float) -> void:
	if _reduced or t < 0 or t > 1.5: return
	var rare := key in ["coins","bloom","jackpot"]
	var jackpot := key == "jackpot"
	var count := 58 if jackpot else 28 if rare else 12
	# Send a visible copy of the prize to its permanent home. The line and
	# the receipt stay readable throughout, even with the sound switched off.
	var win := current()
	var destination := ticket(_index).get_center()
	var flights := 1 if not win.credits else 16 if jackpot else 8
	for i in flights:
		var u := (t-0.025*i)/0.66
		if u <= 0.0 or u >= 1.0: continue
		var art := _key(win)
		var src := Vector2(398,452)
		var dst := destination
		if i > 0 or win.id == "coins":
			src.x += ((i%3)-1)*208
			dst = Vector2(963,44)
			art = "credit"
		elif win.fragments: dst = Vector2(1115,44)
		# Arc around the marquee, leaving the winner readable all the way.
		var mid := src.lerp(dst,u)
		if dst == destination:
			mid.y -= sin(PI*u)*83
		else:
			mid.x = lerpf(src.x,dst.x,1.0-pow(1.0-u,1.85))
			mid.y -= (38.0+float((i*53)%52))*sin(PI*u)
		var radius := (22.0 if art=="credit" else 44.0)*sin(PI*(0.06+0.87*u))
		var size := Vector2.ONE*radius
		p.canvas.draw_texture_rect(p._halo,Rect2(mid-2*size,4*size),false,Color(accent,0.63))
		p.art(Rect2(mid-size,2*size),art)

	var length := 1.45 if jackpot else 1.0 if rare else 0.62
	for i in count:
		var age := (t-0.016*(i%8))/length
		if age <= 0 or age >= 1: continue
		var d := -1 if i%2==0 else 1
		var pos := Vector2(398+d*(286 if rare else 252),495)
		pos.x += d*(100.0-(i*69)%470)*age
		pos.y -= (305.0+(i*43)%700)*age*(1.0-age)*(1.48 if jackpot else 1.03 if rare else 0.38)
		if pos.y<115 or pos.x<10 or pos.x>844: continue
		var alpha := 1.0-age*age
		var tint := Color([accent,Paint.TEXT,Paint.GOLD,Paint.MINT][(i/2)%4],alpha)
		var size := 4.0+float(i%6)
		if (i/2)%2: p._spark(pos,size,tint)
		else: p.canvas.draw_rect(Rect2(pos,Vector2(size,size)),tint)
