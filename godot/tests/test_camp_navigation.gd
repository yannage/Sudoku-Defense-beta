extends SceneTree
## Camp upgrades and the free Lucky Slots handoff use the real dock and economy.
const Run = preload("res://scripts/run.gd")
const Dock = preload("res://scripts/dock.gd")
var slot_requests := 0
var checks := 0
var failures := 0
var run
var dock

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count := 5) -> void:
	for i in count: await process_frame

func by_id(id: String) -> Button:
	for b in dock._shell.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.get_meta("focus_id","") == id: return b
	return null

func focus_id() -> String:
	var focus := root.gui_get_focus_owner()
	return str(focus.get_meta("focus_id","")) if focus != null else ""

func activate(id: String, pointer := false) -> void:
	var b := by_id(id)
	check(b != null and not b.disabled, id+" must be available")
	if b == null or b.disabled: return
	if pointer:
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = b.get_global_rect().get_center()
			event.global_position = event.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			Input.parse_input_event(event)
			await frames(2)
	else:
		b.grab_focus()
		b.pressed.emit()
	await frames()

func text_contains(needle: String) -> bool:
	for label in dock._shell.find_children("*","Label",true,false):
		if needle in label.text: return true
	return false

func fits(stage: String, no_scroll := true) -> void:
	var scroll: Rect2 = dock._scroll.get_global_rect()
	if no_scroll:
		check(not dock._scroll.get_v_scroll_bar().visible,stage+" should fit without scrolling at Deck resolution")
	for child in dock._scroll.find_children("*","Control",true,false):
		if not child.is_visible_in_tree() or not (child is Button or child is Label): continue
		var box: Rect2 = child.get_global_rect()
		var extent := scroll.grow(2)
		if no_scroll: check(extent.encloses(box),stage+" clipped "+child.text+" "+str(box)+" vs "+str(extent))
		else: check(extent.position.x <= box.position.x and extent.end.x >= box.end.x,stage+" horizontal overflow on "+child.text)
		var owner: Node = child.get_parent()
		while owner != dock._scroll and owner != null:
			if owner is Button:
				check(owner.get_global_rect().grow(1).encloses(box),stage+" text outside action "+child.text)
			owner = owner.get_parent()
	var selected := root.gui_get_focus_owner()
	var bounds: Rect2 = dock._shell.get_global_rect() if focus_id() == "close" else scroll
	check(is_instance_valid(selected) and bounds.grow(2).encloses(selected.get_global_rect()),stage+" controller focus visible "+focus_id())

func exercise() -> void:
	root.size = Vector2i(1280,800)
	root.content_scale_size = root.size
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	run = Run.new()
	run.new_run(2046,{"mode":"campaign"})
	run.phase = "loot"
	run.credits = 500
	run.fragments = 200
	dock = Dock.new()
	root.add_child(dock)
	dock.setup(run)
	dock.set_layout(Vector2(root.size),false,600.0)
	dock.set_controller_mode(true)
	dock.changed.connect(func(_result): dock.refresh())
	dock.lucky_slots_requested.connect(func(): slot_requests += 1)
	dock.open_panel("camp")
	await frames()
	fits("Camp")
	check(focus_id() == "passive:power" and slot_requests == 0,"Run upgrades come first")
	check(text_contains("Lucky Slots") and text_contains("10 credits per spin") and text_contains("3 spins left"),"Camp advertises the price before opening the reels")
	await activate("passive:power",true)
	check(run.credits == 440 and run.passives.power == 1 and run.fragments == 200,"Pointer buys exactly one run upgrade")
	var before: Dictionary = run.save_data()
	await activate("camp:slots",true)
	check(slot_requests == 1 and run.save_data() == before,"Opening the slot screen by pointer never mutates the run")
	dock.set_reduced_motion(true)
	run.passives = {"power":10,"salvage":10,"vitality":10}
	run.credits = 7000
	dock.open_panel("camp")
	await frames()
	fits("Late run")
	run.passives = {"power":0,"salvage":0,"vitality":0}
	for phase in ["prep","battle"]:
		run.phase = phase
		run.credits = 100
		dock.open_panel("camp")
		await frames()
		fits("Locked Camp")
		for id in ["passive:power","passive:salvage","passive:vitality","camp:slots"]:
			check(by_id(id) != null and by_id(id).disabled,id + " is unavailable before the wave ends")
		check(run.credits == 100 and slot_requests == 1,"Opening Camp during "+phase+" cannot spend or spin")
	run.phase = "loot"
	run.credits = 9
	dock.open_panel("camp")
	await frames()
	fits("Low credits")
	check(text_contains("Need 1 more"),"The extra credit needed appears before viewing the reels")
	check(focus_id() == "camp:slots","When no upgrades are affordable, the reels remain reachable")
	await activate("camp:slots")
	check(slot_requests == 2 and run.credits == 9,"Opening slots with insufficient credits never charges")
	run.credits = 500
	root.size = Vector2i(600,1066)
	root.content_scale_size = root.size
	dock.set_layout(Vector2(root.size),true,600.0)
	dock.open_panel("camp")
	await frames()
	fits("Portrait",false)
	await activate("camp:slots")
	check(slot_requests == 3 and run.credits == 500,"Portrait Camp offers the same slot screen")
	for remaining in ["2 spins left","1 spin left","All spins used"]:
		check(run.spin_slots().ok,"Camp can be revisited after each spin")
		dock.open_panel("camp")
		await frames()
		check(text_contains(remaining),"Camp tracks the remaining spins for this win")
	fits("Spin history",false)
	before = run.save_data()
	await activate("camp:slots")
	check(slot_requests == 4 and run.save_data() == before,"After the final spin, viewing the reels is still free")
	dock.close_panel()
	check(not dock.is_open(),"Closing Camp returns to the board")
	dock.queue_free()
	await frames()
	print("CAMP_NAVIGATION_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
