extends SceneTree
## Model and shared voxel/canvas geometry. bloom_controls exercises the live HUD.
const Run = preload("res://scripts/run.gd")
const Art = preload("res://scripts/bloom_art.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_eligibility()
	_charge_and_effects()
	_resume()
	print("BLOOM_FORMATIONS_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func trial(count: int = 18):
	var run = Run.new()
	run.new_run(2046,{"puzzle_difficulty":"medium","combat_difficulty":"hard"})
	run.round_no = 15
	run._new_board()
	for i in range(81):
		if run.towers.size() == count: break
		var cell := (i * 37) % 81
		if run.board[cell] == 0: run.place(cell,run.solution[cell])
	return run

func _eligibility() -> void:
	var run = trial(45)
	var art = Art.new()
	art.refresh(run,0.0,false)
	check(not run.cycle_bloom_shape(40).ok and art.lines.is_empty() and art.roots.is_empty(),"No targeting during Solve")
	run.advance_phase()
	check(run.bloom_shape == 0 and run.bloom_boxes().has(run.bloom_box),"Prepare starts with auto box")
	var seed_cell: int = run.towers.keys().back()
	var before: Dictionary = run.save_data()
	for shape in [1,2,0]:
		var result: Dictionary = run.cycle_bloom_shape(seed_cell)
		check(result.ok and run.bloom_shape == shape and result.shape == shape,"Cycles through legal shapes")
		check(run.bloom_covers(run.bloom_box,run.cell_position(seed_cell)),"A legal selected seed anchors every shape")
		var choices: Array = run.bloom_boxes()
		check(not choices.is_empty() and not run.set_bloom(9).ok,"Only indices 0..8 are eligible")
		for region in choices:
			check(run.set_bloom(region).ok,"Choose another location")
			art.refresh(run,0.016,false)
			var lit := 0
			var matches := true
			for cell in range(81):
				if art.highlights(cell): lit += 1
				if art.highlights(cell) != run.bloom_covers(region,run.cell_position(cell)): matches = false
			check(lit == 9 and matches,"Preview covers exactly the nine affected tiles")
			var points: PackedVector2Array = run.bloom_segments(region)
			check(points.size() > 0 and points.size() % 2 == 0,"Positive length of previewed lane")
			for p in points: check(run.bloom_covers(region,p),"Segment endpoints in selected region")
	check(run.save_data().rng_state == before.rng_state,"No RNG consumed by preview")
	var empty = trial(0)
	empty.advance_phase()
	check(not empty.cycle_bloom_shape().ok and empty.bloom_shape == 0 and empty.bloom_box == -1,"No legal tower, no targeting")
	var sparse = trial(1)
	sparse.advance_phase()
	var tower: int = sparse.towers.keys()[0]
	check(sparse.cycle_bloom_shape((tower+41)%81).ok and sparse.bloom_box == tower/9,"Fallback to the nearest planted row")
	sparse.towers[tower].illegal = true
	check(sparse.bloom_boxes().is_empty(),"Emergency seeds cannot unlock a formation")

func _charge_and_effects() -> void:
	var hits: Array[float] = []
	var speeds: Array[float] = []
	for shape in range(3):
		var run = trial()
		run.advance_phase()
		for i in range(shape): run.cycle_bloom_shape(40)
		run.advance_phase()
		run._spawn()
		var enemy: Dictionary = run.enemies[0]
		enemy.kind = "tank"
		enemy.hp = 9000.0
		enemy.pos = run.bloom_center(run.bloom_box)
		enemy.underground = true
		run._bloom_tick(0.05)
		check(not run.bloom_used,"Burrowing boss cannot trigger roots")
		enemy.underground = false
		run._bloom_tick(0.05)
		check(run.bloom_used and run.bloom_hits == 1 and run.bloom_remaining == run.bloom_duration(),"One trigger starts the formation")
		hits.append(9000.0 - enemy.hp)
		speeds.append(enemy.slow)
		var art = Art.new()
		art.refresh(run,0.016,false)
		check(art.active and not art.roots.is_empty(),"Triggered formation grows roots")
		var late: Dictionary = art.roots.back()
		check(art.growth(late,run.bloom_remaining,false) == 0.0 and art.growth(late,run.bloom_remaining,true) == 1.0,"Reduced motion bypasses the cascade")
		run._bloom_tick(0.65)
		art.refresh(run,0.016,false)
		check(art.growth(late,run.bloom_remaining,false) == 1.0,"Cascading roots fully extend")
		check(run.bloom_hits == 1 and not run.cycle_bloom_shape(40).ok and not run.set_bloom(0).ok,"No re-hit or second charge")
		run._bloom_tick(3.0)
		art.refresh(run,0.016,false)
		check(not art.active and art.box == -1 and art.roots.is_empty(),"Expired formation clears")
	check(hits[1] > hits[0] and hits[0] > hits[2],"Row is the strongest damage burst")
	check(speeds[2] < speeds[0] and speeds[0] < speeds[1],"Column is the deepest slow")

func _resume() -> void:
	var run = trial()
	run.advance_phase()
	var old: Dictionary = run.save_data()
	old.state.bloom.erase("shape")
	var clone = Run.new()
	check(clone.load_data(old) and clone.bloom_shape == 0 and clone.bloom_box == run.bloom_box,"Pre-formation Bloom saves map to the same box")
	for bad in [-1,3,1.5,"1",null]:
		old.state.bloom.shape = bad
		check(not clone.load_data(old),"Malformed shape rejected")
	for shape in [1,2]:
		run = trial()
		run.advance_phase()
		for i in range(shape): run.cycle_bloom_shape(0)
		var gate: int = run.bloom_boxes()[0]
		for region in run.bloom_boxes():
			if run.bloom_covers(region,run.route[0]): gate = region
		run.set_bloom(gate)
		check(clone.load_data(JSON.parse_string(JSON.stringify(run.save_data()))) and clone.bloom_shape == shape and clone.bloom_box == gate,"Chosen line restored")
		run.advance_phase()
		for i in range(900):
			run.update(0.05)
			if run.bloom_used or run.phase != "battle": break
		check(run.bloom_used,"Live wave reached formation")
		check(clone.load_data(JSON.parse_string(JSON.stringify(run.save_data()))) and clone.bloom_shape == shape and clone.bloom_used,"Mid-wave line remains spent")
		for i in range(1000):
			if run.phase != "battle": break
			run.update(0.05)
			clone.update(0.05)
		check(run.phase == "loot" and run.wave_damage == clone.wave_damage and run.kills == clone.kills and run.bloom_hits == clone.bloom_hits,"Resume preserves combat outcome")
		run.next_round()
		check(run.bloom_shape == 0 and not run.bloom_used and run.bloom_box == -1,"Next board resets formation and charge")
