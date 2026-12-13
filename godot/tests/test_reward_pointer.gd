extends SceneTree
## Real pointer and touch input through the reward overlay, in virtual Deck points.
const Paint = preload("res://scripts/reward_paint.gd")
const Loot = preload("res://scripts/loot.gd")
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
	for i in 5:
		run.items.append(Loot.make_item(run.rng,"common",1,run._id(),"rapid"))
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
	check(hub.page == 2 and run.credits == 161,"Swap tab opens at no cost")
	await click(hub.swap.PICKS[1].get_center())
	check(hub.swap.selected == 1 and run.credits == 161,"Selecting a trade never spends credits")
	var preview: Dictionary = run.lucky_swap_preview()
	var expected: String = preview.offers[1].kind if preview.offers.size() == 2 else ""
	touch(hub.SWAP_PRIMARY.get_center(),true)
	await frames(2)
	touch(Vector2(10,675),false)
	await frames()
	check(run.credits == 161,"Releasing away from the button cancels payment")
	await tap(hub.SWAP_PRIMARY.get_center())
	var receipt: Dictionary = run.lucky_swap_preview()
	check(receipt.used and receipt.received.kind == expected and run.credits == 151,"One tap spends exactly ten credits on the selected offer")
	check(run.items.size() == before+4 and run.board == board and run.phase == "loot","Actions cannot pass through to the previous board")
	await click(hub.SWAP_SECONDARY.get_center())
	check(hub.page == 0 and run.credits == 151,"The receipt leaves through Rewards without a second charge")
	await tap(hub.PRIMARY.get_center())
	check(run.round_no == 2 and run.phase == "solve" and run.chests.size() == 3,"Tapping Play continues with every unopened chest")
	run.phase = "loot"
	run.credits = 9
	await frames()
	hub = scene.reward_hub
	await click(hub.TAB_RECTS[2].get_center())
	check(hub.swap.preview.ok and hub.swap.footer().disabled, "An unaffordable swap still shows both choices with confirmation disabled")
	await tap(hub.SWAP_PRIMARY.get_center())
	check(run.phase == "loot" and not run.lucky_swap_preview().used and run.credits == 9,"Tapping the disabled button cannot spend or advance")
	scene.queue_free()
	await frames()
	print("REWARD_POINTER_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
