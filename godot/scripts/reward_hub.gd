extends Control
## The between-wave screen owns a single set of inputs. Switching tabs never
## opens gear on a tower that is about to be reset or spends a currency.
const Paint = preload("res://scripts/reward_paint.gd")
const Modules = preload("res://scripts/reward_modules.gd")
const Slots = preload("res://scripts/reward_slots.gd")
const DESIGN := Vector2(1280,800)
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const TABS := ["Rewards","Modules","Lucky Slots"]
const TAB_RECTS := [Rect2(83,0,134,87),Rect2(217,0,134,87),Rect2(351,0,166,87)]
const LB := Rect2(25,21,50,46)
const RB := Rect2(523,21,50,46)
const OPTIONS := Rect2(596,18,164,52)
const PRIMARY := Rect2(970,711,267,64)
const SECONDARY := Rect2(702,711,251,64)
const BUTTONS := {"confirm":"a","cancel":"b","gear":"x","advance":"y","previous":"lb","next":"rb","pause":"options","help":"options"}
const KEYS := {KEY_A:"a",KEY_B:"b",KEY_X:"x",KEY_Y:"y",KEY_D:"lt",KEY_ENTER:"a",KEY_KP_ENTER:"a",KEY_SPACE:"a",KEY_ESCAPE:"b",KEY_Q:"lb",KEY_E:"rb",KEY_TAB:"rb",KEY_P:"options",KEY_F1:"options"}
const MOVES := {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
signal play
signal options
signal changed(result: Dictionary)
signal tick
var run
var modules := Modules.new()
var slots := Slots.new()
var page := 0
var rewards: Array = []
var selected: Array = []
var focus_idx := -1
var rematch := false
var in_round := false
var reduced_motion := false
var hints: Dictionary = {}
var save_warning := false
var _paint: Paint
var _start := 0
var _hover := ""
var _pressed := ""
var _elapsed := 0.0
var _hint := ""
var _hint_time := 0.0
var _edited_batch := false

func setup(model, trial: bool, initial: Array, tab: int) -> void:
	run = model
	name = "WaveRewards"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	rematch = trial
	rewards = initial.duplicate(true)
	modules.rematch = trial
	modules.in_round = in_round
	modules.hints = hints
	_paint = Paint.new(self)
	if rewards.is_empty(): _plan()
	mouse_exited.connect(func(): _set_hover(""))
	_tab(tab)

func _plan() -> void:
	_edited_batch = false
	selected = run.chest_open_plan().ids.duplicate()
	_start = 0
	focus_idx = -1

func _count() -> int:
	return run.chests.size() if rewards.is_empty() else rewards.size()

func _visible_count() -> int:
	return clampi(_count()-_start,0,4)

func _cost() -> int:
	var cost := 0
	for chest in run.chests:
		if chest.id in selected: cost += int(chest.cost)
	return cost

func _fresh_items() -> Array:
	var result := rewards.duplicate()
	for spin: Dictionary in run.slot_history:
		if not spin.item.is_empty(): result.append(spin.item)
	return result

func _tab(index: int) -> void:
	var previous := page
	page = posmod(index,3)
	_pressed = ""
	_set_hover("")
	focus_idx = -1
	_hint_time = 0.0
	if page == 1:
		modules.refresh(run,_fresh_items())
		modules.activate("modules")
	elif page == 2:
		slots.setup(run,reduced_motion)
	_elapsed = 10.0 if reduced_motion or (page == 0 and previous != 0) else 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion(): return
	var before := _elapsed
	_elapsed += delta
	if _hint_time > 0.0:
		_hint_time -= delta
		if _hint_time <= 0.0: queue_redraw()
	if page == 2:
		if slots.update(delta): queue_redraw()
	elif before < 1.35:
		queue_redraw()

func _note(message: String) -> void:
	_hint = message
	_hint_time = 2.5
	queue_redraw()

func _commit(result: Dictionary) -> bool:
	if not result.ok:
		_note(result.get("message","Unavailable."))
		return false
	changed.emit(result)
	return true

func _open() -> void:
	if not _show_batch(): return
	if not rewards.is_empty():
		if not run.chests.is_empty():
			rewards = []
			_plan()
		return
	if selected.is_empty():
		_note("Select an affordable chest, or save your fragments.")
		return
	var result: Dictionary = run.open_selected_chests(selected)
	if not _commit(result): return
	rewards = result.rewards.duplicate(true)
	selected.clear()
	_start = 0
	focus_idx = -1
	_elapsed = 10.0 if reduced_motion else 0.0

func _card(index: int) -> void:
	if index < 0 or index >= _count(): return
	if not rewards.is_empty():
		var kind := str(rewards[index].kind)
		_tab(1)
		modules.inspect(kind)
		return
	var chest: Dictionary = run.chests[index]
	if chest.id in selected:
		selected.erase(chest.id)
		_edited_batch = true
	elif _cost()+int(chest.cost) <= run.fragments:
		selected.append(chest.id)
		_edited_batch = true
	elif int(chest.cost) > run.fragments:
		_note("Collect %d more fragments for this chest." % (int(chest.cost)-int(run.fragments)))
	else: _note("Deselect another chest to free up fragments.")

func _module_action(command: String) -> void:
	var result := modules.activate(command)
	if result == "rewards":
		if in_round: options.emit()
		else: _tab(0)
	elif result.begins_with("pin:"):
		if _commit(run.set_pinned_kind(result.trim_prefix("pin:"))):
			modules.refresh(run,_fresh_items())
	elif result.begins_with("use:"):
		if _commit(run.use_item(result.trim_prefix("use:"))):
			modules.refresh(run,_fresh_items())

func navigate(dir: Vector2i) -> void:
	if is_queued_for_deletion(): return
	_set_hover("")
	_hint_time = 0.0
	if page == 1: modules.navigate(dir)
	elif page == 2: slots.move(dir)
	elif dir.y > 0: focus_idx = -1
	elif _count() > 0:
		if focus_idx < 0: focus_idx = _start
		else: focus_idx = posmod(focus_idx + dir.x,_count())
		_start = (focus_idx / 4)*4
	queue_redraw()

func handle_key(event: InputEventKey) -> void:
	if not event.pressed: return
	if MOVES.has(event.keycode): navigate(MOVES[event.keycode])
	elif event.echo: return
	elif KEYS.has(event.keycode): act(KEYS[event.keycode])
	elif event.keycode >= KEY_1 and event.keycode <= KEY_9: act(str(event.keycode-KEY_0))

func act(command: String) -> void:
	if command.is_empty() or is_queued_for_deletion() or (not in_round and run.phase != "loot"): return
	_hint_time = 0.0
	_pressed = ""
	_set_hover("")
	queue_redraw()
	if page == 2 and slots.busy():
		slots.finish()
		# No second payment or accidental advance when fast-forwarding.
		if command not in ["b","lb","rb","tab0","tab1","options"]: return
	if page != 2 or command not in ["a","lever","finish"]: tick.emit()
	if in_round:
		if command in ["options","play","y"]: play.emit()
		elif command in ["lb","rb"]: _module_action("x")
		else: _module_action(command)
		return
	match command:
		"options": options.emit(); return
		"lb": _tab(page-1); return
		"rb": _tab(page+1); return
		"tab0","tab1","tab2": _tab(int(command.right(1))); return
		"play": play.emit(); return
	if page == 1:
		if command == "y": play.emit()
		else: _module_action(command)
	elif page == 2:
		match command:
			"b": _tab(0)
			"y": play.emit()
			"x":
				var prize := slots.current()
				if prize.is_empty(): return
				if not prize.item.is_empty():
					_tab(1)
					modules.inspect(prize.item.kind)
				elif prize.fragments:
					_tab(0)
					if not run.chests.is_empty() and not rewards.is_empty():
						rewards = []
						_plan()
			"a","lever":
				if slots.disabled() or slots.locked(): return
				var result := slots.spin()
				if _commit(result) and result.fragments and rewards.is_empty() and not _edited_batch:
					# A fragment prize can make a previously sealed chest affordable.
					_plan()
			_:
				if command.begins_with("ticket:"): slots.see(int(command.trim_prefix("ticket:")))
	else:
		match command:
			"a":
				if focus_idx < 0: play.emit()
				else: _card(focus_idx)
			"b":
				if focus_idx >= 0: focus_idx = -1
				else: options.emit()
			"x": _open()
			"y": _tab(1)
			"prev","next":
				_start = clampi(_start+(-4 if command == "prev" else 4),0,maxi(0,(_count()-1)/4*4))
				focus_idx = -1
			_:
				if command.begins_with("card:"):
					focus_idx = -1
					_card(int(command.trim_prefix("card:")))

func _scale_factor() -> float:
	return minf(size.x/DESIGN.x,size.y/DESIGN.y)

func _hit(point: Vector2) -> String:
	var factor := _scale_factor()
	if factor <= 0.0: return ""
	var pos := (point-size*0.5)/factor+DESIGN*0.5
	if in_round:
		if SECONDARY.has_point(pos): return "b"
		if PRIMARY.has_point(pos): return "play"
		return modules.hit(pos)
	if LB.has_point(pos): return "lb"
	if RB.has_point(pos): return "rb"
	if OPTIONS.has_point(pos): return "options"
	for i in TAB_RECTS.size():
		if TAB_RECTS[i].has_point(pos): return "tab"+str(i)
	if page == 1:
		if SECONDARY.has_point(pos): return "b"
		if PRIMARY.has_point(pos): return "play"
		return modules.hit(pos)
	if page == 2:
		if SLOT_SECONDARY.has_point(pos): return "b"
		if SLOT_PLAY.has_point(pos) and not slots.busy(): return "play"
		if SLOT_PRIMARY.has_point(pos) and not slots.disabled():
			return "finish" if slots.busy() else "a"
		var id := slots.hit(pos)
		return "finish" if id == "lever" and slots.busy() else id
	if PRIMARY.has_point(pos): return "a" if page == 0 and focus_idx >= 0 else "play"
	if SECONDARY.has_point(pos):
		if _show_batch(): return "x" if not rewards.is_empty() or not selected.is_empty() else ""
		return "y"
	if Paint.prev_rect().has_point(pos) and _start > 0: return "prev"
	if Paint.next_rect().has_point(pos) and _start+4 < _count(): return "next"
	for i in _visible_count():
		if Paint.reward_rect(i,_visible_count()).has_point(pos): return "card:"+str(i+_start)
	return ""

func _set_hover(id: String) -> void:
	if _hover == id: return
	_hover = id
	slots.hover = id if page == 2 else ""
	modules.hover = id if page == 1 else ""
	mouse_default_cursor_shape = CURSOR_ARROW if id.is_empty() else CURSOR_POINTING_HAND
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover(_hit(event.position))
	elif event is InputEventMouseButton:
		accept_event()
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			act("b")
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var code := _hit(event.position)
			if event.pressed: _pressed = code
			else:
				if code == _pressed: act(code)
				_pressed = ""
			queue_redraw()
		elif event.pressed and page == 0 and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			act("prev" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "next")

func _draw() -> void:
	if _paint == null: return
	var factor := _scale_factor()
	if factor <= 0: return
	draw_rect(Rect2(Vector2.ZERO,size),Paint.INK)
	draw_set_transform((size-DESIGN*factor)*0.5,0,Vector2.ONE*factor)
	_paint.bg()
	_header()
	if page == 0:
		var data := {"round":run.round_no,"credits":run.last_wave_bonus,"damage":run.wave_damage,
			"fragments":run.fragments,"chests":run.chests,"selected":selected,"rewards":rewards,
			"start":_start,"time":_elapsed,"focus":focus_idx-_start if focus_idx >= 0 else -1,
			"hover":int(_hover.trim_prefix("card:"))-_start if _hover.begins_with("card:") else -1}
		if run.wild_tier() > 0: data.subtitle = "%d damage  ·  %s" % [run.wave_damage,run.wild_rating()]
		_paint.rewards(data)
	elif page == 1: modules.draw(_paint)
	else: slots.draw(_paint,hints)
	_footer()
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _header() -> void:
	var p := _paint
	draw_rect(Rect2(0,0,1280,88),Color("0a1823"))
	draw_rect(Rect2(0,86,1280,2),Color("283c4d"))
	_stat(781,"vitality","CORE","%d/%d" % [run.health,run.max_health])
	_stat(941,"credit","CREDITS",str(slots.visible_credits() if page == 2 else run.credits))
	_stat(1093,"fragment","FRAGMENTS",str(slots.visible_fragments() if page == 2 else run.fragments))
	if in_round:
		p.text(Rect2(52,0,600,88),"Inventory    /    "+str(run.phase).capitalize(),24,Paint.MINT)
		return
	for i in TABS.size():
		var rect: Rect2 = TAB_RECTS[i]
		if page == i:
			draw_rect(rect,Color("85f5ca0a"))
			p.panel(Rect2(rect.position.x+12,84,rect.size.x-24,4),Paint.MINT,Color.TRANSPARENT,2)
		p.text(rect.grow(-7),TABS[i],22,Paint.MINT if page==i else Paint.TEXT if _hover=="tab"+str(i) else Paint.MUTED,CENTER)
	for id: String in ["lb","rb"]:
		var box := LB if id == "lb" else RB
		p.panel(box,Color("18313e"),Paint.MINT if _hover==id else Color("385263"),10)
		p.text(box.grow(-3),str(hints.get(id.to_upper(),id.to_upper())),18,Paint.TEXT,CENTER)
	p.panel(OPTIONS,Color("132835"),Paint.MINT if _hover=="options" else Color("355464"),11)
	p.text(OPTIONS.grow(-5),"%s  ·  Options" % hints.get("Start","Start"),17,Paint.TEXT,CENTER)

func _stat(x: int, icon: String, label: String, value: String) -> void:
	_paint.art(Rect2(x,22,44,44),icon)
	_paint.text(Rect2(x+50,16,105,21),label,13,Paint.MUTED)
	_paint.text(Rect2(x+50,35,100,36),value,23)

func _button(rect: Rect2, id: String, key: String, title: String, fill := Color("18313e"), icon := "", disabled := false) -> void:
	var hot := id == _hover and not disabled
	var accent := fill == Paint.GOLD or fill == Paint.MINT
	var tone := fill.lightened(0.11) if hot else fill
	if disabled: tone = Color("243543")
	var rim := Paint.TEXT if hot else tone.lightened(0.31 if accent else 0.17)
	_paint.panel(Rect2(rect.position+Vector2(0,4),rect.size),tone.darkened(0.55),Color.TRANSPARENT,14)
	if id == _pressed: rect.position.y += 2
	_paint.panel(rect,tone,rim,14)
	var glyph := str(hints.get(key,key))
	_paint.key(rect.position+Vector2(35,32),glyph,30 if glyph.length()==1 else 25)
	var copy := Rect2(rect.position+Vector2(63,0),rect.size-Vector2(79,0))
	if not icon.is_empty():
		copy.size.x -= 38
		_paint.art(Rect2(rect.end.x-49,rect.position.y+15,34,34),icon)
	_paint.text(copy,title,22,Paint.MUTED if disabled else Paint.INK if accent else Paint.TEXT,CENTER)

func _show_batch() -> bool:
	return not run.chests.is_empty() and run.chest_open_plan().count > 0

const SLOT_PRIMARY := Rect2(962,711,275,64)
const SLOT_SECONDARY := Rect2(498,711,196,64)
const SLOT_PLAY := Rect2(711,711,234,64)

func _footer() -> void:
	draw_rect(Rect2(0,688,1280,112),Color("0a1b27"))
	draw_rect(Rect2(0,688,1280,2),Color("325261"))
	var caption := ""
	var note := ""
	var next := "Back to board" if in_round else "Rematch" if rematch else "Play round %d" % (run.round_no+1)
	match page:
		0:
			if rewards.is_empty():
				caption = "Unopened chests carry over." if not run.chests.is_empty() else "Your defense is ready."
				note = "D-pad selects  ·  %s toggles  ·  Down to continue" % hints.get("A","A") if focus_idx >= 0 else "Tap a chest or use the D-pad to change the batch."
				if run.chests.is_empty(): note = "Choose a module to pin for your next defense."
				elif not _show_batch(): note = "Save up fragments or pin a module for Quick Tray."
			else:
				var count := rewards.filter(func(it): return it.type == "attachment").size()
				var boosts := rewards.size()-count
				var groups := PackedStringArray()
				if count > 0: groups.append("%d module%s" % [count,"" if count==1 else "s"])
				if boosts > 0: groups.append("%d boost%s" % [boosts,"" if boosts==1 else "s"])
				caption = "  ·  ".join(groups)
				note = "Press Down to continue." if focus_idx >= 0 else "Tap a reward or use the D-pad to inspect it."
			if _show_batch():
				if rewards.is_empty(): _button(SECONDARY,"x","X","Open %d  ·  %d" % [selected.size(),_cost()],Paint.GOLD,"fragment",selected.is_empty())
				else: _button(SECONDARY,"x","X","Chests")
			else: _button(SECONDARY,"y","Y","Modules")
			if focus_idx >= 0:
				_button(PRIMARY,"a","A","Toggle chest" if rewards.is_empty() else "Inspect",Paint.MINT)
			else: _button(PRIMARY,"play","A",next,Paint.MINT)
		1:
			var info := modules.footer()
			caption = info.caption
			note = info.note
			_button(SECONDARY,"b","B","Back" if modules.details else "Fitting" if in_round else "Rewards")
			_button(PRIMARY,"play","Y",next,Paint.MINT)
		2:
			var info := slots.footer()
			caption = info.caption
			note = info.note
			_button(SLOT_SECONDARY,"b","B","Rewards")
			_button(SLOT_PLAY,"play","Y",next,Paint.MINT if slots.disabled() else Color("18313e"),"",slots.busy())
			_button(SLOT_PRIMARY,"finish" if slots.busy() else "a","A",info.primary,Paint.GOLD,"" if slots.busy() or slots.disabled() else "credit",slots.disabled())
	var w := 423 if page == 2 else 620
	_paint.text(Rect2(49,706,w,36),caption,21)
	if save_warning: note = "Progress not saved. Open the menu to retry."
	elif _hint_time > 0.0: note = _hint
	_paint.text(Rect2(49,741,w,36),note,18,Paint.GOLD if save_warning or _hint_time>0.0 else Paint.MUTED,HORIZONTAL_ALIGNMENT_LEFT,false)
