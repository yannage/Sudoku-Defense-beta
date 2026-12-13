extends SceneTree
## Biomes must be cosmetic, deterministic and safe to restore at any round.
const Biomes = preload("res://scripts/garden_biomes.gd")
const Native = preload("res://scripts/board.gd")
const Canvas = preload("res://scripts/board_canvas.gd")
const Run = preload("res://scripts/run.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void:
	call_deferred("exercise")

func exercise() -> void:
	var garden = Biomes.new()
	var colors: Array[Color] = []
	for number in range(1,51):
		garden.refresh(number)
		check(garden.chapter == (number-1)/10,"Chapter for round %d" % number)
		check(not garden.refresh(number),"No rebuild on repeated frames")
		if not colors.has(Biomes.SKY[garden.chapter]): colors.append(Biomes.SKY[garden.chapter])
		var safe := true
		for block: Dictionary in garden.pieces:
			var x: float = absf(block.pos.x) - 0.5*block.size.x
			var height: float = block.pos.y + 0.5*block.size.y
			# Even in the most oblique combat view, no corner of a voxel
			# can project onto a cell in front of the playable surface.
			if x - maxf(height,0.0)*1.27 < 4.5: safe = false
		check(safe,"Garden clears all tiles, round %d" % number)
	check(colors.size() == 5,"Distinct skies for all chapters")
	var model = Run.new()
	model.new_run(2046,{"mode":"campaign"})
	var native := Native.new()
	var canvas := Canvas.new()
	root.size = Vector2i(1280,800)
	for node in [native,canvas]:
		root.add_child(node)
		node.setup(model)
		node.set_board_rect(Rect2(246,118,838,562))
	var original_sky: Color = native._environment.background_color
	for number in [1,11,21,31,41,50,1]:
		model.round_no = number
		var before: Dictionary = model.save_data().duplicate(true)
		native.tick(0.05)
		canvas.tick(0.05)
		check(native._garden.pieces == canvas._garden.garden.pieces,"Native and canvas share the same chapter")
		check(native._garden._islands.visible_instance_count == native._garden.pieces.size(),"Gardens visible at Deck size")
		check(native._garden._dust.visible_instance_count == 0,"No ambient motion in Solve")
		check(model.save_data() == before,"Changing scenery leaves the run untouched")
	check(native._environment.background_color == original_sky,"Return to the meadow")
	model.advance_phase()
	for i in range(24): native.tick(0.05)
	check(native._garden._dust.visible_instance_count == Biomes.DUST_COUNT,"Motes during Prepare")
	native.set_reduced_motion(true)
	native.tick(0.05)
	check(native._garden._dust.visible_instance_count == 0,"Reduced motion hides the motes")
	for node in [native,canvas]:
		node.set_board_rect(Rect2(10,10,548,548))
		node.tick(0.05)
	check(native._garden._islands.visible_instance_count == native._garden.ledge_count and not canvas._garden._wide,"Narrow HUDs retain only edge plants")
	native.queue_free()
	canvas.queue_free()
	await process_frame
	print("GARDEN_BIOMES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
