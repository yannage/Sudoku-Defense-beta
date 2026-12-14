extends "res://tests/test_controller_upgrades.gd"

func key(code: Key) -> void:
	for held in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = held
		root.push_input(e,true)
		await frames(2)

func axis(id: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = DEVICE
	e.axis = id
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(4)

func send_pointer(event: InputEventMouse) -> void:
	var position := root.get_final_transform() * event.position
	event.position = position
	event.global_position = position
	if DisplayServer.get_name() != "headless": Input.warp_mouse(position)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func drag(from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = from
	e.global_position = from
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.pressed = true
	send_pointer(e)
	await frames(2)
	var last := from
	for n in range(1,6):
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to,n*.2)
		motion.global_position = motion.position
		motion.relative = motion.position-last
		last = motion.position
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		send_pointer(motion)
		await frames(2)
	check(root.gui_is_dragging(),"Starts GUI drag")
	await press(JOY_BUTTON_Y)
	check(scene.run.towers[39].level==1,"No spend during a drag")
	e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = to
	e.global_position = to
	e.button_mask = 0
	e.pressed = false
	send_pointer(e)
	await frames(6)

func pinned_stack() -> void:
	group = "Next board pin"
	await fixture([32,39],0)
	await frames(52)
	var r = scene.run
	var t = scene.dock.tray
	for kind in ["rapid","frost","blast","range","electric","power","venom","gravity"]: add_item(kind)
	var weak := add_item("nova")
	var strong := Loot.make_item(r.rng,"rare",14,r._id(),"nova")
	r.items.append(strong)
	var ids := all_module_ids()
	var credits: int = r.credits
	check(r.set_pinned_kind("nova").ok,"Pin a second-page effect")
	await press(JOY_BUTTON_A)
	check(t.selected_kind=="nova" and t._order[0]=="nova" and t._start==0 and t._order.size()==9,"Pinned stack opens first without duplicating the category")
	check(t.modules[0].item.id==strong.id and t._prompt()[0]=="Fit Nova" and t.modules[0].tooltip_text.begins_with("Nova · Rare"),"The first card previews the strongest copy by its common effect name")
	check(t._message=="Pinned · Nova" and r.towers[32].attachments.is_empty() and ids==inventory_ids(),"Pinning never spends or fits")
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(t.cell==39 and t.selected_kind=="rapid","Retargeting keeps a deliberate choice over the pin")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_A)
	check(t.cell==39 and t.selected_kind=="nova","Reopening respects the pin")
	await press(JOY_BUTTON_A)
	check(r.towers[39].attachments[0].id==strong.id and t.modules[0].item.id==weak.id,"One press fits the strongest and exposes the next copy")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_A)
	check(t.selected_kind=="nova" and t.modules[0].item.is_empty() and r.towers[32].attachments.size()==1 and r.towers[32].attachments[0].id==weak.id,"Depletion leaves the pin in place without spending the next kind")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_A)
	check(t.selected_kind=="frost" and t._message.contains("copies fitted") and r.pinned_kind=="nova","No spare on reopen falls back visibly and retains the future pin")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_A)
	check(t.selected_kind=="nova" and t.modules[0].item.id==weak.id and ids==all_module_ids() and credits==r.credits,"Returning a copy restores pin priority with ownership and credits intact")
	await press(JOY_BUTTON_B)
	check(r.set_pinned_kind("").ok,"Clear pin")
	await press(JOY_BUTTON_A)
	check(t.selected_kind=="frost" and t._order[0]=="rapid","Clearing restores the original order and default")
	await press(JOY_BUTTON_B)

func exercise() -> void:
	root.size = Vector2i(1280,800)
	await pinned_stack()
	group = "One press per fit"
	await fixture([32,39,40,43],0)
	await frames(52)
	var r = scene.run
	var t = scene.dock.tray
	for kind in ["frost","rapid","frost","frost","power","range","electric","blast","nova","venom","gravity"]:
		add_item(kind)
	var ids := all_module_ids()
	var credits: int = r.credits
	await press(JOY_BUTTON_A,16)
	check(scene.dock.tray_active() and t.cell == 32 and scene.world._tray.cell == 32,"Open on the selected tower")
	check(not scene._board_hud.visible and not scene.dock._shell.visible,"No competing side sheet or HUD")
	check(t.selected_kind == "frost" and r.items.size() == ids.size(),"No auto-spend on open")
	check(scene.dock.controller_mode and t._navigation_hint()=="← →  Change module","Show D-pad directions before the first fit")
	await press(JOY_BUTTON_DPAD_LEFT)
	check(t.selected_kind=="rapid" and t.cell==32,"Left changes module on this tower")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(t.selected_kind=="frost" and t.cell==32,"Right returns to Frost")
	var best_id: int = t._first("frost").id
	for item in r.items:
		if item.kind == "frost": check(item.power <= t._first("frost").power,"Best remaining copy first")
	for c in [32,39,40]:
		if c!=32: await press(JOY_BUTTON_RIGHT_SHOULDER)
		check(t.cell == c and scene.selected_cell == c and t.selected_kind == "frost","RB retains selection")
		await press(JOY_BUTTON_A,15)
		check(r.towers[c].attachments.size()==1 and r.towers[c].attachments[0].kind=="frost","One hold, one fit")
		check(scene.dock.tray_active() and scene.world._tray.cell == c and not scene.dock._shell.visible,"Preserves target without reopening")
	check(r.towers[32].attachments[0].id==best_id and r.credits==credits,"Free and strongest first")
	await press(JOY_BUTTON_A)
	check(r.towers[40].attachments.size()==1 and t.selected_kind=="frost","Empty stack cannot silently shift the next choice under A")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await press(JOY_BUTTON_X)
	check(t.cell==40 and r.towers[40].attachments.is_empty() and t._first("frost").size()>0,"Undo selects edited tower and restores stock")
	await press(JOY_BUTTON_Y,10)
	check(r.credits==credits-22 and r.towers[40].level==2 and r.phase=="prep","Y is scoped to this tray")
	await press(JOY_BUTTON_X)
	check(r.credits==credits and r.towers[40].level==1,"Restore level and credits")
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(t.selected_kind=="range" and scene.world._tray.preview_range>r.tower_stats(40).range,"Projected range includes the selected modifier")
	check(not t.page_right.get_rect().intersects(t.modules[4].get_rect()) and not t.page_left.get_rect().intersects(t.modules[0].get_rect()),"Pager cannot fit the adjacent module")
	await axis(JOY_AXIS_LEFT_X,1.0)
	var target: int = scene.tower_aim.target
	await axis(JOY_AXIS_LEFT_X,0)
	check(target!=40 and target==t.cell and t.selected_kind=="range","Stick gesture retargets without changing modules")
	await axis(JOY_AXIS_LEFT_X,-1.0)
	var aimed: int = scene.tower_aim.target
	await press(JOY_BUTTON_Y)
	await axis(JOY_AXIS_LEFT_X,0)
	check(t.cell == aimed and r.credits==credits,"Pressing Y during aim selects without buying on either tower")
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(t.page_right.visible and t._start==5,"Navigate all nine kinds")
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_UP)
	check(t._navigation_hint().contains("↓"),"Show the return direction on fitted gear")
	check(t.socket==0 and t._prompt()[0].begins_with("Return"),"Up explicitly selects fitted equipment")
	var before: int = r.items.size()
	await press(JOY_BUTTON_A)
	check(r.items.size()==before+1,"Return goes back to inventory")
	await press(JOY_BUTTON_X)
	check(r.items.size()==before and all_module_ids()==ids,"Undo return keeps identity")
	await press(JOY_BUTTON_B)
	check(not scene.dock.is_open() and scene._board_hud.visible and not scene.world._tray.visible,"B restores the board")
	group = "Mouse, touch, keyboard and drag"
	# Start with a known loadout. The stick can land on a different tower
	# with different projection angles, and the previous edit stays fitted.
	await fixture([32,39,40,43],0)
	await frames(52)
	r = scene.run
	t = scene.dock.tray
	for kind in ["rapid","frost","range","power"]: add_item(kind)
	fill(32,1)
	fill(39,1)
	ids = all_module_ids()
	credits = r.credits
	await pointer_at(scene.world.cell_screen_position(43))
	check(scene.dock.tray_active() and t.cell==43,"One tower click opens tray")
	await pointer_at(scene.world.cell_screen_position(32),true)
	check(scene.dock.tray_active() and t.cell==32,"Touch retarget stays in tray")
	await pointer_click(t.modules[0])
	check(r.towers[32].attachments.size()==2,"Card click fills the next socket")
	await pointer_click(t.undo_button)
	check(r.towers[32].attachments.size()==1,"Pointer undo")
	await pointer_at(t.modules[0].get_global_rect().get_center(),true)
	check(r.towers[32].attachments.size()==2,"Touch fits one module")
	await key(KEY_X)
	await key(KEY_E)
	check(t.cell==39 and r.towers[32].attachments.size()==1,"Keyboard undo and retarget")
	await key(KEY_Y)
	await key(KEY_X)
	check(r.credits==credits and r.phase=="prep","Keyboard upgrade and undo")
	await key(KEY_ENTER)
	check(r.towers[39].attachments.size()==2 and r.phase=="prep","Enter fits without launching")
	await key(KEY_X)
	await drag(t.modules[0].get_global_rect().get_center(),scene.world.cell_screen_position(32))
	check(t.cell==32 and r.towers[32].attachments.size()==2 and all_module_ids()==ids,"Drag onto another tower records a single fit")
	await press(JOY_BUTTON_X)
	check(r.towers[32].attachments.size()==1 and all_module_ids()==ids,"Undo a drag")
	await key(KEY_ESCAPE)
	check(not scene.dock.is_open(),"Escape closes")
	group = "Full capacity and paused battle"
	await fixture([39,40],3)
	r = scene.run
	t = scene.dock.tray
	fill(39,5)
	ids = all_module_ids()
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_A)
	check(r.items.size()==3 and r.towers[39].attachments.size()==5,"A full tower never overwrites a socket")
	await pointer_click(t.sockets[2])
	check(r.items.size()==4 and r.towers[39].attachments.size()==4,"Explicit tap on a filled socket returns it")
	await press(JOY_BUTTON_X)
	check(r.items.size()==3 and r.towers[39].attachments.size()==5 and ids==all_module_ids(),"Undo preserves all items")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_Y)
	check(r.phase=="battle","Y launches again on the board")
	await axis(JOY_AXIS_TRIGGER_LEFT,1)
	await press(JOY_BUTTON_A)
	await axis(JOY_AXIS_TRIGGER_LEFT,0)
	check(scene.reserve_mode,"LT + A opens reserves")
	await press(JOY_BUTTON_B)
	scene._select(39,false,false)
	await press(JOY_BUTTON_A)
	var clock: float = r.battle_time
	scene._advance_gameplay(1.0)
	check(r.battle_time==clock and scene.dock.tray_active(),"Inspection owns tactical pause")
	await press(JOY_BUTTON_B)
	scene.queue_free()
	await frames(4)
	print("QUICK_TRAY_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
