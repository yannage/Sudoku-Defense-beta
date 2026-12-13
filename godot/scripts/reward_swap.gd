extends RefCounted
## A free preview. Cards only change the selection. Confirming in the footer
## sends the exact IDs shown to the run, which revalidates them before spending.

const Paint = preload("res://scripts/reward_paint.gd")
const Loot = preload("res://scripts/loot.gd")
const Icons = preload("res://scripts/tray_icons.gd")
const MODULES := Rect2(1020, 145, 208, 65)
const SPARE := Rect2(52, 295, 335, 342)
const PICKS := [Rect2(509, 295, 350, 342), Rect2(879, 295, 349, 342)]
const CENTER := HORIZONTAL_ALIGNMENT_CENTER

var selected := 0
var hover := ""
var preview: Dictionary = {}
var _run
var _owned := {}

func setup(run) -> void:
	_run = run
	hover = ""
	var previous: String = str(preview.offers[selected].kind) if _available() else ""
	preview = run.lucky_swap_preview()
	selected = 0
	if preview.used:
		previous = str(preview.received.get("kind", ""))
	for i in preview.offers.size():
		if preview.offers[i].kind == previous: selected = i
	# These are *owned* totals. Fitted copies count here but never as payment.
	_owned.clear()
	for item: Dictionary in run.items:
		if item.type == "attachment": _count(item)
	for tower: Dictionary in run.towers.values():
		for item: Dictionary in tower.attachments: _count(item)

func _count(item: Dictionary) -> void:
	_owned[item.kind] = int(_owned.get(item.kind, 0)) + 1

func _available() -> bool:
	return not preview.is_empty() and preview.ok and not preview.used and preview.offers.size() == 2

func hit(point: Vector2) -> String:
	if MODULES.has_point(point): return "modules"
	if _available():
		if PICKS[0].has_point(point): return "left"
		if PICKS[1].has_point(point): return "right"
	return ""

func choose(index: int) -> void:
	if _available() and index in [0, 1]: selected = index

func move(dir: Vector2i) -> void:
	hover = ""
	if dir.x != 0: choose(posmod(selected + dir.x, 2))

func action() -> Dictionary:
	if not _available():
		return {"ok":false, "message":str(preview.get("message", "No swap available."))}
	var result: Dictionary = _run.lucky_swap(int(preview.source.id), str(preview.offers[selected].kind))
	setup(_run)
	return result

func footer() -> Dictionary:
	if not _available():
		var used: bool = preview.used
		return {"caption":"Swap used" if used else "No spare yet",
			"note":"Your new module carries over." if used else "Open chests to collect more modules.",
			"primary":"Play", "secondary":"Rewards", "disabled":false, "play":true}
	var credits: int = _run.credits
	var cost: int = preview.cost
	var after := credits - cost
	var note := "Credits   %d → %d   if you trade" % [credits, after]
	if after < 0:
		note = "Need %d more credit%s to trade." % [-after, "" if after == -1 else "s"]
	return {"caption":"Preview free", "note":note, "disabled":after < 0, "play":false,
		"primary":"Take %s  ·  %d" % [Loot.EFFECT_NAMES[preview.offers[selected].kind], cost],
		"secondary":"Keep " + str(Loot.EFFECT_NAMES[preview.source.kind])}

func draw(p: Paint, elapsed: float) -> void:
	var done: bool = preview.used and not preview.received.is_empty()
	var name := ""
	var description := "Trade one spare for a different effect. Keep its rarity and strength."
	if done:
		name = p.name_for(preview.received.kind)
		description = "You spent %d credits. New offers appear after the next wave." % preview.cost
	p.text(Rect2(52, 113, 920, 30), "CAMP    /    " + ("TRADE COMPLETE" if done else "OPTIONAL TRADE"), 18, Paint.MINT)
	p.text(Rect2(52, 142, 920, 60), name + " added" if done else "Lucky Swap", 50)
	p.text(Rect2(52, 205, 930, 35), description, 20, Paint.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
	p.panel(MODULES, Paint.INK, Paint.MINT if hover == "modules" else Color("325064"), 14, 1)
	p.panel(MODULES.grow(-6), Color("296154") if hover == "modules" else Color("214939"), Color.TRANSPARENT, 9)
	p.text(MODULES, "View modules  ›", 20, Paint.MINT, CENTER)
	if not done and not _available():
		_empty(p)
		return
	p.text(Rect2(52, 255, 335, 32), "YOU GAVE" if done else "YOUR SPARE", 18, Paint.MUTED)
	p.text(Rect2(509, 255, 718, 32), "YOUR PICK" if done else "CHOOSE ONE", 18, Paint.MUTED)
	_card(p, SPARE, preview.source, -1, elapsed)
	_arrows(p.canvas, Vector2(448, 442))
	for i in preview.offers.size():
		_card(p, PICKS[i], preview.offers[i], i, elapsed)
	var help := "One swap per wave. Your fitted modules and saved loadouts are safe."
	if done: help = "Find %s in Quick Tray during Prepare." % name
	p.text(Rect2(52, 643, 1176, 41), help, 20, Paint.MUTED, CENTER, false)

func _empty(p: Paint) -> void:
	p.panel(Rect2(52, 266, 1176, 376), Color("122534"), Color("39556b"), 18)
	p.art(Rect2(480, 310, 131, 131), "frost")
	p.art(Rect2(669, 310, 131, 131), "frost", 0.38)
	p.text(Rect2(52, 452, 1176, 50), "Collect a spare module", 34, Paint.TEXT, CENTER)
	p.text(Rect2(82, 514, 1116, 35), "A duplicate lets you try a new effect while keeping your original.", 22, Paint.MUTED, CENTER, false)
	p.text(Rect2(82, 558, 1116, 34), "Fitted modules and saved loadouts are protected.", 20, Paint.MINT, CENTER, false)

func _card(p: Paint, rect: Rect2, item: Dictionary, index: int, elapsed: float) -> void:
	var source := index < 0
	var active := index == selected
	var hovered := not source and hover == ("left" if index == 0 else "right")
	var tint: Color = p.tint(item.kind)
	var x := rect.position.x
	var w := rect.size.x
	var center := rect.get_center().x
	p.card(rect, tint, active, hovered)
	p.text(Rect2(x + 22, 314, w - 104, 35), str(item.rarity).to_upper(), 17, Color("c6d9e5"))
	if source:
		var token := Rect2(x + w - 65, 317, 43, 29)
		p.panel(token, Paint.INK, Color.TRANSPARENT, 6)
		p.text(token, "−1", 18, Paint.TEXT, CENTER)
	elif active:
		p.tick(Vector2(x + w - 38, 333), 31)
	var icon := Vector2(center, 417)
	if source or preview.used:
		p.art(Rect2(icon - Vector2(87, 87), Vector2(174, 174)), item.kind)
	else:
		_reveal(p, icon, item.kind, elapsed - 0.12 * index)
	p.text(Rect2(x + 14, 501, w - 28, 44), p.name_for(item.kind), 32, Paint.TEXT, CENTER)
	p.text(Rect2(x + 12, 546, w - 24, 31), p.effect(item), 22, tint, CENTER, false)
	var count: int = _owned.get(item.kind, 0)
	var totals := "%d owned" % count if preview.used else "%d → %d owned" % [count, count + (-1 if source else 1)]
	p.text(Rect2(x + 14, 586, w - 28, 31), totals, 17, Paint.MUTED, CENTER, not source)

func _reveal(p: Paint, center: Vector2, kind: String, elapsed: float) -> void:
	# Roll each real icon into place while the label and price stay readable.
	# Never cycle through false offers, change the run RNG or lock input.
	var t := clampf(elapsed / 0.30, 0.0, 1.0)
	var settle := clampf((elapsed - 0.30) / 0.12, 0.0, 1.0)
	var offset := 2.0 * PI * (1.0 - t) * (1.0 - t)
	var scale := 0.67 + 0.33 * t + 0.045 * sin(settle * PI)
	center.y -= 23.0 * sin(offset)
	var size := Vector2.ONE * 174.0 * scale
	size.y *= 0.18 + 0.82 * absf(cos(offset))
	var rect := Rect2(center - size / 2.0, size)
	if t < 1.0:
		p.canvas.draw_texture_rect(Icons.icon(kind), rect, false, Color(Color.WHITE, 0.45 + t * 0.55))
	else:
		p.art(rect, kind)
	if settle > 0.0 and settle < 1.0:
		for direction in [-1.0, 1.0]:
			var spark := center + Vector2(direction * (87 + 23 * settle), 14 - 30 * settle)
			p.canvas.draw_rect(Rect2(spark, Vector2(6, 6)), Color(Paint.MINT, 1.0 - settle))

func _arrows(canvas: Control, c: Vector2) -> void:
	for step: Vector2 in [Vector2.ONE, -Vector2.ONE]:
		var start := c + Vector2(-24, -8) * step
		var end := c + Vector2(19, -8) * step
		var tip := c + Vector2(6, -21) * step
		canvas.draw_line(start, end, Paint.MINT, 6.0, true)
		canvas.draw_line(end, tip, Paint.MINT, 6.0, true)
		for point in [start, end, tip]:
			canvas.draw_circle(point, 3.0, Paint.MINT, true, -1, true)
