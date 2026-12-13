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
	check(root.gui_get_focus_owner().text == "Retry defense","Replay selected on result")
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
	var medal = scene.overlay.find_child("WildMedal",true,false)
	check(medal != null and medal.caption.contains(scene.run.wild_rating()),"Award reflects the outcome")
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
	check(loot.count > 0 and scene.run.credits >= 70,"Reference win supports a chest, upgrade and optional spin")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner().text.begins_with("Chests"),"D-pad reaches earned chests")
	await press(JOY_BUTTON_A)
	check(scene.dock.current_panel == "loot" and scene.run.phase == "loot","Open earned chests directly from victory")
	check(scene.run.round_no == scene.run.max_rounds and not scene.run.next_round().ok,"Reward actions cannot advance into another round")
	if not scene.dock.is_open(): return
	var fragments: int = scene.run.fragments
	check(focused_id() == "loot:open_all" or focused_id().begins_with("chest:"),"Affordable action is selected")
	await press(JOY_BUTTON_A)
	for i in 160:
		if focused_id() == "loot:equip": break
		await frames(1)
	check(scene.run.fragments == fragments - loot.cost,"Spend only the quoted fragments")
	check(focused_id() == "loot:equip","Reward action is selected")
	var earned: Array = scene.dock._loot_table.reward.get("rewards",[])
	await press(JOY_BUTTON_A)
	check(scene.dock.current_panel == "bag" and focused_id().begins_with("item:"),"Jump to new module directly")
	var recovered_id: String = focused_id().trim_prefix("item:")
	check(earned.any(func(it): return str(it.id) == recovered_id and it.type == "attachment"),"Focused module came from the chest")
	await press(JOY_BUTTON_A)
	if not scene.armed_item.is_empty():
		await press(JOY_BUTTON_DPAD_RIGHT)
		await press(JOY_BUTTON_A)
	elif scene.dock.has_selected_modules():
		await press(JOY_BUTTON_Y)
	var target: int = scene.selected_cell
	check(scene.run.towers.has(target) and scene.run.towers[target].attachments.any(func(it): return str(it.id) == recovered_id),"Fit a reward on the trial board")
	for i in 4:
		if scene.menu_open: break
		await press(JOY_BUTTON_B)
	verify_menu()
	check(scene.menu_open and root.gui_get_focus_owner().text == "Rematch with rewards","B returns to rematch")
	if not scene.menu_open: return
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner().text.begins_with("Camp"),"Camp is adjacent to chests")
	await press(JOY_BUTTON_A)
	check(scene.dock.current_panel == "camp" and focused_id() == "passive:power","A real upgrade takes priority in Camp")
	var credits: int = scene.run.credits
	var price: int = scene.run.passive_cost("power")
	await press(JOY_BUTTON_A)
	check(scene.run.credits == credits - price and scene.run.passives.power == 1,"Real Camp upgrade uses the listed price")
	for i in 5:
		if focused_id() == "slot:open": break
		await press(JOY_BUTTON_DPAD_DOWN)
	check(focused_id() == "slot:open","D-pad reaches optional Lucky Spin")
	await press(JOY_BUTTON_A)
	check(scene.run.credits == credits - price and focused_id() == "slot:odds","Entering Lucky Spin costs no credits")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(focused_id() == "slot:spin","Separate paid spin control")
	await press(JOY_BUTTON_A)
	var receipt: Dictionary = scene.dock._slot_result
	check(not receipt.is_empty() and scene.run.credits == credits - price + int(receipt.net_credits),"Spin receipt matches credit balance")
	await press(JOY_BUTTON_B)
	check(focused_id() == "slot:open","Back returns to Camp")
	await press(JOY_BUTTON_B)
	check(scene.menu_open and root.gui_get_focus_owner().text == "Rematch with rewards","Back returns to rematch")
	var left: int = scene.run.credits
	var inventory: Array = scene.run.items.duplicate(true)
	var pending: Array = scene.run.chests.duplicate(true)
	await press(JOY_BUTTON_A)
	check(scene.run.phase == "prep" and scene.run.board == prepared_board and not scene.run.bloom_used,"Replay the same board with a fresh Bloom")
	check(scene.run.credits == left and scene.run.items == inventory and scene.run.chests == pending and scene.run.passives.power == 1,"Reward state survives rematch")
	check(scene.run.towers.has(target) and scene.run.towers[target].attachments.any(func(it): return str(it.id) == recovered_id),"New module stays fitted")
	finish_trial()
	check(scene.run.phase == "won","Rematch still resolves as one wave")
	scene._show_result()
	await frames()
	await press(JOY_BUTTON_A)
	check(scene.run.phase == "prep" and scene.run.credits == left and scene.run.passives.power == 1,"Retry always restores that launch's kit")
	check(starting_credits != left,"Rewards changed the rematch budget")
