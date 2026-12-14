extends Control
## The editor stays mounted while changing towers. Each category uses the
## strongest available copy first. Its exact roll drives the effect preview.
const Icons = preload("res://scripts/tray_icons.gd")
const History = preload("res://scripts/tray_history.gd")
const Loot = preload("res://scripts/loot.gd")
const Preview = preload("res://scripts/module_preview.gd")
const KINDS = ["rapid","frost","blast","range","electric","power","venom","gravity","nova"]
const NAMES = Loot.EFFECT_NAMES
const MINT := Color("7df6c6")
const TEXT := Color("fff8eb")
const MUTED := Color("b7c5da")
const INK := Color("091923")
const GOLD := Color("ffbc73")
const PAGE := 5

signal cycle(step: int)
signal choose(cell: int)
signal preview_changed(radius: float)
var dock
var run
var cell := -1
var selected_kind := ""
var socket := -1
var details: Button
var upgrade: Button
var action: Button
var undo_button: Button
var back: Button
var previous: Button
var following: Button
var page_left: Button
var page_right: Button
var modules: Array[Button] = []
var sockets: Array[Button] = []
var _block: Control
var _history := History.new()
var _stacks := {}
var _order: Array[String] = []
var _start := 0
var _portrait := false
var _top := 0.0
var _heading: Font
var _message := ""
var _time := 0.0
var _warning := false
var _press_cell := -1
var _press_id := ""
var _press_count := -1
var _press_level := -1
var _hints := {}
var _tower: Dictionary
var _phase := ""

class TrayCard extends Button:
	var item := {}
	var source
	func _get_drag_data(_position: Vector2) -> Variant:
		if item.is_empty() or not source.ready_for_edit(): return null
		var token := TextureRect.new()
		token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		token.texture = Icons.icon(item.kind)
		token.size = Vector2(54,54)
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(token)
		token.position = Vector2(10,-64)
		set_drag_preview(holder)
		source._press_cell = -1
		return {"type":"attachment","item_id":str(item.id),"tray":true}

func setup(owner_dock) -> void:
	dock = owner_dock
	run = dock.run
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heading = ThemeDB.fallback_font
	_block = Control.new()
	_block.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_block)
	previous = _target("Previous tower",func(): cycle.emit(-1))
	following = _target("Next tower",func(): cycle.emit(1))
	back = _target("Back to board",go_back)
	details = _target("Targeting, swaps and number upgrades",open_details)
	action = _target("Fit highlighted module",confirm)
	upgrade = _target("Upgrade this tower",buy_level)
	undo_button = _target("Undo last tray edit",undo)
	page_left = _target("Previous modules",func(): _page(-1))
	page_right = _target("More modules",func(): _page(1))
	for i in PAGE:
		var card := _target("Module",_pick.bind(i),true)
		card.gui_input.connect(_motion.bind(i))
		modules.append(card)
		sockets.append(_target("Socket",_return.bind(i)))
	hide()

func _target(title: String, callback: Callable, card := false) -> Button:
	var b: Button = TrayCard.new() if card else Button.new()
	if card: b.source = self
	b.name = title
	b.accessibility_name = title
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.flat = true
	for state in ["normal","pressed","hover","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	b.button_down.connect(func():
		_press_cell = cell
		_press_id = str(b.get_meta("item_id",""))
		_press_count = _tower.attachments.size() if not _tower.is_empty() else -1
		_press_level = int(_tower.get("level",-1))
		queue_redraw())
	b.button_up.connect(queue_redraw)
	b.pressed.connect(func():
		if not ready_for_edit() or cell != _press_cell: return
		if _press_id != str(b.get_meta("item_id","")) or _press_count != _tower.attachments.size() or _press_level != _tower.level: return
		callback.call())
	add_child(b)
	return b

func ready_for_edit() -> bool:
	return visible and dock.tray_active() and cell == dock.selected_cell and run.phase == _phase and is_same(_tower,run.towers.get(cell)) and (not dock.focus_allowed.is_valid() or dock.focus_allowed.call())

func enter(target: int) -> void:
	var opening := not visible
	_phase = run.phase
	cell = target
	_tower = run.towers[target]
	socket = -1
	_time = 0
	show()
	refresh()
	if opening and NAMES.has(run.pinned_kind):
		if selected_kind == run.pinned_kind:
			notify("Pinned · " + NAMES[selected_kind])
		else:
			notify("All %s copies fitted" % NAMES[run.pinned_kind])

func leave() -> void:
	_history.clear()
	_order.clear()
	_stacks.clear()
	_tower = {}
	_phase = ""
	cell = -1
	selected_kind = ""
	_start = 0
	socket = -1
	hide()
	preview_changed.emit(0.0)

func refresh() -> void:
	if not visible or not is_same(_tower,run.towers.get(cell)): return
	_stacks.clear()
	for item: Dictionary in run.items:
		if item.type != "attachment" or not KINDS.has(item.kind): continue
		if not _stacks.has(item.kind): _stacks[item.kind] = []
		_stacks[item.kind].append(item)
	for group: Array in _stacks.values():
		group.sort_custom(func(a,b): return a.power > b.power if a.power != b.power else int(a.id) < int(b.id))
	# Prefer a pin on open. Never override a deliberate change of selection
	# when the player switches towers or undoes an edit.
	if _order.is_empty() and _stacks.has(run.pinned_kind):
		selected_kind = run.pinned_kind
		_order.append(selected_kind)
	# Keep empty cards in place until the player closes the tray. A double
	# tap can never consume the next kind that happens to slide into view.
	for kind: String in KINDS:
		if _stacks.has(kind) and not _order.has(kind): _order.append(kind)
	if selected_kind.is_empty() and not _order.is_empty():
		selected_kind = "frost" if "frost" in _order else _order[0]
	if socket >= _tower.attachments.size(): socket = -1
	for token in ["A","B","X","Y","LB","RB"]:
		_hints[token] = dock._hint(token) if dock.controller_mode else {"A":"Enter","B":"Esc","X":"X","Y":"Y","LB":"Q","RB":"E"}[token]
	_sync()

func _sync() -> void:
	_start = maxi(0,_order.find(selected_kind)) / PAGE * PAGE
	page_left.visible = _order.size() > PAGE
	page_right.visible = page_left.visible
	var used: int = _tower.attachments.size()
	for i in PAGE:
		var slot := sockets[i]
		slot.disabled = i >= used
		var out: Dictionary = {} if slot.disabled else _tower.attachments[i]
		slot.set_meta("item_id",str(out.get("id","")))
		slot.tooltip_text = "" if slot.disabled else "Return %s to Modules" % NAMES[out.kind]
		slot.accessibility_name = "Empty" if slot.disabled else slot.tooltip_text
		var card: TrayCard = modules[i]
		card.visible = _start+i < _order.size()
		card.item = _first(_order[_start+i]) if card.visible else {}
		card.set_meta("item_id",str(card.item.get("id","")))
		card.tooltip_text = "" if card.item.is_empty() else "%s · %s\n%s" % [NAMES[card.item.kind],str(card.item.rarity).capitalize(),Loot.description(card.item)]
		card.accessibility_name = "None left" if card.item.is_empty() else "Fit " + NAMES[card.item.kind]
	undo_button.visible = _history.can_undo(run)
	upgrade.disabled = run.credits < run.upgrade_cost(cell)
	details.tooltip_text = "Targeting, swaps and number upgrades"
	action.set_meta("item_id",str(_tower.attachments[socket].id) if socket >= 0 else str(_first(selected_kind).get("id","")))
	action.accessibility_name = _prompt()[0]
	action.accessibility_description = _navigation_hint()
	var incoming := _first(selected_kind)
	var radius := 0.0
	if socket == -1 and used < PAGE and selected_kind == "range" and not incoming.is_empty():
		radius = minf(4.75,float(run.tower_stats(cell).range)+0.28*float(incoming.power))
	preview_changed.emit(radius)
	_layout()
	queue_redraw()

func _first(kind: String) -> Dictionary:
	if not _stacks.has(kind): return {}
	return _stacks[kind][0]

func _motion(event: InputEvent, i: int) -> void:
	if not event is InputEventMouseMotion or event.relative.is_zero_approx() or event.button_mask != 0: return
	if not ready_for_edit() or _start+i >= _order.size(): return
	if selected_kind != _order[_start+i] or socket >= 0:
		selected_kind = _order[_start+i]
		socket = -1
		_sync()

func _page(step: int) -> void:
	if not ready_for_edit() or _order.size() <= PAGE: return
	var pages := ceili(float(_order.size())/PAGE)
	selected_kind = _order[posmod(_start/PAGE+step,pages)*PAGE]
	socket = -1
	_sync()

func navigate(direction: Vector2i) -> void:
	if not ready_for_edit(): return
	if direction.y < 0:
		if not _tower.attachments.is_empty(): socket = 0
		else: notify("No fitted modules yet")
	elif direction.y > 0:
		if socket < 0:
			open_details()
			return
		socket = -1
	elif socket >= 0:
		socket = posmod(socket+direction.x,_tower.attachments.size())
	elif not _stacks.is_empty():
		var index := _order.find(selected_kind)
		for _i in _order.size():
			index = posmod(index+direction.x,_order.size())
			if _stacks.has(_order[index]): break
		selected_kind = _order[index]
	_sync()

func go_back() -> void:
	if socket >= 0:
		socket = -1
		_sync()
	else: dock.close_panel()

func open_details() -> void:
	if not ready_for_edit(): return
	var target := cell
	dock.open_controller_workshop(target)

func _pick(index: int) -> void:
	if not ready_for_edit() or _start+index >= _order.size(): return
	socket = -1
	selected_kind = _order[_start+index]
	_sync()
	confirm()

func confirm() -> void:
	if not ready_for_edit(): return
	if socket >= 0:
		_return(socket)
		return
	if _tower.attachments.size() >= PAGE:
		notify("Full · Select a fitted module to return it",true)
		return
	var item := _first(selected_kind)
	if item.is_empty():
		notify("No spare modules" if _stacks.is_empty() else "Choose another module",true)
		return
	fit_id(str(item.id))

func fit_id(id: String) -> void:
	if not ready_for_edit(): return
	for item: Dictionary in run.items:
		if str(item.id) != id or item.type != "attachment": continue
		selected_kind = item.kind
		socket = -1
		_edit("equip_item",[cell,id],NAMES[selected_kind]+" fitted")
		return
	notify("Module unavailable",true)

func _return(index: int) -> void:
	if not ready_for_edit() or index < 0 or index >= _tower.attachments.size(): return
	var item: Dictionary = _tower.attachments[index]
	if str(item.id) != str(sockets[index].get_meta("item_id","")): return
	socket = -1
	selected_kind = item.kind
	_edit("unequip_item",[cell,index],NAMES[selected_kind]+" returned")

func buy_level() -> void:
	if not ready_for_edit(): return
	var diff: int = run.upgrade_cost(cell)-run.credits
	if diff > 0:
		notify("Need %d more credits" % diff,true)
		return
	_edit("upgrade_tower",[cell],"Tower %d · Level %d" % [_tower.number,run.tower_stats(cell,1).level])

func _edit(method: String, args: Array, message: String) -> void:
	var result: Dictionary = _history.edit(run,cell,method,args)
	if result.ok: result.message = message
	dock.changed.emit(result)

func undo() -> void:
	if not ready_for_edit() or not _history.can_undo(run): return
	var result: Dictionary = _history.undo(run)
	if result.ok:
		socket = -1
		if result.cell != cell: choose.emit(result.cell)
		result.message = "Undone · Tower %d" % _tower.number
	dock.changed.emit(result)

func notify(message: String, warning := false) -> void:
	_time = 3.8 if warning else 1.25
	_message = message
	_warning = warning
	queue_redraw()

func _process(delta: float) -> void:
	if _time <= 0.0 or not visible: return
	_time -= delta
	if _time < .3: queue_redraw()

func set_area(view: Vector2, portrait: bool) -> Rect2:
	_portrait = portrait
	var unit := minf(view.x / 600.0,view.y / 1066.0) if portrait else minf(view.x / 1280.0,view.y / 800.0)
	scale = Vector2.ONE * unit
	size = view / unit
	_top = size.y - (520.0 if portrait else 244.0)
	if visible: _layout()
	queue_redraw()
	var end_y := _top*unit
	if portrait: return Rect2(0,74*unit,view.x,end_y-145*unit)
	return Rect2(0,0,view.x,end_y)

func _layout() -> void:
	var w := size.x
	var mid := w * .5
	var y := _top
	_block.position = Vector2(0,y)
	_block.size = Vector2(w,size.y-y)
	var l := mid-640
	var base := mid-300
	var origin := base+166 if _portrait else l+17
	for i in PAGE:
		_rect(sockets[i],origin+i*(73 if _portrait else 61),y+(28 if _portrait else 161),65 if _portrait else 53,65 if _portrait else 53)
	var count := mini(PAGE,_order.size()-_start)
	var span := 102 if page_left.visible else (114 if _portrait else 118)
	for i in PAGE:
		_rect(modules[i],mid+(i-count*.5)*span+5,y+(197 if _portrait else 73),span-10,130)
	_rect(action,mid-275,y+(124 if _portrait else 8),550,54)
	for arrow in [page_left,page_right]:
		_rect(arrow,mid+(-298 if arrow==page_left else 257),y+(222 if _portrait else 101),41,90)
	_rect(upgrade,base+18 if _portrait else l+971,y+(363 if _portrait else 30),310 if _portrait else 288,73)
	var center := mid if _portrait else l+1115
	var spread := 279 if _portrait else 143
	_rect(previous,center-spread,y+(451 if _portrait else 156),90 if _portrait else 71,57)
	_rect(following,center+spread-(90 if _portrait else 71),previous.position.y,previous.size.x,57)
	_rect(back,w-137,y-68,115,50)
	_rect(details,w-306,y-68,158,50)
	_rect(undo_button,22,y-68,128,50)

func _rect(node: Control, x: float, y: float, width: float, height: float) -> void:
	node.position = Vector2(x,y)
	node.size = Vector2(width,height)

func _prompt() -> Array:
	if socket >= 0:
		var old: Dictionary = _tower.attachments[socket]
		return ["Return "+NAMES[old.kind],Preview.compare(run,cell,socket,{})[0],GOLD]
	if _tower.attachments.size() >= PAGE:
		return ["All five fitted","↑  Choose one to return",GOLD]
	if _stacks.is_empty(): return ["No spare modules","Open chests for more",MUTED]
	var item := _first(selected_kind)
	if item.is_empty(): return [NAMES[selected_kind]+" used up","←  Choose another  →",MUTED]
	var copy: Dictionary = _tower.duplicate()
	copy.attachments = _tower.attachments.duplicate()
	copy.attachments.append(item)
	var before: Dictionary = run.tower_stats(cell)
	var after: Dictionary = run._stats_for_tower(copy)
	var kind := selected_kind
	var detail := ""
	var power: float = after.effects[kind]
	match kind:
		"rapid": detail = "%.2f → %.2f shots/s" % [before.attack_speed,after.attack_speed]
		"range": detail = "%.2f → %.2f tiles" % [before.range,after.range]
		"power": detail = "%.1f → %.1f damage" % [before.damage,after.damage]
		"frost": detail = "%d%% slow · 2s" % roundi(minf(70,18*power))
		"electric": detail = "%d jumps · %.1f first hit" % [mini(7,1+floori(power)),after.damage*minf(1,.3+.12*power)]
		"venom": detail = "%.1f damage/s · 3s" % (after.damage*.30*power)
		"blast": detail = "%d%% splash" % roundi(minf(300,35*power))
		"gravity": detail = "%.2f tile pull" % minf(.8,.14*power)
		"nova": detail = "%d%% pulse" % roundi(minf(250,20*power))
	if before.effects.has(kind) and kind in ["frost","gravity","blast","nova","range"]:
		if Preview._value(run,cell,before,kind) == Preview._value(run,cell,after,kind) and (kind != "range" or before.range == after.range):
			detail = "Already at cap"
	return ["Fit "+NAMES[kind],detail,Color(Loot.KIND_COLORS[kind])]

func _box(rect: Rect2, bg: Color, line: Color, rounding := 10, width := 1, glow := false) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = line
	style.set_border_width_all(width)
	style.set_corner_radius_all(rounding)
	if glow:
		style.shadow_size = 10
		style.shadow_color = Color(MINT,.36)
	draw_style_box(style,rect)

func _text(value: String, rect: Rect2, px: int, color := TEXT, align := HORIZONTAL_ALIGNMENT_CENTER, bold := true) -> void:
	var font: Font = _heading if bold else ThemeDB.fallback_font
	while px > 12 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > rect.size.x:
		px -= 1
	var baseline := rect.position + Vector2(0, (rect.size.y-font.get_height(px))*.5+font.get_ascent(px))
	if bold and px >= 18:
		draw_string(font,baseline.round()+Vector2(1,0),value,align,rect.size.x,px,Color(color,.78))
	draw_string(font,baseline.round(),value,align,rect.size.x,px,color)

func _small(b: Button, title: String) -> void:
	if not b.visible: return
	var r := b.get_rect()
	_box(r,Color("234655") if b.is_hovered() else Color("102431f5"),MINT if b.is_hovered() else Color("49687a"),10)
	_text(title,r.grow(-5),20 if _portrait else 18)

func _navigation_hint() -> String:
	var fitted: int = _tower.attachments.size()
	if socket >= 0:
		return "← →  Choose fitted module     ↓  Back" if fitted > 1 else "↓  Back to modules"
	if fitted == PAGE or (_stacks.is_empty() and fitted > 0):
		return "↑  Select a fitted module"
	if _stacks.size() > 1 or (not _stacks.is_empty() and not _stacks.has(selected_kind)):
		return "← →  Change module"
	if _stacks.size() == 1:
		return "↑  View fitted modules" if fitted and _portrait else ""
	return ""

func _draw_navigation(mid: float, y: float) -> void:
	var hint := _navigation_hint()
	if hint.is_empty(): return
	var device := "D-pad" if dock.controller_mode else "Arrows"
	var width := _heading.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x + 6
	var badge := Rect2(mid-(width+97)*.5,y+4,84,28)
	_box(badge,MINT,Color.TRANSPARENT,7,0)
	_text(device,badge,18,INK)
	_text(hint,Rect2(badge.end.x+13,y,width,36),20,TEXT)

func _draw() -> void:
	if not visible or _tower.is_empty() or not run.towers.has(cell): return
	var w := size.x
	var mid := w*.5
	var y := _top
	var left := mid-640.0
	var center := mid if _portrait else left+1115
	var num: int = _tower.number
	var stats: Dictionary = run.tower_stats(cell)
	var price: int = run.upgrade_cost(cell)
	_text("ROUND %d" % run.round_no,Rect2(26,14,265,48),34,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	_text("BATTLE PAUSED" if _phase == "battle" else "PREPARE",Rect2(27,60,235,31),22,MINT,HORIZONTAL_ALIGNMENT_LEFT)
	var cash := str(run.credits)
	var cw := minf(200,_heading.get_string_size(cash,HORIZONTAL_ALIGNMENT_RIGHT,-1,34).x+5)
	draw_texture_rect(Icons.icon("credit"),Rect2(w-cw-76,16,42,42),false)
	_text(cash,Rect2(w-cw-26,12,cw,50),34,TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
	_small(undo_button,_hints.X+"   Undo")
	_small(details,"Details" if socket >= 0 else "↓   Details")
	_small(back,_hints.B+"   Back")
	if _time > 0:
		var max_width := minf(435, w-50) if _portrait else 455.0
		var message_width := clampf(_heading.get_string_size(_message,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x + 56,190,max_width)
		var r := Rect2(mid-message_width*.5,100 if _portrait else y-67,message_width,45)
		var tone := GOLD if _warning else MINT
		_box(r,Color("071b25f8"),tone,22)
		_text(_message,r.grow(-9),19,TEXT)
	draw_rect(Rect2(0,y,w,size.y-y),Color("0c1e2a"))
	draw_rect(Rect2(0,y,w,3),MINT)
	if not _portrait:
		for x in [left+332,left+948]:
			draw_line(Vector2(x,y+22),Vector2(x,size.y-21),Color("3c5c68"),1.5)
	var base := mid-300 if _portrait else left
	var digit_rect := Rect2(base+16,y+14,60,91) if _portrait else Rect2(base+18,y+28,77,99)
	_text(str(num),digit_rect,74 if _portrait else 88,run.color_for(num))
	var x0 := digit_rect.end.x+12
	if _portrait:
		_text("R%d C%d" % [cell/9+1,cell%9+1],Rect2(x0,y+24,76,35),19)
		_text("Lv %d" % stats.level,Rect2(x0,y+59,76,35),20,MUTED)
	else:
		draw_line(Vector2(x0,y+38),Vector2(x0,y+118),Color("4d7686"),2)
		_text("Tower %d" % num,Rect2(x0+16,y+34,192,43),31,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
		_text("R%d · C%d   /   Lv %d" % [cell/9+1,cell%9+1,stats.level],Rect2(x0+16,y+79,196,37),20,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	if not _portrait and not _tower.attachments.is_empty():
		var hint := "Fitted modules" if socket >= 0 else "↑  Fitted modules" if dock.controller_mode else "Click a module to return it"
		_text(hint,Rect2(base+18,y+123,292,32),17,MINT if socket >= 0 else MUTED)
	for i in PAGE:
		var r := sockets[i].get_rect()
		var filled: bool = i < _tower.attachments.size()
		var hot: bool = socket == i or (filled and sockets[i].is_hovered())
		var edge := GOLD if hot else MINT if i == _tower.attachments.size() else Color("48677a")
		_box(r,Color("243c51") if filled else Color("081621"),edge,9,2,hot)
		if filled: draw_texture_rect(Icons.icon(_tower.attachments[i].kind),r.grow(-5),false)
		elif i == _tower.attachments.size(): draw_circle(r.get_center(),4,MINT)
	var prompt := _prompt()
	var pos := action.get_rect()
	var has_action: bool = socket >= 0 or (_tower.attachments.size()<PAGE and not _first(selected_kind).is_empty())
	var title: String = prompt[0]
	var lead := clampf(_heading.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x,130,250)
	var effect := minf(518-lead,_heading.get_string_size(prompt[1],HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+10)
	var key_width := (41 if _hints.A.length() == 1 else 75) if has_action else 0
	var start := mid-(lead+effect+14+key_width)*.5
	if has_action:
		var face := Rect2(start,pos.get_center().y-17,key_width-7,34)
		_box(face,MINT,Color.TRANSPARENT,17,0)
		_text(_hints.A,face,22 if key_width==41 else 18,INK)
		start += key_width
	_text(title,Rect2(start,pos.position.y,lead,pos.size.y),25,MINT if has_action else TEXT)
	_text(prompt[1],Rect2(start+lead+14,pos.position.y,effect,pos.size.y),21,prompt[2])
	_small(page_left,"‹")
	_small(page_right,"›")
	if _order.is_empty():
		_text("Return a fitted module to reuse it." if not _tower.attachments.is_empty() else "Upgrade with credits, or switch towers.",Rect2(mid-272,pos.end.y+35,544,55),21,MUTED)
	for i in PAGE:
		if modules[i].visible: _card(i)
	_draw_navigation(mid,y+(327 if _portrait else 204))
	var up := upgrade.get_rect()
	var paint := Color("324553") if upgrade.disabled else Color("ffd088") if upgrade.is_hovered() else GOLD
	_box(Rect2(up.position+Vector2(0,4),up.size),Color("0a1422") if upgrade.disabled else Color("a56534"),Color.TRANSPARENT,14,0)
	_box(up,paint,Color("4b6875") if upgrade.disabled else Color("ffdaa2"),14,2)
	var key := Rect2(up.position+Vector2(15,19),Vector2(36,36))
	_box(key,INK,Color.TRANSPARENT,18,0)
	_text(_hints.Y,key.grow(-2),21,MUTED if upgrade.disabled else GOLD)
	_text("Upgrade  %d" % price,Rect2(up.position+Vector2(58,0),up.size-Vector2(111,0)),24,MUTED if upgrade.disabled else INK)
	draw_texture_rect(Icons.icon("credit"),Rect2(up.end.x-46,up.position.y+20,33,33),false)
	var delta := "%.1f → %.1f damage" % [stats.damage,run.tower_stats(cell,1).damage]
	if upgrade.disabled: delta = "Need %d more credits" % (price-run.credits)
	_text(delta,Rect2(up.end.x+6,y+364,243,74) if _portrait else Rect2(center-151,y+106,302,48),20 if _portrait else 21,GOLD if upgrade.disabled else TEXT)
	_small(previous,"‹ "+_hints.LB)
	_small(following,_hints.RB+" ›")
	_text("Switch tower",Rect2(previous.get_rect().end.x+6,previous.position.y,following.position.x-previous.get_rect().end.x-12,57),23 if _portrait else 18,MUTED)

func _card(i: int) -> void:
	var r := modules[i].get_rect()
	var kind: String = _order[_start+i]
	var selected := kind == selected_kind and socket < 0
	var tint := Color(Loot.KIND_COLORS[kind])
	var item := _first(kind)
	var available := not item.is_empty()
	var bg := Color("163d37") if selected else Color("10202e").lerp(tint,.09)
	var outline := Color("e1fff4") if selected else Color("223748").lerp(tint,.35)
	_box(r,bg,outline,14,3 if selected else 2,selected)
	if selected:
		var tip := Vector2(r.get_center().x,r.position.y-6)
		draw_colored_polygon(PackedVector2Array([tip+Vector2(-11,0),tip+Vector2(11,0),tip+Vector2(0,13)]),TEXT)
	var side := minf(68,r.size.x-16)
	draw_texture_rect(Icons.icon(kind),Rect2(r.get_center().x-side*.5,r.position.y+25,side,side),false,Color.WHITE if available else Color(1,1,1,.30))
	_text(NAMES[kind],Rect2(r.position.x+4,r.end.y-36,r.size.x-8,29),20,TEXT if available else MUTED)
	var num := Rect2(r.end.x-40,r.position.y+6,33,21)
	_box(num,Color("071621"),Color.TRANSPARENT,6,0)
	_text("×%d" % _stacks.get(kind,[]).size(),num,14)
	if kind == run.pinned_kind:
		# A small mint pin beside the rarity pips remains visible even when
		# navigating to a different effect or after fitting the last copy.
		var head := Vector2(r.end.x-49, r.position.y+14)
		draw_circle(head,5,MINT)
		draw_line(head,head+Vector2(0,10),MINT,2.0)
		draw_circle(head,1.8,INK)
	if available:
		var tier := Loot.rarity_index(item.rarity)
		for k in tier+1:
			draw_rect(Rect2(r.position.x+8+6*k,r.position.y+14,4,8),Loot.rarity_color(item.rarity))
