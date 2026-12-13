extends SceneTree
## Distinct upgrade silhouettes, combat accents and perfect-wave cleanup.
## Pass --art-captures after -- to save native or canvas frames on a real display.
const Run = preload("res://scripts/run.gd")
const Native = preload("res://scripts/board.gd")
const Canvas = preload("res://scripts/board_canvas.gd")
const BattleArt = preload("res://scripts/battle_art.gd")
var checks := 0
var failures := 0
var captures := false

func _initialize() -> void:
	call_deferred("exercise")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func snapshot(label: String) -> void:
	if not captures: return
	await process_frame
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://build/wild-art")
	DirAccess.make_dir_recursive_absolute(dir)
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(dir.path_join(label+".png")) == OK, "Save " + label)

func exercise() -> void:
	captures = "--art-captures" in OS.get_cmdline_user_args()
	if captures and DisplayServer.get_name() == "headless":
		push_error("Captures require a real display")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280,800)
	await exercise_board(false)
	await exercise_board(true)
	print("WILD_ART: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func exercise_board(canvas: bool) -> void:
	root.disable_3d = canvas
	var prefix := "canvas-" if canvas else "native-"
	var model = Run.new()
	model.new_run(784217,{"mode":"campaign","puzzle_difficulty":"easy","combat_difficulty":"easy"})
	var placed: Array[int] = []
	for cell in range(81):
		if model.board[cell] == 0 and (cell%2 == 0 or cell/9 == 4):
			check(model.place(cell,model.solution[cell]).ok, "Place tower")
			placed.append(cell)
	model.advance_phase()
	model.credits = 10000
	model.update(1.0)
	var board = Canvas.new() if canvas else Native.new()
	root.add_child(board)
	board.setup(model)
	board.set_board_rect(Rect2(112,20,1056,760))
	for i in 30: board.tick(0.05)
	for index in placed.size():
		for upgrade in range(index%5):
			check(model.upgrade_tower(placed[index]).ok, "Buy upgrade")
	board.tick(0.01)
	if not canvas:
		for index in range(5):
			var entry: Dictionary = board._tower_nodes[placed[index]]
			check(entry.leaves == null if index == 0 else entry.leaves.get_child_count() == BattleArt.leaves(index+1,Color.WHITE).size(), "Tier %d silhouette" % (index+1))
	var first := placed[0]
	check(model.upgrade_family(int(model.towers[first].number)).ok,"Buy family upgrade")
	board.tick(0.01)
	for tick in 8: board.tick(0.05)
	if not canvas: check(board._tower_nodes[first].leaves != null, "Family upgrade redraws tower")
	await snapshot(prefix+"growth")
	model.advance_phase()
	model.drain_events()
	model.towers[first].cooldown = 0.052
	var tower_before: Dictionary = model.towers[first].duplicate(true)
	var rng_before: int = model.rng.state
	board.tick(0.02)
	if not canvas: check(board._tower_nodes[first].head.position.y > board._tower_nodes[first].head_y, "Windup")
	var tank := {"id":100,"kind":"tank","pos":Vector2(4,4),"hp":100.0,"max_hp":100.0,"slow_time":0.0,"progress":0.0}
	model.enemies.append(tank)
	board.tick(0.02)
	model._damage(tank,58.0,Color("87dfff"),false,first)
	var impact: Dictionary = model.drain_events()[0]
	check(BattleArt.heavy_hit(impact), "High-damage tower event")
	for count in 12: board.play_event(impact)
	check(board._heavy_clock == board._clock, "Heavy hit accepted")
	check(board._effects.size() < 22 if canvas else board._particles.size() < 22, "Same-frame hits accent once")
	if not canvas:
		var count: int = board._particles.size()
		board.tick(0.01)
		check(board._particles.size() == count+4, "Damaged tank loses its plates")
		board.tick(0.01)
		check(board._particles.size() == count+4, "Plate shards fire once")
	model.enemies.clear()
	board.play_event({"type":"kill","kind":"boss","pos":Vector2(4,4)})
	for tick in 4: board.tick(0.05)
	await snapshot(prefix+"crown")
	check(model.towers[first] == tower_before and model.rng.state == rng_before,"Art cannot alter state")
	model.phase = "loot"
	model.wave_damage = 1
	board.play_event({"type":"phase","phase":"loot"})
	check(board._flower_clock < 0, "A leaking wave has no flourish")
	model.wave_damage = 0
	board.play_event({"type":"phase","phase":"loot"})
	for tick in 10: board.tick(0.05)
	check(board._flower_clock >= 0, "Perfect clear recognized")
	if not canvas: check(board._tower_nodes[first].flower != null, "Flower opens")
	await snapshot(prefix+"perfect")
	for tick in 20: board.tick(0.05)
	if not canvas:
		check(board._tower_nodes[first].flower == null and board._particles.is_empty(), "Clear flourish expires")
	else: check(board._effects.is_empty(), "Clear flourish expires")
	board.set_reduced_motion(true)
	board.play_event({"type":"phase","phase":"won"})
	board.play_event(impact)
	check(board._flower_clock < 0 and board._heavy_clock < board._clock, "Reduced motion suppresses flourish")
	model.phase = "battle"
	board.tick(0.02)
	if not canvas: check(is_equal_approx(board._tower_nodes[first].head.position.y,board._tower_nodes[first].head_y),"No charge movement")
	board.queue_free()
	await process_frame
