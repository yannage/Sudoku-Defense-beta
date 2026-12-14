extends SceneTree
## End-to-end trial path on the actual staged demo, using disposable preferences.
var scene
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func frames(n := 3) -> void:
	for i in n: await process_frame

func press(index: int) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.device = 42
		event.button_index = index
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func verify_menu() -> void:
	var viewport := Rect2(0,0,1280,800)
	for control in scene.overlay.find_children("*","Control",true,false):
		if not control.is_visible_in_tree(): continue
		if control is Button or control is Label:
			check(viewport.encloses(control.get_global_rect()),"Control fits at handheld size: "+control.text)
		if control is ScrollContainer:
			check(not control.get_v_scroll_bar().visible,"No menu scrolling at 1280 × 800")

func exercise() -> void:
	root.size = Vector2i(1280,800)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await frames(6)
	scene.set_process(false)
	check(OS.get_user_data_dir().get_file() == "Sudoku Defense Bloom Preview","Separate private preview directory")
	check(not Engine.has_singleton("Steam") and not scene.steam_platform.get_status().available,"No native platform writes in demo")
	verify_menu()
	check(root.gui_get_focus_owner() == scene._trial_play,"Play selected at boot")
	await press(JOY_BUTTON_A)
	check(scene.run.phase == "prep" and scene.run.round_no == 15 and scene.run.towers.size() == 18,"Single press opens the reference trial")
	check(scene.run.seed_value == 2046 and scene.run.prep_blink_landing().is_equal_approx(Vector2(4.5,3.0)),"Reference blink landing")
	check(scene.run.bloom_boxes().has(2) and scene.run.bloom_boxes().has(4),"Gate and jump landing are selectable")
	var starter_gear: Array = scene.run.items.duplicate(true)
	await press(JOY_BUTTON_A)
	var first: int = scene.selected_cell
	check(scene.dock.tray_active() and scene.run.towers.has(first),"Open Quick Tray straight from the reference board")
	var spare := int(scene.run.items.size())
	await press(JOY_BUTTON_A)
	check(scene.run.items.size() == spare-1,"First copy fitted")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(scene.selected_cell != first and scene.dock.tray.selected_kind == "frost","Keep Frost when switching towers")
	await press(JOY_BUTTON_A)
	check(scene.run.items.size() == spare-2,"Second copy fitted")
	await press(JOY_BUTTON_X)
	await press(JOY_BUTTON_X)
	await press(JOY_BUTTON_B)
	check(not scene.dock.is_open() and scene.run.items == starter_gear,"Undo both fits and restore the reference kit")
	await press(JOY_BUTTON_X)
	await press(JOY_BUTTON_BACK)
	check(scene._rewards_active() and scene.reward_hub.in_round and scene.reward_hub.page == 1,"View opens the stacked inventory from the fitting drawer")
	if scene._rewards_active():
		await press(JOY_BUTTON_X)
		await press(JOY_BUTTON_A)
		check(scene.run.items == starter_gear and scene.reward_hub.modules.boosts,"Cannot waste a battle boost in Prepare")
		await press(JOY_BUTTON_B)
		check(not scene.menu_open and scene.dock.current_panel == "bag" and scene.dock.is_open(),"B returns to fitting")
		await press(JOY_BUTTON_BACK)
		await press(JOY_BUTTON_Y)
		check(not scene.dock.is_open() and not scene.menu_open and scene.run.phase=="prep","Y exits the grid without launching")
	var suggested: int = scene.run.bloom_box
	await press(JOY_BUTTON_B)
	check(scene.run.bloom_box != suggested,"B cycles the highlighted Bloom box")
	var gate: Dictionary = scene.run.set_bloom(2)
	check(gate.ok,"Arm entrance")
	var prepared_board: Array = scene.run.board.duplicate()
	await press(JOY_BUTTON_Y)
	check(scene.run.phase == "battle","Launch with controller")
	finish_wave()
	check(scene.run.bloom_used and scene.run.bloom_hits > 0,"Finds threats at the entrance")
	scene._show_result()
	await frames(6)
	verify_menu()
	check(scene._rewards_active() and scene.reward_hub.rematch,"Win goes directly to rematch rewards")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner().text == "Retry with original kit","Original kit remains available")
	await press(JOY_BUTTON_A)
	check(scene.run.phase == "prep" and scene.run.round_no == 15 and scene.run.bloom_box == 2 and not scene.run.bloom_used and scene.run.wave_damage == 0,"Retry restores pre-launch tactical state")
	check(scene.run.board == prepared_board and scene.run.items == starter_gear,"Same board and inventory on retry")
	await test_rematch(prepared_board)
	await press(JOY_BUTTON_START)
	check(scene.menu_open,"Pause trial")
	scene._leave_round()
	await frames()
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner().text == "15","Down selects the round row")
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_LEFT)
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_Y)
	check(scene.run.round_no == 20 and scene.run.towers.size() == 7,"Direct controller access to seven-tower Round 20")
	finish_trial()
	await test_wild_trial()
	for choice in [[1,0],[5,7],[10,45],[15,7],[15,18],[15,45],[20,18],[25,18],[25,45],[35,18],[35,45],[45,18],[45,45],[50,18],[50,45]]:
		scene._leave_round()
		scene._select_option(true,choice[0])
		scene._select_option(false,choice[1])
		scene._trial_play.pressed.emit()
		check(scene.run.combat_difficulty == "hard" and scene.run.round_no == choice[0],"Real Hard Siege campaign round")
		check(scene.run.max_rounds == scene.run.round_no and scene.run.achievement_stats.run_id.is_empty(),"Trial is capped and cannot unlock achievements")
		check(scene.run.towers.size() == choice[1],"Requested tower count")
		var supplies: int = scene.run.items.size()
		for tower in scene.run.towers.values(): supplies += tower.attachments.size()
		check(supplies == 4 + 2*int(choice[0]/5),"Round supplies")
		if choice[1] == 0:
			check(scene.run.phase == "solve" and scene.run.board[scene.selected_cell] == 0,"Manual board starts with blank selected")
			for i in 7:
				var cell: int = scene.run.board.find(0)
				scene.run.place(cell,scene.run.solution[cell])
			scene._advance()
		if choice == [15,18]: check(scene.run.items == starter_gear,"Reopening a trial supplies the same gear")
		finish_trial()
		if choice[0] >= 25:
			check(scene.run.phase == "won","Prepared late trial kit survives its reference wave")
	scene._leave_round()
	scene._start_fresh_board()
	check(scene.run.phase == "solve" and scene.run.max_rounds == 1 and scene.run.items.size() == 4 and scene.run.combat_difficulty == "easy","Fresh board uses ordinary one-wave demo settings")
	scene._leave_round()
	scene._start_demo_guide()
	check(scene.tutorial.active and scene.run.max_rounds == 1,"Optional separate guided wave remains available")
	scene._leave_round()
	scene._save()
	check(not scene.run_save.has_save() and not FileAccess.file_exists("user://sudoku-defense-achievements.json"),"Trials leave no campaign or achievement files")
	scene.queue_free()
	await frames()
	if failures == 0: print("BLOOM_DEMO_FLOW_PASS")
	quit(1 if failures else 0)

func test_wild_trial() -> void:
	scene._leave_round()
	await frames(4)
	await press(JOY_BUTTON_DPAD_DOWN)
	for i in 4: await press(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner().text == "50","All later gardens are reachable from the original round row")
	await press(JOY_BUTTON_A)
	check(scene._trial_play.text.contains("Garden King") and scene._trial_region.text.contains("SANCTUARY"),"Preview the endgame boss and garden")
	await press(JOY_BUTTON_DPAD_DOWN)
	for i in 2: await press(JOY_BUTTON_DPAD_RIGHT)
	verify_menu()
	await press(JOY_BUTTON_Y)
	check(scene.run.round_no == 50 and scene.run.towers.size() == 45,"Y launches the focused board option")
	var lt := InputEventJoypadMotion.new()
	lt.device = 42
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	Input.parse_input_event(lt)
	await frames(2)
	await press(JOY_BUTTON_B)
	check(scene.run.bloom_shape == 1,"LT + B changes the formation")
	await press(JOY_BUTTON_Y)
	check(scene.run.overgrowth and scene.run.phase == "prep","LT + Y opts into the rush without launching it")
	lt.axis_value = 0.0
	Input.parse_input_event(lt)
	await frames(2)
	await press(JOY_BUTTON_Y)
	finish_wave()
	check(scene.run.phase == "won" and scene.run.wild_medals == 1,"The challenge rewards a medal")
	if scene.run.phase != "won": return
	scene._show_result()
	await frames(5)
	verify_menu()
	await press(JOY_BUTTON_START)
	var medal = scene.overlay.find_child("WildMedal",true,false)
	check(medal != null and medal.caption.contains(scene.run.wild_rating()),"Award reflects the outcome")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(scene.run.phase == "prep" and scene.run.overgrowth and scene.run.bloom_shape == 1 and scene.run.wild_medals == 0,"Retry restores the launch and pre-wave medals")
	finish_trial()
	scene._show_result()
	await frames()
	scene._open_trial_rewards("camp")
	await frames()
	scene.dock.close_panel()
	await frames(5)
	verify_menu()
	await press(JOY_BUTTON_A)
	check(scene.run.phase == "prep" and scene.run.wild_medals == 1 and scene.run.overgrowth,"A rematch carries the earned medal and challenge selection")

func finish_trial() -> void:
	check(scene.run.phase == "prep","Ready to choose a defense")
	scene._advance()
	finish_wave()

func finish_wave() -> void:
	for i in 2400:
		if scene.run.phase != "battle": break
		scene.run.update(0.05)
	check(scene.run.phase in ["won","lost"],"Exactly one battle ends this trial")
	print("Trial ",scene.run.round_no," · ",scene.run.towers.size()," towers · ",scene.run.battle_time," s · damage ",scene.run.wave_damage," · Bloom ",scene.run.bloom_hits)

func focused_id() -> String:
	var node := root.gui_get_focus_owner()
	return str(node.get_meta("focus_id","")) if is_instance_valid(node) else ""

func test_rematch(prepared_board: Array) -> void:
	# All currencies, drops and prices come from the real Round 15 win.
	var starting_credits: int = scene.run.credits
	await press(JOY_BUTTON_Y)
	finish_wave()
	scene._show_result()
	await frames(6)
	var loot: Dictionary = scene.run.chest_open_plan()
	print("Earned ",scene.run.credits," credits, ",scene.run.fragments," fragments, ",loot.count," affordable chests")
	check(loot.count > 0 and scene.run.credits >= 70,"Earn chests and credits in a real win")
	check(scene._rewards_active() and scene.reward_hub.page == 0 and scene.run.phase == "loot","Win goes straight to the batch")
	check(scene.run.round_no == scene.run.max_rounds and not scene.run.next_round().ok,"No path to another round")
	if not scene._rewards_active(): return
	var fragments: int = scene.run.fragments
	check(scene.reward_hub.selected == loot.ids,"The displayed batch matches the quote")
	await press(JOY_BUTTON_X)
	check(scene.run.fragments == fragments - loot.cost,"Spend only the quoted fragments")
	var earned: Array = scene.reward_hub.rewards
	check(not earned.is_empty(),"One reveal, without a new screen")
	await press(JOY_BUTTON_X)
	check(scene.reward_hub.rewards == earned and scene.run.fragments == fragments - loot.cost,"Repeated X cannot spend again or dismiss the last reveal")
	var module: int = earned.find_custom(func(item): return item.type == "attachment")
	check(module >= 0,"Round 15 includes equipment")
	if module < 0: return
	for i in module+1: await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_A)
	var kind: String = earned[module].kind
	check(scene.reward_hub.page == 1 and scene.reward_hub.modules.selected_kind() == kind,"Inspect the actual drop in its grid square")
	await press(JOY_BUTTON_A)
	check(scene.run.pinned_kind == kind,"A pins this effect")
	await press(JOY_BUTTON_X)
	check(scene.reward_hub.modules.boosts,"Boosts have a separate view")
	await press(JOY_BUTTON_X)
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_B)
	verify_menu()
	check(scene.menu_open and root.gui_get_focus_owner().text == "Rematch with rewards","Back opens options")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner().text.begins_with("Camp"),"Camp is adjacent to Rewards")
	await press(JOY_BUTTON_A)
	check(scene.dock.current_panel == "camp" and focused_id() == "passive:power","Upgrade in Camp")
	var credits: int = scene.run.credits
	var price: int = scene.run.passive_cost("power")
	await press(JOY_BUTTON_A)
	check(scene.run.credits == credits-price and scene.run.passives.power == 1,"Upgrade uses the listed price")
	for i in 5:
		if focused_id() == "camp:slots": break
		await press(JOY_BUTTON_DPAD_DOWN)
	check(focused_id() == "camp:slots","D-pad reaches Lucky Slots")
	await press(JOY_BUTTON_A)
	check(scene._rewards_active() and scene.reward_hub.page == 2 and scene.run.credits == credits-price,"Opening Slots from Camp is free")
	if not scene._rewards_active(): return
	await press(JOY_BUTTON_B)
	check(scene.run.credits == credits-price and scene.run.slot_history.is_empty() and scene.reward_hub.page == 0,"Leaving Slots without spinning costs nothing")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(scene.reward_hub.page == 2 and scene.run.slot_history.is_empty(),"LB wraps directly to Lucky Slots")
	var inventory: Array = scene.run.items.duplicate(true)
	var sealed: Array = scene.run.chests.duplicate(true)
	await press(JOY_BUTTON_A)
	check(scene.reward_hub.slots.busy() and scene.run.slot_history.size() == 1,"A sets the reels in motion and commits one result")
	await create_timer(1.75).timeout
	check(not scene.reward_hub.slots.busy() and scene.run.slot_history.size() == 1,"Waiting reveals one outcome with no automatic repeat")
	if scene.run.slot_history.size() == 1:
		var receipt: Dictionary = scene.run.slot_history[0]
		check(receipt.reels.size() == 3 and receipt.cost == 10 and receipt.before == credits-price,"Three reels, one 10-credit purchase")
		check(receipt.after == credits-price-10+receipt.credits and scene.run.credits == receipt.after,"The end balance includes the gross payout")
		if not receipt.item.is_empty():
			inventory.append(receipt.item)
			await press(JOY_BUTTON_X)
			check(scene.reward_hub.page == 1 and scene.reward_hub.modules.selected_kind() == receipt.item.kind,"Inspect the winning item directly from Slots")
			await press(JOY_BUTTON_RIGHT_SHOULDER)
		elif receipt.fragments > 0:
			await press(JOY_BUTTON_X)
			check(scene.reward_hub.page == 0,"Inspect the chests after winning fragments")
			await press(JOY_BUTTON_LEFT_SHOULDER)
		check(scene.reward_hub.page == 2 and scene.run.slot_history == [receipt],"Returning to Slots keeps the result without another purchase")
		check(scene.run.items == inventory and scene.run.chests == sealed and scene.run.fragments == fragments-loot.cost+receipt.fragments,"Only the receipt's prizes enter the inventory")
	var left: int = scene.run.credits
	var saved_fragments: int = scene.run.fragments
	var stored: Array = scene.run.items.duplicate(true)
	var pending: Array = scene.run.chests.duplicate(true)
	await press(JOY_BUTTON_Y)
	check(scene.run.phase == "prep" and scene.run.board == prepared_board and not scene.run.bloom_used,"Y rematches directly from Slots with fresh Bloom and the same board")
	check(scene.run.credits == left and scene.run.fragments == saved_fragments and scene.run.items == stored and scene.run.chests == pending and scene.run.passives.power == 1,"All earnings survive")
	await press(JOY_BUTTON_A)
	check(scene.dock.tray_active() and scene.run.pinned_kind == kind and scene.dock.tray.selected_kind == kind,"Quick Tray opens on the pin")
	await press(JOY_BUTTON_A)
	check(scene.run.items.size() == stored.size()-1,"Pinned copy fits with one press")
	await press(JOY_BUTTON_X)
	await press(JOY_BUTTON_B)
	scene.auto_open_chests = true
	finish_trial()
	check(scene.run.phase == "won","Rematch resolves as one wave")
	scene._show_result()
	await frames()
	check(scene._rewards_active() and not scene.reward_hub.rewards.is_empty(),"Auto-open reveals the actual batch on rematch")
	check(scene.run.slot_history.is_empty(),"The next victory starts a fresh set of spins")
	await press(JOY_BUTTON_START)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	scene.auto_open_chests = false
	check(scene.run.phase == "prep" and scene.run.credits == left and scene.run.passives.power == 1,"Retry restores the previous launch")
	check(starting_credits != left,"Rewards changed the rematch budget")
