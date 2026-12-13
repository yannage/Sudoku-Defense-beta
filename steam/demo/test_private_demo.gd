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
	for choice in [[1,0],[5,7],[10,45],[15,7],[15,18],[15,45],[20,18]]:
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
