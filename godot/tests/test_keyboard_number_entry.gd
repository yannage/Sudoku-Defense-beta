extends SceneTree

var scene
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func send_key(key: Key, pressed := true, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func exercise() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for frame in range(6): await process_frame
	scene.set_process(false)
	var save_path := "user://keyboard-entry-test-%d.json" % Time.get_ticks_usec()
	scene.run_save.file_path = save_path
	scene.achievements.configure(save_path + ".achievements", "", "")
	scene.run.new_run(91237, {"mode":"locked","puzzle_difficulty":"medium","combat_difficulty":"hard"})
	scene.has_active_run = true
	scene.manual_pause = false
	scene.selected_cell = -1
	scene.selected_number = 0
	scene.dock.reset_for_run()
	scene.world.setup(scene.run)
	scene._close_overlay()
	await process_frame

	for first_key in [KEY_0, KEY_KP_0]:
		for digit in range(1,10):
			await send_key(first_key + digit)
			check(scene.selected_number == digit, "Digit %d from key family %d chooses the same Sudoku number" % [digit, first_key])
	check(scene.run.towers.is_empty(), "Digit entry without a selected square does not plant")
	check(scene.selected_number == 9, "Fixture ended with the ninth digit selected")
	await send_key(KEY_0)
	await send_key(KEY_KP_0)
	await send_key(KEY_KP_ADD)
	await send_key(KEY_KP_1, false)
	await send_key(KEY_KP_1, true, true)
	await send_key(KEY_1, true, true)
	check(scene.selected_number == 9 and scene.run.towers.is_empty(), "Zero, keypad operators, key release, and keyboard repeat never place or select numbers")

	for first_key in [KEY_0, KEY_KP_0]:
		var cell: int = scene.run.board.find(0)
		var number: int = scene.run.solution[cell]
		scene._tap_board(cell)
		check(scene.selected_cell == cell and scene.run.board[cell] == 0, "Selecting a board square does not require opening the tray or commit a number")
		await send_key(first_key + number)
		check(scene.run.board[cell] == number and scene.run.towers.has(cell), "One correct digit key plants a tower into the selected board square")
		check(scene.selected_cell == cell, "Digit entry preserves the board selection")

	var blocked_cell: int = scene.run.board.find(0)
	var blocked_number: int = scene.run.solution[blocked_cell]
	scene._tap_board(blocked_cell)
	scene._show_menu(false)
	await process_frame
	await send_key(KEY_0 + blocked_number)
	await send_key(KEY_KP_0 + blocked_number)
	check(scene.menu_open and scene.run.board[blocked_cell] == 0, "Digits do not plant behind the pause menu")
	scene._close_overlay()
	await process_frame
	scene.run.phase = "prep"
	await send_key(KEY_0 + blocked_number)
	await send_key(KEY_KP_0 + blocked_number)
	check(scene.run.board[blocked_cell] == 0, "Digits do not plant during preparation")

	scene.queue_free()
	await process_frame
	for suffix in ["", ".achievements"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	print("KEYBOARD_NUMBER_ENTRY_%s: %d checks" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
