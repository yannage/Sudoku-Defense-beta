extends SceneTree
## Exercise the complete input path including a held LT, release, remap,
## mouse, and restore. Also usable to inspect the actual rendered sequence.
const Run = preload("res://scripts/run.gd")
var scene
var checks := 0
var failures := 0

func _initialize() -> void: exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(n := 2) -> void:
	for i in n: await process_frame

func shot(key: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("WILD_FRAME_DIR").is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("WILD_FRAME_DIR").path_join(key+".png"))

func trigger(held: bool) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 42
	e.axis = JOY_AXIS_TRIGGER_LEFT
	e.axis_value = 1.0 if held else 0.0
	Input.parse_input_event(e)
	await frames()

func press(code: int) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.device = 42
		e.button_index = code
		e.pressed = down
		Input.parse_input_event(e)
		await frames()

func click(target: Control) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = target.get_global_rect().get_center()
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		Input.parse_input_event(e)
		await frames()

func check_layout() -> void:
	var buttons := [scene._bloom_control,scene._shape_control,scene._rush_control,scene.hud_nodes.speed,scene.next_button]
	for i in buttons.size():
		var b: Button = buttons[i]
		var rect := b.get_global_rect()
		check(b.visible and root.get_visible_rect().encloses(rect) and rect.size.y >= 44,"Footer button visible and tappable "+str(b.name))
		for j in range(i):
			check(not rect.intersects(buttons[j].get_global_rect()),"Separated footer buttons")

func exercise() -> void:
	root.size = Vector2i(1280,800)
	scene = load("res://scenes/main.tscn").instantiate()
	scene.run_save.file_path = "user://wild-%d.json" % Time.get_ticks_usec()
	root.add_child(scene)
	await frames(5)
	scene.seed_input.text = "2046"
	scene.puzzle_choice = "medium"
	scene.combat_choice = "hard"
	scene._start_run()
	await frames()
	var run = scene.run
	# An actual answer via the number tray, then a complete grid.
	var first: int = run.board.find(0)
	scene._select(first,false,false)
	await press(JOY_BUTTON_A)
	for i in 9:
		if scene.selected_number == run.solution[first]: break
		await press(JOY_BUTTON_RIGHT_SHOULDER)
	await shot("01-solve")
	await press(JOY_BUTTON_A)
	check(run.towers.has(first) and not scene._rush_control.visible,"Correct answer plants a tower with clean Solve")
	await shot("02-plant")
	for i in 81:
		if run.board[i] == 0: run.place(i,run.solution[i])
	await frames(6)
	check(run.phase == "prep" and run.bloom_shape == 0 and not run.overgrowth,"Auto Prepare defaults to Box and ordinary packs")
	scene.set_process(false)
	for i in 42: scene._process(.05)
	scene._layout_ui()
	check_layout()
	await shot("03-box")
	await trigger(true)
	await press(JOY_BUTTON_B)
	check(run.bloom_shape == 1 and not run.bloom_used,"LT+B selects Row")
	scene._process(.05)
	await shot("04-row")
	await press(JOY_BUTTON_Y)
	check(run.overgrowth and run.phase == "prep","LT+Y toggles Overgrowth without launching")
	await trigger(false)
	await click(scene._shape_control)
	check(run.bloom_shape == 2,"Mouse selects Column")
	await click(scene._rush_control)
	check(not run.overgrowth,"Mouse cancels challenge")
	await click(scene._rush_control)
	check(run.overgrowth,"Mouse can choose a rush")
	scene._process(.05)
	await shot("05-column")
	for dim in [Vector2i(720,1280),Vector2i(1366,640),Vector2i(1280,800)]:
		root.size = dim
		await frames(3)
		scene._layout_ui()
		check_layout()
	var prep: Dictionary = run.save_data()
	var clone := Run.new()
	check(clone.load_data(JSON.parse_string(JSON.stringify(prep))) and clone.overgrowth and clone.bloom_shape == 2,"Restore Prepare choices")
	var old := prep.duplicate(true)
	old.state.erase("wild")
	old.state.bloom.erase("shape")
	check(clone.load_data(old) and not clone.overgrowth and clone.bloom_shape == 0,"Existing 0.4.5 Prepare defaults")
	old.state.wild = {"medals":-1,"best":0,"rush":true}
	check(not clone.load_data(old),"Reject invalid medal data")
	# Swap the modifier with a physical face button, preserving the rest.
	var bindings: Dictionary = scene.controller.bindings.duplicate()
	scene.controller.set_bindings(scene.ControllerBindings.swap_binding(bindings,"precision","b2"))
	var modifier := InputEventJoypadButton.new()
	modifier.device = 42
	modifier.button_index = JOY_BUTTON_X
	modifier.pressed = true
	Input.parse_input_event(modifier)
	await frames()
	await press(JOY_BUTTON_B)
	modifier = modifier.duplicate()
	modifier.pressed = false
	Input.parse_input_event(modifier)
	await frames()
	check(run.bloom_shape == 0 and not scene.dock.is_open(),"Remapped modifier selects Box")
	scene.controller.set_bindings(bindings)
	await press(JOY_BUTTON_Y)
	check(run.phase == "battle" and not scene._rush_control.visible,"Released modifier allows immediate launch")
	for i in 10: scene._process(.05)
	check(run.spawned == run.spawn_total and not run.toggle_overgrowth(),"One complete rush, selection locked")
	check(not scene._cleanup_available() or run.enemies.size() <= 3,"No immediate cleanup shortcut")
	await shot("06-rush")
	check(clone.load_data(JSON.parse_string(JSON.stringify(run.save_data()))) and clone.overgrowth,"Suspended rush restored")
	for i in 1500:
		if run.phase != "battle": break
		scene._process(.05)
		if i == 28: await shot("07-defend")
	check(run.phase == "loot" and run.wild_medals == 1 and run.wild_tier() > 0,"Wave pays one cosmetic award")
	check(run.wild_best == run.wild_tier(),"Best flower retained")
	await frames(12)
	if DisplayServer.get_name() != "headless": await create_timer(.65).timeout
	await shot("08-reward")
	check(clone.load_data(JSON.parse_string(JSON.stringify(run.save_data()))) and clone.wild_medals == 1,"Reward survives save")
	clone.update(1)
	check(clone.wild_medals == 1 and clone.next_round().ok and not clone.overgrowth and clone.wild_best > 0,"Next round is ordinary, flower stays")
	clone.new_run(7)
	check(clone.wild_medals == 0 and clone.wild_best == 0 and not clone.toggle_overgrowth(),"No awards carried across runs")
	scene.queue_free()
	await frames()
	print("WILD_GROWTH_%s %d checks / %d failures" % ["PASS" if not failures else "FAIL",checks,failures])
	quit(int(failures > 0))
