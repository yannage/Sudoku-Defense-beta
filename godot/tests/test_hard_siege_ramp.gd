extends SceneTree

const Run = preload("res://scripts/run.gd")
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	for difficulty in ["easy", "medium", "hard"]:
		var run := _run(difficulty)
		for round_number in range(1, 51):
			run.round_no = round_number
			var stage := round_number - 1
			var base: float = _original_health(run)
			var bonus: float = 0.0
			if difficulty == "hard":
				bonus = 0.05 * minf(3.0, maxf(0.0, round_number - 2.0)) + 0.02 * minf(5.0, maxf(0.0, round_number - 5.0))
			var stats: Dictionary = run.wave_stats()
			_check(is_equal_approx(float(stats.health), base * (1.0 + bonus)), "Expected HP scaling: %s round %d" % [difficulty, round_number])
			_check(int(stats.count) == roundi((12.0 + floorf(round_number * 0.58)) * float(Run.DIFFICULTIES[difficulty].count)), "Enemy count stays unchanged")
			_check(is_equal_approx(float(stats.speed), (1.0 + minf(0.55, stage * 0.011)) * float(Run.DIFFICULTIES[difficulty].speed)), "Speed stays unchanged")
			_check(is_equal_approx(float(stats.spawn_interval), maxf(0.35, 0.94 - stage * 0.0105)), "Spacing stays unchanged")
			_check(bool(stats.boss) == (round_number % 5 == 0), "Boss cadence stays unchanged")

	var active := _run("hard")
	active.round_no = 10
	_check(active.advance_phase().ok, "Enter prep")
	var preview: Dictionary = active.wave_forecast().groups[0]
	var prepared_save: Dictionary = active.save_data()
	prepared_save.state.erase("hard_hp_ramp")
	var prepared := _run("hard")
	_check(prepared.load_data(prepared_save) and prepared.advance_phase().ok, "Prepatch prep save can launch")
	_check(is_equal_approx(float(prepared.wave_stats().health), _original_health(prepared) * 1.25), "Legacy prep save gets the ramp on launch")

	_check(active.advance_phase().ok, "Launch Hard wave")
	var current_save: Dictionary = active.save_data()
	var resumed := _run("hard")
	_check(resumed.load_data(current_save), "Resume current build wave")
	resumed.update(0.7)
	_check(resumed.enemies.size() == 1 and is_equal_approx(float(resumed.enemies[0].max_hp), float(preview.health)), "Current build spawn matches preview after save/load")
	current_save.state.erase("hard_hp_ramp")
	var legacy := _run("hard")
	_check(legacy.load_data(current_save), "Resume prepatch active wave")
	legacy.update(0.7)
	_check(legacy.enemies.size() == 1 and is_equal_approx(float(legacy.enemies[0].max_hp), _original_health(legacy)), "Legacy wave keeps original enemy HP")
	var legacy_again := _run("hard")
	_check(legacy_again.load_data(legacy.save_data()) and is_equal_approx(float(legacy_again.wave_stats().health), _original_health(legacy_again)), "Re-saving keeps legacy wave HP until next launch")
	print("HARD_SIEGE_RAMP_%s: %d/%d passed" % ["PASS" if failures == 0 else "FAIL", checks - failures, checks])
	quit(1 if failures > 0 else 0)

func _run(difficulty: String) -> RefCounted:
	var run := Run.new()
	run.new_run(1023, {"mode": "locked", "puzzle_difficulty": "hard", "combat_difficulty": difficulty})
	return run

func _original_health(run: RefCounted) -> float:
	var stage: int = int(run.round_no) - 1
	return 28.0 * (1.0 + 0.12 * stage) * pow(1.025, stage) * float(Run.DIFFICULTIES[run.combat_difficulty].hp)

func _check(passed: bool, message: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error(message)
