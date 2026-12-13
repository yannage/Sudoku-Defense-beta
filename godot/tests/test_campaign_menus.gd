extends SceneTree
## New title, real campaign coaching, reward flow and replacement protection.
## All scene instances share one disposable run so reloads exercise the journal.
var game
var path := "user://menu-campaign-%d.json" % Time.get_ticks_usec()
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count := 4) -> void:
	for i in count: await process_frame

func launch() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await frames()
	game = load("res://scenes/main.tscn").instantiate()
	game.run_save.file_path = path
	game.preferences.file_path = path+".settings"
	root.add_child(game)
	await frames(7)

func press(code: int) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.device = 22
		event.pressed = down
		event.button_index = code
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(3)

func focus() -> String:
	var item := root.gui_get_focus_owner()
	return item.text if item is Button else ""

func rewards_open() -> bool:
	return game.menu_open and is_instance_valid(game.reward_hub) and game.reward_hub.is_visible_in_tree() and game.reward_hub.page == 0

func exercise() -> void:
	root.size = Vector2i(1280,800)
	await launch()
	check(focus() == "Play campaign", "Title starts at Play")
	check(game._controller_buttons(game.overlay).size() <= 5, "Setup and extras stay out of the primary focus order")
	await press(JOY_BUTTON_A)
	check(game.has_active_run and game.run_save.has_save() and not game.tutorial.active and not game.menu_open,"One press starts a saved campaign")
	check(game.selected_cell >= 0 and game.run.board[game.selected_cell] == 0, "An empty square is selected for coaching")
	var first_seed: int = game.run.seed_value
	var cell: int = game.selected_cell
	game._choose_number(game.run.solution[cell])
	await frames()
	check(game.run.towers.size() == 1 and game.notice.text.contains("tower"),"Coaching appears after placing a real tower")
	await launch()
	check(focus().begins_with("Continue") and focus().contains("Round 1") and focus().contains("Solve"),"Continue shows the saved round and phase")
	var before := FileAccess.get_file_as_string(path)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(focus() == "Start run","Customize opens directly below Continue")
	await press(JOY_BUTTON_DPAD_DOWN)
	var choice := focus()
	await press(JOY_BUTTON_DPAD_DOWN)
	check(choice in ["Campaign / 50","Free play / 1","Locked in / 50"] and focus() in ["Easy","Medium","Hard"],"Down advances a full row")
	game._focus_menu_button("Start run")
	await press(JOY_BUTTON_A)
	check(focus() == "Keep my run","Replacement defaults to safety")
	await press(JOY_BUTTON_A)
	check(focus() == "Start run" and FileAccess.get_file_as_string(path) == before, "Cancel keeps the active save intact")
	await press(JOY_BUTTON_B)
	check(focus().begins_with("Customize"), "Back restores title focus")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_A)
	check(game.run.seed_value == first_seed and game.run.towers.has(cell), "Continue resumes the exact seed and tower")
	for i in 81:
		if game.run.board[i] == 0 and game.run.towers.size() < 12:
			game.run.place(i,game.run.solution[i])
	game._advance()
	await frames()
	game._advance()
	for i in 400:
		if game.run.phase != "battle": break
		game.run.update(0.25)
	await frames()
	check(game.run.phase == "loot" and rewards_open() and not game.dock.is_open(),"A real wave opens Rewards directly")
	var pending: int = game.run.chests.size()
	await press(JOY_BUTTON_A)
	check(not game.menu_open and game.run.round_no == 2 and game.run.phase == "solve", "One press reaches next board")
	check(pending > 0 and game.run.chests.size() == pending, "Unopened rewards carry over")
	await launch()
	check(focus().contains("Round 2"), "Continue reflects the second board")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	game.seed_input.text = "90001"
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(focus() == "Replace and start", "Explicitly choose replacement")
	await press(JOY_BUTTON_A)
	check(game.has_active_run and game.run.seed_value == 90001 and game.run.round_no == 1, "Confirmed custom seed is preserved")
	# Automatic opening should summarize rewards in place, without forcing
	# the player through a second loot screen or losing the preference.
	game.auto_open_chests = true
	game.run.fragments = 100
	game.run._add_chest("common")
	game.run.phase = "loot"
	var previous_items: int = game.run.items.size()
	await frames()
	check(game.run.items.size() > previous_items and game.run.chests.is_empty() and not game.dock.is_open(), "Auto-open deposits rewards without interrupting the debrief")
	check(rewards_open() and game.reward_hub.rewards.size() == 1, "Auto-open shows the earned item on the same rewards screen")
	var after: int = game.run.items.size()
	await press(JOY_BUTTON_A)
	check(game.run.round_no == 2 and game.run.items.size() == after and not game.menu_open, "No second reveal or duplicate reward on the next board")
	# Reload a manually opened batch before leaving the rewards screen.
	game.auto_open_chests = false
	game.run.fragments = 12
	game.run._add_chest("rare")
	var remaining: Dictionary = game.run._add_chest("common")
	game.run.phase = "loot"
	await frames()
	await press(JOY_BUTTON_X)
	check(rewards_open() and game.run.fragments == 2 and game.run.chests.size() == 1 and game.run.items.size() == after+2,"X opens only the affordable batch")
	var owned: Array = game.run.items.map(func(item): return int(item.id))
	var pending_id: int = remaining.id
	await launch()
	check(focus().contains("Round 2") and focus().contains("Rewards"),"Continue identifies the saved rewards screen")
	await press(JOY_BUTTON_A)
	check(rewards_open() and game.run.fragments == 2 and game.run.chests.size() == 1 and int(game.run.chests[0].id) == pending_id,"Continue restores the unopened chest and spent fragments")
	check(game.run.items.map(func(item): return int(item.id)) == owned,"Reloading does not reroll or duplicate the reward")
	await press(JOY_BUTTON_A)
	check(game.run.round_no == 3 and game.run.phase == "solve" and game.run.chests.size() == 1,"One press continues after reload without losing the sealed chest")
	game.queue_free()
	await frames()
	print("CAMPAIGN_MENUS_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
