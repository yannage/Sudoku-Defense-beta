extends SceneTree
## Camp purchases, odds, receipts and handoff use the real dock and economy.
const Run = preload("res://scripts/run.gd")
const Dock = preload("res://scripts/dock.gd")
const Loot = preload("res://scripts/loot.gd")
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
	check(is_instance_valid(selected) and scroll.grow(2).encloses(selected.get_global_rect()),stage+" controller focus visible "+focus_id())

func seed_for(outcome: String) -> int:
	var rng := RandomNumberGenerator.new()
	for i in 10000:
		rng.seed = i
		if Loot.roll_slots(rng).id == outcome: return i
	return -1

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
	dock.open_panel("camp")
	await frames()
	fits("Camp")
	check(focus_id() == "passive:power" and by_id("slot:spin") == null,"Run upgrades come first")
	check(text_contains("Lucky Spin") and text_contains("10 credits per spin"),"Shows cost before opening optional spin")
	await activate("passive:power",true)
	check(run.credits == 440 and run.passives.power == 1 and run.fragments == 200,"Pointer buys exactly one run upgrade")
	await activate("slot:open",true)
	check(focus_id() == "slot:odds" and run.credits == 440,"Opening Lucky Spin is free")
	fits("Lucky Spin")
	await activate("slot:odds")
	check(text_contains("Average payout 9.5 credits") and text_contains("0.1% legendary"),"Odds include average and rare prizes")
	check(run.credits == 440 and by_id("slot:spin") == null,"Reviewing odds cannot trigger a spin")
	fits("Odds")
	check(dock.controller_back(),"Back closes odds")
	await frames()
	check(focus_id() == "slot:odds","Odds restores context")
	check(dock.controller_back(),"Back returns to Camp")
	await frames()
	check(focus_id() == "slot:open","Camp restores the free action")
	for result in ["refund","double","salvage","chest-common","chest-legendary"]:
		dock.open_panel("camp")
		await frames()
		await activate("slot:open")
		dock.navigate_focus(Vector2i.DOWN)
		await frames()
		check(focus_id() == "slot:spin","Down chooses paid action")
		var before: int = run.credits
		var items: int = run.items.size()
		var chests: int = run.chests.size()
		if result == "chest-legendary":
			for j in 17: run._add_chest("common")
			chests += 17
		run.rng.seed = seed_for(result)
		await activate("slot:spin")
		var receipt: Dictionary = dock._slot_result
		check(receipt.get("outcome_id","") == result and run.credits == before+int(receipt.get("net_credits",0)),"Correct receipt for "+result)
		check(by_id("slot:spin") == null and text_contains("Net "),"Win shows net and requires returning to options to spin again")
		var balance: int = run.credits
		dock._spin()
		check(balance == run.credits,"Stale action cannot spend twice")
		fits("Receipt "+result)
		if not receipt.has("reward"): continue
		if receipt.reward.item != null:
			check(run.items.size() == items+1 and text_contains("added to Modules"),"Module goes to inventory")
			var id := str(receipt.reward.item.id)
			await activate("slot:reward")
			check(dock.current_panel == "bag" and focus_id() == "item:"+id,"Won module shortcut prioritizes the actual item")
		elif receipt.reward.chest != null:
			check(run.chests.size() == chests+1 and text_contains("fragments"),"Won chest is sealed")
			var id := str(receipt.reward.chest.id)
			await activate("slot:reward")
			check(dock.current_panel == "loot" and focus_id() == "chest:"+id,"Chest shortcut prioritizes the actual chest "+focus_id())
		else:
			check(focus_id() == "slot:again","Currency reward allows a safe review")
			await activate("slot:again")
			check(focus_id() == "slot:odds" and run.credits == balance,"No implicit spending on repeat")
		check(run.fragments == 200,"Viewing a spin prize never spends fragments")
	dock.set_reduced_motion(true)
	run.passives = {"power":10,"salvage":10,"vitality":10}
	run.credits = 7000
	dock.open_panel("camp")
	await frames()
	fits("Late run")
	run.passives = {"power":0,"salvage":0,"vitality":0}
	for denied in [["prep",100],["battle",100],["loot",9]]:
		run.phase = denied[0]
		run.credits = denied[1]
		dock.open_panel("camp")
		await frames()
		check(focus_id() == "slot:open","When no upgrades can be bought, focus is free")
		fits("Locked Camp")
		await activate("slot:open")
		check(by_id("slot:spin") != null and by_id("slot:spin").disabled,"No spin when phase or credits prevent spending")
		dock._spin()
		check(run.credits == denied[1],"No spend when unavailable")
	run.phase = "loot"
	run.credits = 500
	root.size = Vector2i(600,1066)
	root.content_scale_size = root.size
	dock.set_layout(Vector2(root.size),true,600.0)
	dock.open_panel("camp")
	await frames()
	fits("Portrait",false)
	await activate("slot:open")
	fits("Portrait Lucky Spin",false)
	await activate("slot:odds")
	fits("Portrait odds",false)
	dock.close_panel()
	check(not dock._camp_spin_open and not dock._show_odds,"Closing Camp clears spin state")
	dock.queue_free()
	await frames()
	print("CAMP_NAVIGATION_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
