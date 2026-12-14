extends SceneTree
## Real pointer, touch and keyboard input through the reward overlay, in virtual Deck points.
const Paint = preload("res://scripts/reward_paint.gd")
const Loot = preload("res://scripts/loot.gd")
const Slots = preload("res://scripts/reward_slots.gd")
var scene
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func frames(count := 4) -> void:
	for i in count: await process_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(point: Vector2) -> void:
	touch(point,true)
	await frames(1)
	touch(point,false)
	await frames()

func click(point: Vector2) -> void:
	mouse(point,true)
	await frames(1)
	mouse(point,false)
	await frames()

func enter(down: bool, repeat := false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = down
	event.echo = repeat
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func exercise() -> void:
	root.size = Vector2i(1280,800)
	root.content_scale_size = root.size
	scene = load("res://scenes/main.tscn").instantiate()
	scene.run_save.file_path = "user://rewards-pointer-%d.json" % Time.get_ticks_usec()
	scene.preferences.file_path = scene.run_save.file_path+".settings"
	root.add_child(scene)
	await frames(7)
	scene._play_campaign()
	await frames()
	var run = scene.run
	run.fragments = 24
	run.credits = 161
	run.chests.clear()
	for rarity in ["rare","common","common","epic","legendary"]:
		run._add_chest(rarity)
	run.phase = "loot"
	await frames(6)
	var hub = scene.reward_hub
	var before: int = run.items.size()
	var board: Array = run.board.duplicate()
	check(hub.selected.size() == 3,"Opening preview includes the three affordable chests")
	await tap(Paint.next_rect().get_center())
	check(hub._start == 4,"Next reaches the fifth chest")
	await tap(Paint.prev_rect().get_center())
	check(hub._start == 0,"Previous returns to the opening batch")
	check(hub.selected.size() == 3 and run.fragments == 24,"Paging is free and retains preselection")
	await tap(Paint.reward_rect(1).get_center())
	await click(Paint.reward_rect(2).get_center())
	check(hub.selected == [run.chests[0].id],"Touch and mouse can adjust the same batch")
	await tap(Paint.reward_rect(3).get_center())
	check(hub.selected == [run.chests[0].id,run.chests[3].id],"Choose a saved Epic by freeing fragments")
	await click(hub.SECONDARY.get_center())
	check(run.fragments == 0 and run.credits == 161 and run.chests.size() == 3 and run.items.size() == before+4,"One click opens exactly the chosen Rare and Epic")
	check(hub.rewards.size() == 4,"Reveal includes all four modules")
	if hub.rewards.size() == 4:
		var kind: String = hub.rewards[0].kind
		await tap(Paint.reward_rect(0).get_center())
		check(hub.page == 1 and hub.modules.selected_kind() == kind,"Tap a reward to inspect the correct effect")
		await tap(hub.modules.DETAILS.get_center())
		check(hub.modules.details,"Open copy details")
		await tap(hub.modules.DONE.get_center())
		await click(hub.modules.ACTION.get_center())
		check(not hub.modules.details and run.pinned_kind == kind,"Pin the selected effect without auto-installing")
	await click(hub.TAB_RECTS[2].get_center())
	check(hub.page == 2 and run.credits == 161 and run.slot_history.is_empty(),"Slots tab opens at no cost")
	var spin: Vector2 = hub.SLOT_PRIMARY.get_center()
	touch(spin,true)
	await frames(2)
	touch(Vector2(10,675),false)
	await frames()
	check(run.credits == 161 and run.slot_history.is_empty(),"Releasing away from Spin cancels payment")
	await tap(spin)
	check(run.slot_history.size() == 1 and hub.slots.busy(),"Touch starts exactly one paid spin")
	check(hub.slots.visible_credits() == 161-Loot.SLOT_COST and hub.slots.visible_fragments() == 0,"The rolling display shows the payment without spoiling the prize")
	await click(spin)
	check(run.slot_history.size() == 1 and not hub.slots.busy(),"A second input during the spin finishes the reveal instead of buying another pull")
	check(hub.slots.visible_credits() == run.credits and hub.slots.visible_fragments() == run.fragments,"The reveal immediately shows both final balances")
	for i in range(1,Loot.SLOT_LIMIT):
		await create_timer(0.30).timeout
		await click(Slots.Cabinet.LEVER.get_center() if i == 1 else spin)
		check(run.slot_history.size() == i+1,"The lever and the Spin button each buy exactly one pull")
		hub._process(2.0)
		check(not hub.slots.busy(),"Reels stop automatically without a second input")
	var history: Array = run.slot_history.duplicate(true)
	var balance := 161
	var fragments := 0
	var items := before+4
	for receipt: Dictionary in history:
		check(receipt.before == balance and receipt.cost == Loot.SLOT_COST,"Each receipt starts at the previous balance")
		balance += int(receipt.credits)-Loot.SLOT_COST
		fragments += int(receipt.fragments)
		if not receipt.item.is_empty(): items += 1
	await create_timer(0.30).timeout
	await tap(spin)
	check(run.slot_history == history and run.credits == balance and run.fragments == fragments and run.items.size() == items,"The exhausted button cannot buy or grant a fourth reward")
	if not history.is_empty():
		await tap(Slots.ticket(0).get_center())
		check(hub.slots.current() == history.front() and hub.slots.visible_credits() == balance,"Reviewing the first receipt keeps the actual balance in the header")
		await click(Slots.Cabinet.LEVER.get_center())
		check(run.slot_history == history and run.credits == balance,"Inspecting older prizes cannot unlock the lever")
	check(hub.page == 2 and run.board == board and run.phase == "loot","Actions cannot pass through to the previous board or advance the round")
	await click(hub.SLOT_SECONDARY.get_center())
	check(hub.page == 0 and run.credits == balance,"Leaving Slots through Rewards is free")
	await tap(hub.PRIMARY.get_center())
	check(run.round_no == 2 and run.phase == "solve" and run.chests.size() == 3,"Tapping Play continues with every unopened chest")
	scene.reduced_motion = true
	run.phase = "loot"
	run.credits = 9
	await frames()
	hub = scene.reward_hub
	await click(hub.TAB_RECTS[2].get_center())
	check(hub.page == 2 and not hub.slots.busy(),"A player short on credits can still look at Slots")
	await tap(hub.SLOT_PRIMARY.get_center())
	check(run.phase == "loot" and run.slot_history.is_empty() and run.credits == 9,"Tapping the unaffordable button cannot spend or advance")
	await click(hub.SLOT_SECONDARY.get_center())
	run.credits = 30
	await tap(hub.TAB_RECTS[2].get_center())
	enter(true)
	check(hub.reduced_motion and not hub.slots.busy() and run.slot_history.size() == 1,"Reduced motion resolves the pull immediately")
	enter(false)
	enter(true)
	check(run.slot_history.size() == 1,"A double press cannot spend twice during the reveal guard")
	await create_timer(0.40).timeout
	enter(true,true)
	enter(false)
	check(run.slot_history.size() == 1 and run.phase == "loot","Holding Enter through the reveal never buys a second spin")
	scene.queue_free()
	await frames()
	print("REWARD_POINTER_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
