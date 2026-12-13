extends SceneTree
## Real input, isolated profile. Inspect the footer alongside the number and
## reserve controls at Deck resolution. This also exercises the automatic
## final-answer transition from the top-down grid into Prepare.
var scene
var failures := 0
var checks := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(n := 3) -> void:
	for i in n: await process_frame

func press(code: int) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.device = 42
		e.button_index = code
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)

func click(target: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = target
		e.global_position = target
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)

func check_footer() -> void:
	var bloom: Button = scene._bloom_control
	var rect := bloom.get_global_rect()
	check(bloom.visible and root.get_visible_rect().encloses(rect),"Bloom is visible on the viewport")
	for node in [scene.hud_nodes.speed, scene.hud_nodes.reserve_mode, scene.next_button, scene.controls_label]:
		check(not node.visible or not rect.intersects(node.get_global_rect()),"Bloom clears "+node.text)

func exercise() -> void:
	root.size = Vector2i(1280,800)
	scene = load("res://scenes/main.tscn").instantiate()
	scene.run_save.file_path = "user://bloom-%s.json" % Time.get_ticks_usec()
	root.add_child(scene)
	await frames(6)
	scene.seed_input.text = "2046"
	scene.puzzle_choice = "medium"
	scene.combat_choice = "hard"
	scene._start_run()
	await frames()
	check(not scene._bloom_control.visible,"Solve has no Bloom overlay")
	for i in 81:
		if scene.run.board[i] == 0:
			scene.run.place(i,scene.run.solution[i])
	await frames(6)
	check(scene.run.phase == "prep" and scene.run.bloom_box >= 0,"Last answer reveals the route, but waits for Launch")
	scene.set_process(false)
	scene._refresh()
	check_footer()
	var previous: int = scene.run.bloom_box
	await press(JOY_BUTTON_B)
	check(scene.run.bloom_box != previous and scene.run.phase == "prep","Board B moves Bloom without launching")
	previous = scene.run.bloom_box
	await click(scene._bloom_control.get_global_rect().get_center())
	check(scene.run.bloom_box != previous,"Pointer moves Bloom")
	previous = scene.run.bloom_box
	await press(JOY_BUTTON_X)
	check(scene.dock.is_open(),"Gear stays available")
	await press(JOY_BUTTON_B)
	check(scene.run.bloom_box == previous,"Canceling gear never moves Bloom")
	if scene.dock.is_open(): scene.dock.close_panel()
	await press(JOY_BUTTON_Y)
	check(scene.run.phase == "battle","Y launches after a complete solve")
	scene._refresh()
	check_footer()
	await press(JOY_BUTTON_B)
	check(scene.run.bloom_box != previous,"Can change the location during battle before the effect fires")
	for dims in [Vector2i(720,1280),Vector2i(1280,800)]:
		root.size = dims
		await frames(4)
		scene._layout_ui()
		check_footer()
	var gate: int = scene.run.bloom_boxes()[0]
	for i in scene.run.bloom_boxes():
		if scene.run.bloom_covers(i,scene.run.route[0]): gate = i
	scene.run.set_bloom(gate)
	for tick in 500:
		scene.run.update(0.05)
		if scene.run.bloom_used or scene.run.phase != "battle": break
	scene._refresh()
	check(scene.run.bloom_used and scene._bloom_control.disabled,"Bloom locks after the trigger")
	var clone = scene.RunScript.new()
	check(clone.load_data(JSON.parse_string(JSON.stringify(scene.run.save_data()))) and clone.bloom_used,"Resume preserves the spent charge")
	await press(JOY_BUTTON_B)
	check(scene.run.bloom_box == gate,"B cannot spend a second charge")
	print("BLOOM_CONTROLS_%s %d checks / %d failures" % ["PASS" if not failures else "FAIL",checks,failures])
	scene.queue_free()
	await frames()
	quit(1 if failures else 0)
