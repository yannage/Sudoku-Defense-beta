class_name DefenseRun
extends RefCounted

const WildBoss = preload("res://scripts/wild_boss.gd")
const Sudoku = preload("res://scripts/sudoku.gd")
const Loot = preload("res://scripts/loot.gd")
const AchievementFacts = preload("res://scripts/achievement_facts.gd")
const COLORS: Array[String] = ["6de8ff", "a4c7ff", "c6a0ff", "ffae68", "fb86c3", "9be878", "ffe188", "bb9bff", "dec3ed"]
const DIFFICULTIES: Dictionary = {
	"easy":{"clues":48, "duration":150.0, "hp":0.72, "speed":0.85, "count":0.85, "reward":0.9},
	"medium":{"clues":36, "duration":120.0, "hp":1.0, "speed":1.0, "count":1.0, "reward":1.0},
	"hard":{"clues":27, "duration":100.0, "hp":1.3, "speed":1.1, "count":1.18, "reward":1.25}
}
const TARGET_PRIORITIES: Array[String] = ["first", "strongest", "nearest"]
const ENEMY_KINDS: Array[String] = ["grunt", "runner", "swarm", "tank", "boss"]
# Fixed, authored Hard Siege encounters using the original enemy and reward counts.
const ENCOUNTER_PLAN_V1 := 1
const ENCOUNTER_PLAN_V2 := 2
const ENCOUNTER_PLAN_V3 := 3
const ENCOUNTER_PLAN_V4 := 4
const ENCOUNTER_PLAN_V5 := 5
const ENCOUNTER_PLAN_V6 := 6
const LATE_GRAVITY_OFF_BALANCE_SECONDS := 0.85
const BLINK_CHARGE_DISTANCE := 0.9
const BLINK_MIN_CLEARANCE := 1.75
const BLINK_COLOR := Color("deb2ff")
const SHIELD_ESCORT_RADIUS := 1.5
const HARD_ENCOUNTERS := {
	5: {
		"slots":["grunt","grunt","swarm","grunt","runner","runner","grunt","swarm","grunt","tank","shield_escort","runner","runner","swarm","grunt","grunt","boss"],
		"delays":{3:0.55,4:0.18,5:1.45,9:1.24,10:0.18,11:0.16,12:1.44,15:1.14},
		"note":"Two runner bursts follow the lead enemies. Frost and downstream towers can catch runners; splash bypasses the Shield Escort's one-use intercept."
	},
	10: {
		"slots":["grunt","grunt","swarm","runner","runner","grunt","tank","boss","tank","runner","runner","grunt","swarm","grunt","grunt","runner","swarm","grunt","grunt","grunt"],
		"delays":{2:0.65,3:0.18,4:1.42,6:0.25,7:0.22,8:0.18,9:0.18,10:1.45,14:1.05,16:1.0},
		"note":"The boss arrives mid-wave with tanks and runners. Keep some towers on First to catch runners rather than focusing every tower on Strongest."
	}
}
const HARD_ENCOUNTERS_V2 := {
	5: {
		"slots":["grunt","grunt","swarm","grunt","runner","runner","grunt","swarm","grunt","tank","shield_escort","runner","runner","swarm","grunt","grunt","boss"],
		"delays":{3:0.55,4:0.12,5:1.45,9:0.60,10:0.12,11:0.12,12:1.44,15:1.14},
		"runner_factor":1.72,
		"note":"Two tight runner packs follow the lead enemies. Cover a second stretch of the route with frost or rapid fire. The cyan escort draws one direct hit away from an ally; splash still lands."
	},
	10: {
		"slots":["grunt","grunt","swarm","runner","runner","grunt","shield_escort","boss","tank","blink_runner","blink_runner","grunt","swarm","grunt","grunt","runner","swarm","grunt","grunt","grunt"],
		"delays":{2:0.65,3:0.15,4:1.42,6:0.25,7:0.22,8:0.18,9:0.26,10:1.45,14:1.05,16:1.0},
		"runner_factor":1.62,
		"note":"The escort and boss draw fire while violet Blink Runners jump once to a marked landing point. Frost pauses the blink; downstream towers on First can catch the runners."
	}
}
# Round 5 only: escorts keep pace with two distinct runner packets.
const HARD_ENCOUNTERS_V3 := {
	5: {
		"slots":["grunt","grunt","swarm","grunt","shield_escort","runner","runner","grunt","swarm","grunt","shield_escort","runner","runner","swarm","grunt","grunt","boss"],
		"delays":{3:0.60,4:0.28,5:0.12,6:1.05,9:0.60,10:0.26,11:0.16,12:1.06,15:1.14},
		"runner_factor":1.88,
		"escort_factor":1.57,
		"note":"Two cyan escorts lead fast runner groups. Their shields intercept one direct hit each. Spread fire along the route; frost slows runners and splash still hits the whole group."
	}
}
# Round 15 combines the familiar counters without making the boss a health wall.
const HARD_ENCOUNTERS_V4 := {
	15: {
		"slots":["grunt","grunt","swarm","runner","runner","grunt","tank","shield_escort","boss","grunt","blink_runner","blink_runner","swarm","grunt","grunt","tank","grunt","runner","runner","swarm","grunt","grunt","grunt","grunt"],
		"delays":{2:0.28,3:0.18,4:1.15,6:0.30,7:0.22,8:0.28,9:0.30,10:0.22,11:1.45,14:0.48,15:0.35,16:0.28,17:0.14,18:1.14},
		"runner_factor":1.76,
		"escort_factor":1.19,
		"note":"A shielded escort and mid-wave boss occupy your front line. Two violet runners then jump to the marked tile, followed by a last rush. Keep coverage beyond the marker; Frost can delay jumps."
	}
}
# Hard Siege polish preserves prior battle plans for suspended waves.
# Round 5 tests coverage, not raw DPS. Round 20 reuses earned mechanics under
# sustained pressure instead of hiding a health increase behind the boss.
const HARD_ENCOUNTERS_V5 := {
	5: {
		"slots":["grunt","grunt","swarm","grunt","shield_escort","runner","runner","grunt","swarm","grunt","shield_escort","runner","runner","swarm","grunt","grunt","boss"],
		"delays":{3:0.60,4:0.16,5:0.10,6:0.80,9:0.42,10:0.16,11:0.10,12:0.88,15:1.14},
		"runner_factor":2.24,
		"escort_factor":1.80,
		"note":"Two tight packs put Cyan Shields in front of fast runners. Use Frost or splash to break each pack, and put a tower on First farther along the route."
	},
	20: {
		"slots":["grunt","grunt","swarm","grunt","runner","shield_escort","blink_runner","runner","grunt","swarm","runner","grunt","boss","shield_escort","blink_runner","runner","swarm","grunt","grunt","tank","runner","runner","swarm","grunt","grunt","swarm","grunt"],
		"delays":{4:0.38,5:0.18,6:0.20,7:0.95,11:0.24,12:0.24,13:0.18,14:0.22,15:0.86,19:0.20,20:0.15,21:0.95},
		"runner_factor":1.82,
		"escort_factor":1.34,
		"note":"Two violet blink threats are separated by an escorted boss. Reserve coverage beyond the landing marker; leave some towers on First while others focus the boss."
	}
}
const WRONG_GUESS_PENALTY_SECONDS: float = 5.0

# Version the whole campaign, not just the current formation. An existing
# 0.3.39 save keeps its original income, speed, targeting and rewards.
var modern := true
# One optional rush per Prepare. Medals only decorate this run.
var overgrowth := false
var wild_medals := 0
var wild_best := 0
var gear_presets: Dictionary = {}
var pinned_kind := ""
var _slot_wave_id := 0
var slot_history: Array[Dictionary] = []
# All three formations use nine cells and share a single charge. Keep the
# existing 0..8 save index for the selected box, row or column.
enum BloomShape { BOX, ROW, COLUMN }
var bloom_shape: int = BloomShape.BOX
var bloom_box := -1
var bloom_used := false
var bloom_hits := 0
var bloom_remaining := 0.0
var wave_damage := 0
var wave_leaks: Dictionary = {}
const BLOOM_TIME := 2.0
const BLOOM_DURATION := [BLOOM_TIME, 1.35, 1.5]
const BLOOM_DAMAGE := [0.85, 1.12, 0.55]
const BLOOM_SPEED := [0.40, 0.80, 0.28]
const BLOOM_EXTENTS := [Vector2(1.5,1.5), Vector2(4.5,0.5), Vector2(0.5,4.5)]
const BLOOM_COLOR := Color("83e7c1")
const VOLLEY_WINDOW := 0.48
const SHARED_HIT_FACTOR := 0.32

var phase: String = "solve"
var round_no: int = 1
var max_rounds: int = 50
var mode: String = "campaign"
var solve_pace := "timed"
var puzzle_difficulty: String = "easy"
var combat_difficulty: String = "easy"
var seed_value: int = 1
var board: Array[int] = []
var solution: Array[int] = []
var givens: Array[bool] = []
var towers: Dictionary = {}
var enemies: Array[Dictionary] = []
var route: Array[Vector2] = []
var recent_moves: Array[int] = []
var credits: int = 40
var fragments: int = 0
var health: float = 30.0
var max_health: float = 30.0
var score: int = 0
var timer: float = 150.0
var kills: int = 0
var spawned: int = 0
var spawn_total: int = 0
var items: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var family_levels: Array[int] = []
var inventory: Array[int] = []
var passives: Dictionary = {"power":0, "salvage":0, "vitality":0}
var active_effects: Array[Dictionary] = []
var corruption: int = 0
var combo: int = 0
var round_solved: int = 0
var route_length: float = 1.0
var solve_duration: float = 150.0
var last_wave_bonus: int = 0
var battle_time: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_id: int = 1
var _events: Array[Dictionary] = []
var _route_distances: Array[float] = []
var _spawn_clock: float = 0.0
var _battle_plan_version: int = 0
var _wild_boss := false
var boss_adds := 0
var _settled: bool = false
var _rewarded_units: Array[String] = []
var _locked_puzzle: String = "easy"
var _locked_combat: String = "easy"
var _hinting: bool = false
var combat_report: Dictionary = {"complete":true,"damage":0.0,"core_damage":0,"leaks":{},"towers":{}}
var achievement_stats: Dictionary = AchievementFacts.create("",false)

func achievement_snapshot() -> Dictionary:
	var result: Dictionary = achievement_stats.duplicate(true)
	result.merge({"mode":mode,"phase":phase,"round":round_no,"max_rounds":max_rounds,"puzzle_difficulty":puzzle_difficulty,"combat_difficulty":combat_difficulty})
	return result

# The application provides IDs only for real player runs, never guide/test runs.
# Attaching an ID to an older save does not invent its missing history.
func enable_achievement_tracking(run_id: String) -> bool:
	if run_id.is_empty() or not AchievementFacts.valid_id(run_id): return false
	if not str(achievement_stats.run_id).is_empty(): return achievement_stats.run_id == run_id
	achievement_stats.run_id = run_id
	return true

func _achievement_board() -> void:
	if bool(achievement_stats.current_round.board_complete): return
	for cell in range(81):
		if board[cell] != solution[cell]: return
	achievement_stats.current_round.board_complete = true
	achievement_stats.current_round.board_complete_in_solve = phase == "solve"
	AchievementFacts.count(achievement_stats,"completed_boards")
	if puzzle_difficulty == "hard": AchievementFacts.earn(achievement_stats,"SD_HARD_GRID")
	if bool(achievement_stats.current_round.complete_history) and int(achievement_stats.current_round.counters.hints) == 0:
		achievement_stats.current_round.board_complete_no_hints = true
		AchievementFacts.earn(achievement_stats,"SD_NO_HINT_GRID")

func _achievement_modules(cell: int) -> void:
	var attachments: Array = towers[cell].attachments
	var kinds: Dictionary = {}
	var biggest_stack: int = 0
	for item: Dictionary in attachments:
		var kind: String = str(item.kind)
		kinds[kind] = int(kinds.get(kind,0)) + 1
		biggest_stack = maxi(biggest_stack,int(kinds[kind]))
		AchievementFacts.see(achievement_stats,"module_kinds",kind)
	AchievementFacts.maximum(achievement_stats,"modules_on_tower",attachments.size())
	AchievementFacts.maximum(achievement_stats,"distinct_module_kinds",kinds.size())
	AchievementFacts.maximum(achievement_stats,"same_module_kind",biggest_stack)
	AchievementFacts.earn(achievement_stats,"SD_FIRST_MODULE")
	if attachments.size() == 5: AchievementFacts.earn(achievement_stats,"SD_FIVE_SOCKETS")
	if biggest_stack >= 2: AchievementFacts.earn(achievement_stats,"SD_STACK_MODULES")
	if kinds.size() >= 3: AchievementFacts.earn(achievement_stats,"SD_THREE_EFFECTS")

func _achievement_wave() -> void:
	AchievementFacts.count(achievement_stats,"waves_cleared")
	var families: Array[int] = []
	var priorities: Array[String] = []
	for tower: Dictionary in towers.values():
		if bool(tower.illegal): continue
		var number: int = int(tower.number)
		var priority: String = str(tower.get("target_priority","first"))
		if not families.has(number): families.append(number)
		if not priorities.has(priority): priorities.append(priority)
	var incomplete: bool = false
	for cell in range(81):
		if board[cell] != solution[cell]: incomplete = true
	var record: Dictionary = achievement_stats.current_round.duplicate(true)
	record.merge({"mode":mode,"puzzle_difficulty":puzzle_difficulty,"combat_difficulty":combat_difficulty,"legal_families":families.size(),"target_priorities":priorities.size(),"grid_incomplete":incomplete})
	achievement_stats.waves.append(record)
	AchievementFacts.earn(achievement_stats,"SD_FIRST_CLEAR")
	if families.size() == 9: AchievementFacts.earn(achievement_stats,"SD_NINE_FAMILIES")
	if priorities.size() == 3: AchievementFacts.earn(achievement_stats,"SD_TARGET_LINEUP")
	if incomplete: AchievementFacts.earn(achievement_stats,"SD_UNFINISHED_CLEAR")
	if int(record.counters.illegal_placements) >= 3: AchievementFacts.earn(achievement_stats,"SD_CORRUPT_CLEAR")
	if round_no % 5 == 0 and bool(record.complete_history) and int(record.counters.leaks) == 0 and int(record.counters.boss_kills) > 0:
		AchievementFacts.earn(achievement_stats,"SD_BOSS_WAVE_CLEAN")
	if mode in ["campaign","locked"]:
		if round_no == 10: AchievementFacts.earn(achievement_stats,"SD_ROUND_10")
		if round_no == 25: AchievementFacts.earn(achievement_stats,"SD_ROUND_25")
		if round_no == 50 and max_rounds == 50:
			AchievementFacts.earn(achievement_stats,"SD_CAMPAIGN_CLEAR")
			if mode == "locked": AchievementFacts.earn(achievement_stats,"SD_LOCKED_CLEAR")
			if bool(achievement_stats.complete_history) and achievement_stats.waves.size() == 50 and int(achievement_stats.counters.illegal_placements) == 0:
				AchievementFacts.earn(achievement_stats,"SD_CLEAN_CAMPAIGN")

func _empty_combat_report(complete: bool) -> Dictionary:
	return {"complete":complete,"damage":0.0,"core_damage":0,"leaks":{},"towers":{}}

# Combat accounting is optional. Old saves remain playable and clearly label
# partial reports; malformed optional history is discarded rather than trusted.
func _read_combat_report(value: Variant) -> Dictionary:
	var empty: Dictionary = _empty_combat_report(false)
	if not value is Dictionary: return empty
	if not value.get("complete") is bool or not value.get("leaks") is Dictionary or not value.get("towers") is Dictionary: return empty
	for key in ["damage","core_damage"]:
		if not value.get(key) is float and not value.get(key) is int: return empty
		if not is_finite(float(value[key])) or float(value[key]) < 0.0: return empty
	for kind: Variant in value.leaks:
		if not ENEMY_KINDS.has(str(kind)): return empty
		var count: Variant = value.leaks[kind]
		if not count is int and not count is float: return empty
		if not is_finite(float(count)) or float(count) < 0.0 or float(count) != floorf(float(count)): return empty
	if value.towers.size() > 4050: return empty
	for key: Variant in value.towers:
		var record: Variant = value.towers[key]
		if not record is Dictionary: return empty
		for field in ["round","cell","number","damage","kills"]:
			if not record.get(field) is int and not record.get(field) is float: return empty
			if not is_finite(float(record[field])) or float(record[field]) < 0.0: return empty
		if int(record.round) < 1 or int(record.round) > 50 or int(record.cell) > 80 or int(record.number) < 1 or int(record.number) > 9: return empty
		if str(key) != "%d:%d" % [int(record.round),int(record.cell)]: return empty
	return value.duplicate(true)

func retry_options() -> Dictionary:
	var options := {"mode":mode,"puzzle_difficulty":_difficulty(_locked_puzzle),"combat_difficulty":_difficulty(_locked_combat)}
	if solve_pace == "untimed": options.solve_pace = solve_pace
	return options

func new_run(run_seed: int, options: Dictionary = {}) -> void:
	modern = true
	wild_medals = 0
	wild_best = 0
	gear_presets = {}
	pinned_kind = ""
	seed_value = run_seed
	rng.seed = run_seed
	mode = str(options.get("mode", "campaign"))
	solve_pace = "untimed" if options.get("solve_pace") == "untimed" else "timed"
	if not ["campaign","freeplay","locked"].has(mode): mode = "campaign"
	puzzle_difficulty = _difficulty(str(options.get("puzzle_difficulty", options.get("sudokuDifficulty", "easy"))))
	combat_difficulty = _difficulty(str(options.get("combat_difficulty", options.get("combatDifficulty", "easy"))))
	_locked_puzzle = puzzle_difficulty
	_locked_combat = combat_difficulty
	max_rounds = 1 if mode == "freeplay" else 50
	round_no = 1
	credits = 40
	fragments = 0
	health = 30.0
	max_health = 30.0
	score = 0
	kills = 0
	combat_report = _empty_combat_report(true)
	achievement_stats = AchievementFacts.create(str(options.get("achievement_run_id","")))
	_next_id = 1
	family_levels.clear()
	inventory.clear()
	for i in range(10):
		family_levels.append(1)
		inventory.append(1)
	passives = {"power":0, "salvage":0, "vitality":0}
	items.clear()
	chests.clear()
	active_effects.clear()
	_events.clear()
	for kind in ["rapid", "electric", "frost", "overclock"]:
		items.append(Loot.make_item(rng, "common", 1, _id(), kind))
	_new_board()

func _difficulty(value: String) -> String:
	return value if DIFFICULTIES.has(value) else "easy"

func _id() -> int:
	var result: int = _next_id
	_next_id += 1
	return result

func _new_board() -> void:
	_slot_wave_id = 0
	slot_history.clear()
	overgrowth = false
	bloom_shape = BloomShape.BOX
	bloom_box = -1
	bloom_used = false
	bloom_hits = 0
	bloom_remaining = 0.0
	wave_damage = 0
	wave_leaks = {}
	achievement_stats.current_round = AchievementFacts.new_round(round_no)
	var puzzle: Dictionary = Sudoku.make_puzzle(seed_value + round_no * 7919, puzzle_difficulty)
	board.assign(puzzle.board)
	solution.assign(puzzle.solution)
	givens.assign(puzzle.givens)
	phase = "solve"
	solve_duration = float(DIFFICULTIES[puzzle_difficulty].duration)
	timer = solve_duration if solve_pace == "timed" else 0.0
	towers.clear()
	enemies.clear()
	recent_moves.clear()
	_rewarded_units.clear()
	corruption = 0
	combo = 0
	round_solved = 0
	spawned = 0
	spawn_total = 0
	_battle_plan_version = 0
	_wild_boss = false
	boss_adds = 0
	battle_time = 0.0
	_settled = false
	_build_route()
	_emit("phase", {"phase":phase,"text":"Round %d · plant your defense" % round_no})

func _emit(type: String, data: Dictionary = {}) -> void:
	var event: Dictionary = data.duplicate()
	event.type = type
	_events.append(event)
	if _events.size() > 600:
		_events.pop_front()

func drain_events() -> Array[Dictionary]:
	var result: Array[Dictionary] = _events
	_events = []
	return result

func _ok(message: String, extras: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {"ok":true,"message":message}
	result.merge(extras, true)
	return result

func _fail(message: String, cell: int = -1) -> Dictionary:
	_emit("invalid", {"text":message,"cell":cell,"color":Color("ff7289")})
	return {"ok":false,"message":message}

func cell_position(cell: int) -> Vector2:
	return Vector2(cell % 9, cell / 9)

func color_for(number: int) -> Color:
	return Color(COLORS[clampi(number - 1, 0, 8)])

func candidates(cell: int) -> Array[int]:
	return Sudoku.candidates(board, cell)

func place(cell: int, number: int) -> Dictionary:
	if cell < 0 or cell >= 81 or number < 1 or number > 9:
		return _fail("Choose a square and a number.")
	if phase != "solve" and phase != "battle":
		return _fail("Plant during solve or battle.", cell)
	if board[cell] != 0:
		return _fail("Printed clues stay fixed." if givens[cell] else "Select this tower to upgrade it.", cell)
	var correct: bool = solution[cell] == number
	var illegal: bool = not correct or not Sudoku.legal(board, cell, number)
	if phase == "solve" and illegal:
		AchievementFacts.count(achievement_stats,"wrong_answers")
		combo = 0
		if solve_pace == "untimed":
			var rejection := {"reason":"wrong_answer","cell":cell,"number":number,"text":"Wrong answer. Try another number.","pos":cell_position(cell),"color":Color("ff7289")}
			_emit("invalid",rejection)
			return {"ok":false,"message":rejection.text,"reason":"wrong_answer","cell":cell,"number":number}
		var before: float = timer
		timer = maxf(0.0,timer-WRONG_GUESS_PENALTY_SECONDS)
		var penalty: float = before-timer
		var seconds: String = ("%.2f" % penalty).trim_suffix("0").trim_suffix("0").trim_suffix(".")
		if penalty > 0.0 and penalty < 0.01: seconds = "<0.01"
		var message: String = "Wrong answer · −%ss." % seconds
		if timer <= 0.0: message += " Solve time is up. Prepare your defense."
		var result: Dictionary = {"ok":false,"message":message,"reason":"wrong_answer","cell":cell,"number":number,"time_penalty":penalty,"remaining_time":timer}
		_emit("invalid", {"text":message,"reason":"wrong_answer","cell":cell,"number":number,"pos":cell_position(cell),"time_penalty":penalty,"remaining_time":timer,"color":Color("ff7289")})
		# End Solve synchronously: another input in this frame must not plant or
		# charge time after the penalty consumed the remaining Solve time.
		if timer <= 0.0: advance_phase()
		return result
	if phase == "battle":
		if inventory[number] <= 0: return _fail("Buy a reserve seed for 6 credits first.", cell)
		inventory[number] -= 1
	board[cell] = number
	if phase == "battle": AchievementFacts.count(achievement_stats,"battle_placements")
	towers[cell] = {"id":_id(),"cell":cell,"number":number,"illegal":illegal,"level":1,"attachments":[],"growth":0.0,"cooldown":rng.randf_range(0.0,0.20),"aim":cell_position(cell) + Vector2(0,-1),"target_priority":"first"}
	_emit("plant", {"cell":cell,"pos":cell_position(cell),"number":number,"illegal":illegal,"color":color_for(number),"text":"Emergency seed" if illegal else "Seed planted"})
	if illegal:
		corruption += 1
		AchievementFacts.count(achievement_stats,"illegal_placements")
	else:
		AchievementFacts.count(achievement_stats,"hinted_placements" if _hinting else "manual_placements")
		if not _hinting: AchievementFacts.earn(achievement_stats,"SD_FIRST_PLANT")
		round_solved += 1
		recent_moves.append(cell)
		if recent_moves.size() > 12: recent_moves.pop_front()
		if not _hinting:
			combo += 1
			var earned: int = 3 + mini(3, (combo - 1) / 3) + (1 if puzzle_difficulty == "hard" else 0)
			# A better solve still buys more options. The first nine placements
			# carry most of the spendable reward, with the score combo unchanged.
			if modern and round_solved > 9: earned = 1
			credits += earned
			score += 100 + mini(300, (combo - 1) * 25)
			_emit("reward", {"cell":cell,"pos":cell_position(cell),"text":"+%d credits" % earned,"color":Color("ffe188")})
		else:
			combo = 0
		_check_units(cell, not _hinting)
		AchievementFacts.maximum(achievement_stats,"combo",combo)
		_achievement_board()
		if phase == "solve":
			_build_route()
			if not board.has(0):
				_emit("grid_complete",{"cell":cell,"pos":cell_position(cell),"color":BLOOM_COLOR,"text":"Grid complete!"})
		elif modern and bloom_box < 0 and not bloom_used:
			_recommend_bloom()
	return _ok("Emergency tower planted. Corruption gives later enemies more health." if illegal else "Seed planted. Select it to add modules or upgrade.", {"cell":cell,"illegal":illegal})

func _check_units(cell: int, award: bool) -> void:
	var row: int = cell / 9
	var col: int = cell % 9
	var box: int = (row / 3) * 3 + col / 3
	var units: Dictionary = {"r%d" % row:[], "c%d" % col:[], "b%d" % box:[]}
	for i in range(9):
		units["r%d" % row].append(row * 9 + i)
		units["c%d" % col].append(i * 9 + col)
		units["b%d" % box].append(((box / 3) * 3 + i / 3) * 9 + (box % 3) * 3 + i % 3)
	for key: String in units:
		if _rewarded_units.has(key): continue
		var complete: bool = true
		for index: int in units[key]:
			if board[index] != solution[index]: complete = false
		if complete:
			_rewarded_units.append(key)
			if award:
				AchievementFacts.count(achievement_stats,"completed_rows" if key.begins_with("r") else ("completed_columns" if key.begins_with("c") else "completed_boxes"))
				AchievementFacts.earn(achievement_stats,"SD_FIRST_UNIT")
				var award_value := 2 if modern else 8
				credits += award_value
				score += 300
				_emit("reward", {"cell":cell,"pos":cell_position(cell),"text":"Unit complete · +%d" % award_value,"color":Color("ffe188")})

func hint(cell: int = -1) -> Dictionary:
	if phase != "solve": return _fail("Hints are available during solve.")
	if credits < 6: return _fail("A hint costs 6 credits.")
	if cell < 0 or cell >= 81 or board[cell] != 0:
		cell = -1
		var fewest: int = 10
		for i in range(81):
			if board[i] == 0:
				var count: int = candidates(i).size()
				if count < fewest:
					cell = i
					fewest = count
	if cell < 0: return _fail("The grid is complete.")
	credits -= 6
	AchievementFacts.count(achievement_stats,"hints")
	_hinting = true
	var result: Dictionary = place(cell, solution[cell])
	_hinting = false
	result.message = "Hint planted for 6 credits. No solve reward."
	result.number = solution[cell]
	return result

func toggle_overgrowth() -> bool:
	if not modern or phase != "prep": return false
	overgrowth = not overgrowth
	return true

func wild_tier() -> int:
	if not overgrowth or phase not in ["loot","won"]: return 0
	return 3 if wave_damage == 0 else (2 if wave_damage <= 3 else 1)

func wild_rating() -> String:
	return ["","Bronze Bloom","Silver Bloom","Gold Bloom"][wild_tier()]

func advance_phase() -> Dictionary:
	if phase == "solve":
		var expired := solve_pace == "timed" and timer <= 0.000001
		phase = "prep"
		timer = 0.0
		_build_route()
		if modern: _recommend_bloom()
		_emit("phase", {"phase":phase,"text":"Prepare · equip your towers","solve_time_expired":expired})
		return _ok("Equip modules and upgrade towers, then launch the wave.")
	if phase == "prep":
		phase = "battle"
		timer = 0.0
		spawned = 0
		spawn_total = int(wave_stats().count)
		_battle_plan_version = _upcoming_plan_version(spawn_total)
		_wild_boss = modern and round_no % 5 == 0
		_spawn_clock = 0.35 if modern else 0.6
		if modern:
			if not bloom_boxes().has(bloom_box): _recommend_bloom()
			# The Prepare animation already grew the planted towers. Enter
			# combat ready even when launch is pressed immediately.
			for tower: Dictionary in towers.values(): tower.growth = 1.0
		battle_time = 0.0
		enemies.clear()
		_emit("phase", {"phase":phase,"text":"OVERGROWTH" if overgrowth else "DEFEND THE GRID","color":Color("ffae68")})
		return _ok("Overgrowth! Each leak costs one extra core point." if overgrowth else "Wave launched. Use reserve seeds for extra towers.")
	if phase == "loot": return next_round()
	return _fail("Finish the current wave first.")

func next_round(options: Dictionary = {}) -> Dictionary:
	if phase != "loot": return _fail("Clear the wave before starting the next round.")
	if round_no >= max_rounds: return _fail("This run is complete.")
	var next_puzzle: String = _difficulty(str(options.get("puzzle_difficulty", options.get("sudokuDifficulty", puzzle_difficulty))))
	var next_combat: String = _difficulty(str(options.get("combat_difficulty", options.get("combatDifficulty", combat_difficulty))))
	if mode == "locked" and (next_puzzle != _locked_puzzle or next_combat != _locked_combat):
		return _fail("Locked in keeps your starting difficulties for all 50 rounds.")
	for tower: Dictionary in towers.values():
		for item: Dictionary in tower.attachments: items.append(item)
	puzzle_difficulty = next_puzzle
	combat_difficulty = next_combat
	round_no += 1
	_new_board()
	return _ok("Round %d. Equipped modules returned to your inventory." % round_no)

func buy_seed(number: int) -> Dictionary:
	if not ["solve","prep","battle","loot"].has(phase): return _fail("Start a new run to buy seeds.")
	if number < 1 or number > 9: return _fail("Choose a seed from 1 to 9.")
	if credits < 6: return _fail("A reserve seed costs 6 credits.")
	credits -= 6
	inventory[number] += 1
	return _ok("Seed %d reserve added. Plant it during battle." % number)

func tower_stats(cell: int, extra_levels: int = 0) -> Dictionary:
	if not towers.has(cell): return {}
	return _stats_for_tower(towers[cell],extra_levels)

func _stats_for_tower(tower: Dictionary, extra_levels: int = 0) -> Dictionary:
	var effects: Dictionary = {}
	for item: Dictionary in tower.attachments:
		var kind: String = str(item.kind)
		effects[kind] = float(effects.get(kind, 0.0)) + float(item.power)
	var level: int = int(tower.level) + family_levels[int(tower.number)] - 1 + extra_levels
	var damage: float = 9.0 * (1.0 + 0.32 * (level - 1)) * (1.0 + 0.25 * float(effects.get("power",0.0))) * (1.0 + 0.09 * int(passives.power))
	if bool(tower.illegal): damage *= 0.84
	if _has_effect("overcharge"): damage *= 1.6
	var interval: float = 0.72 / (1.0 + 0.20 * float(effects.get("rapid",0.0)))
	if _has_effect("overclock"): interval *= 0.5
	return {"level":level,"damage":damage,"interval":interval,"cooldown":interval,"range":minf(4.75,2.4 + 0.28 * float(effects.get("range",0.0))),"effects":effects,"slots_used":tower.attachments.size(),"attack_speed":1.0 / interval}

func upgrade_cost(cell: int) -> int:
	if not towers.has(cell): return 0
	return roundi(12.0 + 10.0 * pow(float(towers[cell].level), 1.25))

func set_target_priority(cell: int, priority: String) -> Dictionary:
	if not towers.has(cell): return _fail("Select a planted tower.",cell)
	if not ["solve","prep","battle","loot"].has(phase): return _fail("Change targeting during an active run.")
	if not TARGET_PRIORITIES.has(priority): return _fail("Choose First, Strongest, or Nearest.",cell)
	towers[cell].target_priority = priority
	return _ok("Target priority: %s." % priority.capitalize())

func family_upgrade_cost(number: int) -> int:
	if number < 1 or number > 9: return 0
	return roundi(24.0 + 20.0 * pow(float(family_levels[number]), 1.3))

func upgrade_tower(cell: int) -> Dictionary:
	if not towers.has(cell): return _fail("Select a planted tower.",cell)
	if not ["solve","prep","battle","loot"].has(phase): return _fail("Upgrade during an active run.")
	var cost: int = upgrade_cost(cell)
	if credits < cost: return _fail("Need %d credits to upgrade this tower." % cost,cell)
	credits -= cost
	towers[cell].level += 1
	AchievementFacts.count(achievement_stats,"tower_upgrades")
	AchievementFacts.maximum(achievement_stats,"tower_level",int(towers[cell].level))
	AchievementFacts.earn(achievement_stats,"SD_FIRST_UPGRADE")
	if int(towers[cell].level) >= 5: AchievementFacts.earn(achievement_stats,"SD_TOWER_FIVE")
	_emit("upgrade", {"cell":cell,"pos":cell_position(cell),"color":color_for(towers[cell].number),"text":"LEVEL %d" % int(tower_stats(cell).level)})
	return _ok("Tower upgraded. Damage increased by one level.",{"cost":cost})

func upgrade_family(number: int) -> Dictionary:
	if number < 1 or number > 9: return _fail("Choose a tower number.")
	if not ["solve","prep","battle","loot"].has(phase): return _fail("Upgrade during an active run.")
	var cost: int = family_upgrade_cost(number)
	if credits < cost: return _fail("Need %d credits to upgrade every %d." % [cost,number])
	credits -= cost
	family_levels[number] += 1
	AchievementFacts.count(achievement_stats,"family_upgrades")
	AchievementFacts.maximum(achievement_stats,"family_level",family_levels[number])
	AchievementFacts.earn(achievement_stats,"SD_FIRST_FAMILY")
	if family_levels[number] >= 5: AchievementFacts.earn(achievement_stats,"SD_FAMILY_FIVE")
	_emit("upgrade", {"number":number,"color":color_for(number),"text":"ALL %ds · LEVEL %d" % [number,family_levels[number]]})
	return _ok("Every current and future %d gains a level for this run." % number,{"cost":cost})

func _gear_phase() -> bool:
	return ["solve","prep","battle","loot","won"].has(phase)

func equip_item(cell: int, item_id: Variant) -> Dictionary:
	if not _gear_phase(): return _fail("Equip modules during an active run.")
	if not towers.has(cell): return _fail("Choose a planted tower.",cell)
	var index: int = _item_index(item_id)
	if index < 0 or str(items[index].type) != "attachment": return _fail("Choose a module from your inventory.")
	if towers[cell].attachments.size() >= 5: return _fail("All five slots are full. Remove a module first.",cell)
	var item: Dictionary = items[index]
	items.remove_at(index)
	towers[cell].attachments.append(item)
	AchievementFacts.count(achievement_stats,"module_equips")
	_achievement_modules(cell)
	_emit("equip", {"cell":cell,"pos":cell_position(cell),"kind":item.kind,"color":Color(str(item.color)),"text":Loot.EFFECT_NAMES[item.kind]})
	return _ok("%s equipped." % Loot.EFFECT_NAMES[item.kind],{"item":item})

func equip_items(cell: int, item_ids: Array) -> Dictionary:
	# Validate the whole selection before transferring ownership. A stale card,
	# duplicate press, or full tower must never consume only part of the batch.
	if not _gear_phase(): return _fail("Equip modules during an active run.")
	if not towers.has(cell): return _fail("Choose a planted tower.",cell)
	if item_ids.is_empty(): return _fail("Select at least one module.",cell)
	var free_slots: int = 5 - towers[cell].attachments.size()
	if item_ids.size() > free_slots:
		return _fail("This tower has %d empty slot%s. Select fewer modules." % [free_slots,"s" if free_slots != 1 else ""],cell)
	var selected: Array[Dictionary] = []
	var seen: Dictionary = {}
	for item_id in item_ids:
		var index: int = _item_index(item_id)
		if index < 0 or str(items[index].type) != "attachment":
			return _fail("A selected module is no longer in your inventory. Choose your modules again.",cell)
		var id: int = int(items[index].id)
		if seen.has(id): return _fail("Select each module only once.",cell)
		seen[id] = true
		selected.append(items[index])
	for item in selected:
		items.remove_at(_item_index(item.id))
		towers[cell].attachments.append(item)
		AchievementFacts.count(achievement_stats,"module_equips")
		_emit("equip", {"cell":cell,"pos":cell_position(cell),"kind":item.kind,"color":Color(str(item.color)),"text":Loot.EFFECT_NAMES[item.kind]})
	_achievement_modules(cell)
	return _ok("%d module%s equipped to this tower." % [selected.size(),"s" if selected.size() != 1 else ""],{"items":selected,"cell":cell})

func unequip_item(cell: int, slot: int) -> Dictionary:
	if not _gear_phase(): return _fail("Move equipment during an active run.")
	if not towers.has(cell) or slot < 0 or slot >= towers[cell].attachments.size(): return _fail("Choose an occupied module slot.")
	var item: Dictionary = towers[cell].attachments[slot]
	towers[cell].attachments.remove_at(slot)
	items.append(item)
	_emit("equip", {"cell":cell,"pos":cell_position(cell),"text":"Module returned","color":Color(str(item.color))})
	return _ok("Module returned to your inventory.",{"item":item})

func move_attachment(source: int, slot: int, target: int) -> Dictionary:
	if not _gear_phase(): return _fail("Move equipment during an active run.")
	if source == target or not towers.has(source) or not towers.has(target): return _fail("Choose a different planted tower.")
	if slot < 0 or slot >= towers[source].attachments.size(): return _fail("That module is no longer in its slot.")
	if towers[target].attachments.size() >= 5: return _fail("The destination tower has five modules already.")
	var item: Dictionary = towers[source].attachments[slot]
	towers[source].attachments.remove_at(slot)
	towers[target].attachments.append(item)
	AchievementFacts.count(achievement_stats,"module_moves")
	_achievement_modules(target)
	_emit("equip", {"cell":target,"pos":cell_position(target),"kind":item.kind,"color":Color(str(item.color)),"text":"Module transferred"})
	return _ok("Module transferred.")

func swap_attachment(cell: int, slot: int, item_id: Variant) -> Dictionary:
	if not _gear_phase(): return _fail("Swap equipment during an active run.")
	if not towers.has(cell) or slot < 0 or slot >= towers[cell].attachments.size(): return _fail("Choose an occupied module slot.")
	var index: int = _item_index(item_id)
	if index < 0 or str(items[index].type) != "attachment": return _fail("Choose a module from your inventory.")
	var old: Dictionary = towers[cell].attachments[slot]
	var item: Dictionary = items[index]
	towers[cell].attachments[slot] = item
	items[index] = old
	AchievementFacts.count(achievement_stats,"module_swaps")
	_achievement_modules(cell)
	_emit("equip", {"cell":cell,"slot":slot,"pos":cell_position(cell),"kind":item.kind,"color":Color(str(item.color)),"text":"Module swapped"})
	return _ok("Module swapped. The previous module is back in your inventory.")

func _item_index(item_id: Variant) -> int:
	for i in range(items.size()):
		if int(items[i].id) == int(item_id): return i
	return -1

func _has_effect(kind: String) -> bool:
	for effect in active_effects:
		if str(effect.kind) == kind and float(effect.remaining) > 0.0: return true
	return false

func use_item(item_id: Variant) -> Dictionary:
	var index: int = _item_index(item_id)
	if index < 0 or str(items[index].type) != "consumable": return _fail("Choose a single-use boost from your inventory.")
	var item: Dictionary = items[index]
	var kind: String = str(item.kind)
	if kind == "repair":
		if not ["solve","prep","battle","loot"].has(phase): return _fail("Repair during an active run.")
		if health >= max_health: return _fail("The core is already at full health.")
		health = minf(max_health,health + 10.0)
	else:
		if phase != "battle": return _fail("Use this boost during a battle.")
		if not ["overclock","overcharge","freeze"].has(kind): return _fail("Unknown combat boost.")
		var duration: float = 12.0 if kind == "freeze" else 20.0
		var refreshed: bool = false
		for effect in active_effects:
			if str(effect.kind) == kind:
				effect.remaining = duration
				effect.duration = duration
				refreshed = true
		if not refreshed: active_effects.append({"id":_id(),"kind":kind,"name":Loot.EFFECT_NAMES[item.kind],"remaining":duration,"duration":duration})
	items.remove_at(index)
	_emit("item_used", {"kind":kind,"text":Loot.EFFECT_NAMES[item.kind],"color":Color(str(item.color))})
	AchievementFacts.count(achievement_stats,"consumables_used")
	AchievementFacts.see(achievement_stats,"consumable_kinds",kind)
	if phase == "battle" and kind in ["overclock","overcharge","freeze"]: AchievementFacts.earn(achievement_stats,"SD_FIRST_BOOST")
	return _ok("Core repaired." if kind == "repair" else "%s active." % Loot.EFFECT_NAMES[item.kind],{"item":item})

func _luck() -> float:
	return minf(0.65, 0.01 * int(passives.salvage) + (0.10 if puzzle_difficulty == "hard" else (0.03 if puzzle_difficulty == "medium" else 0.0)) + 0.003 * (round_no - 1))

func _add_chest(rarity: String, pos: Vector2 = Vector2(-99,-99)) -> Dictionary:
	var tier: int = Loot.rarity_index(rarity)
	var chest: Dictionary = {"id":_id(),"rarity":Loot.RARITIES[tier],"cost":Loot.FRAGMENT_COSTS[tier]}
	chests.append(chest)
	_emit("loot", {"pos":pos,"chest_id":chest.id,"rarity":chest.rarity,"color":Loot.rarity_color(rarity),"text":"%s chest collected" % str(chest.rarity).capitalize()})
	return chest

func open_chest(chest_id: Variant) -> Dictionary:
	if not ["solve","prep","loot","won"].has(phase): return _fail("Open chests before or after battle.")
	var index: int = -1
	for i in range(chests.size()):
		if int(chests[i].id) == int(chest_id): index = i
	if index < 0: return _fail("That chest has already been opened.")
	var chest: Dictionary = chests[index]
	if fragments < int(chest.cost): return _fail("Opening this chest costs %d fragments. Defeat enemies to collect more." % int(chest.cost))
	fragments -= int(chest.cost)
	chests.remove_at(index)
	var count: int = 3 if str(chest.rarity) == "legendary" else (2 if ["rare","epic"].has(str(chest.rarity)) else 1)
	var rewards: Array[Dictionary] = []
	for i in range(count):
		var item: Dictionary = Loot.make_item(rng,str(chest.rarity),round_no,_id())
		items.append(item)
		rewards.append(item)
	_emit("chest_open", {"rarity":chest.rarity,"color":Loot.rarity_color(chest.rarity),"text":Loot.EFFECT_NAMES[rewards[0].kind]})
	AchievementFacts.count(achievement_stats,"chests_opened")
	AchievementFacts.see(achievement_stats,"chest_rarities",str(chest.rarity))
	AchievementFacts.earn(achievement_stats,"SD_FIRST_CHEST")
	return _ok("%d item%s recovered." % [count,"s" if count > 1 else ""],{"rewards":rewards,"rarity":chest.rarity})

func chest_open_plan() -> Dictionary:
	# Match the collected order shown in the chest table. Skip unaffordable
	# chests so an expensive chest cannot block a cheaper one behind it.
	var plan: Dictionary = {"ids":[],"count":0,"cost":0,"remaining_count":chests.size()}
	if not ["solve","prep","loot","won"].has(phase): return plan
	var available: int = fragments
	for chest in chests:
		var cost: int = int(chest.cost)
		if cost > available: continue
		available -= cost
		plan.ids.append(chest.id)
		plan.count += 1
		plan.cost += cost
	plan.remaining_count = chests.size() - int(plan.count)
	return plan

func open_all_chests() -> Dictionary:
	if not ["solve","prep","loot","won"].has(phase): return _fail("Open chests before or after battle.")
	if chests.is_empty(): return _fail("No unopened chests.")
	var plan: Dictionary = chest_open_plan()
	if int(plan.count) == 0: return _fail("Collect more fragments to open your remaining chests.")
	return open_selected_chests(plan.ids)

func open_selected_chests(ids: Array) -> Dictionary:
	# Check every quoted ID and the total before the first spend or RNG draw.
	if phase not in ["solve","prep","loot","won"]: return _fail("Open chests before or after battle.")
	if ids.is_empty(): return _fail("Select a chest to open.")
	var requested := {}
	for raw in ids:
		if raw is String and raw.is_valid_int(): raw = int(raw)
		if not _whole_id(raw) or requested.has(int(raw)): return _fail("Choose each chest once.")
		requested[int(raw)] = true
	var selected: Array[int] = []
	var cost := 0
	for chest in chests:
		var id := int(chest.id)
		if not requested.erase(id): continue
		if not _whole_id(chest.cost): return _fail("Invalid chest cost.")
		selected.append(id)
		cost += int(chest.cost)
	if not requested.is_empty(): return _fail("A selected chest has already been opened.")
	if cost > fragments: return _fail("You need %d more fragments." % (cost - fragments))
	var rewards: Array[Dictionary] = []
	var rarity := "common"
	for id in selected:
		var result: Dictionary = open_chest(id)
		rewards.append_array(result.rewards)
		if Loot.rarity_index(str(result.rarity)) > Loot.rarity_index(rarity): rarity = str(result.rarity)
	var message := "%d chest%s opened · %d item%s added to your inventory." % [selected.size(),"s" if selected.size() != 1 else "",rewards.size(),"s" if rewards.size() != 1 else ""]
	if not chests.is_empty(): message += " %d saved for later." % chests.size()
	return _ok(message,{"rewards":rewards,"opened_ids":selected,"opened_count":selected.size(),"spent_fragments":cost,"remaining_count":chests.size(),"rarity":rarity})

# JSON IDs and prices may arrive as integral floats.
static func _whole_id(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value >= 1 and value <= 2147483647 and value == int(value)

func set_pinned_kind(kind: String) -> Dictionary:
	if not _gear_phase(): return _fail("Pin modules during an active run.")
	if kind.is_empty():
		pinned_kind = ""
		return _ok("Quick Tray pin removed.")
	var matches := func(item: Dictionary) -> bool: return item.kind == kind and item.type == "attachment"
	var owned := items.any(matches)
	if not owned:
		for tower: Dictionary in towers.values():
			if tower.attachments.any(matches):
				owned = true
				break
	if kind not in Loot.ATTACHMENTS or not owned: return _fail("Choose a module you own.")
	pinned_kind = kind
	return _ok("%s pinned to Quick Tray." % Loot.EFFECT_NAMES[kind])

func passive_cost(kind: String) -> int:
	var prices: Dictionary = {"power":60,"salvage":50,"vitality":55}
	if not prices.has(kind): return 0
	return roundi(float(prices[kind]) * pow(1.55,float(passives[kind])))

func buy_passive(kind: String) -> Dictionary:
	if phase != "loot": return _fail("Buy run upgrades between rounds.")
	var cost: int = passive_cost(kind)
	if cost <= 0: return _fail("Choose power, salvage, or vitality.")
	if credits < cost: return _fail("Need %d credits for this run upgrade." % cost)
	credits -= cost
	passives[kind] += 1
	AchievementFacts.count(achievement_stats,"passives_bought")
	AchievementFacts.maximum(achievement_stats,"passives_total",int(passives.power)+int(passives.salvage)+int(passives.vitality))
	if kind == "vitality":
		max_health += 4.0
		health = minf(max_health,health + 4.0)
	_emit("upgrade", {"text":"%s %d" % [kind.to_upper(),int(passives[kind])],"color":Color("ffe188")})
	return _ok("%s upgraded for this run." % kind.capitalize(),{"cost":cost})

func spin_slots() -> Dictionary:
	if phase != "loot": return _fail("Spin after clearing a wave.")
	if slot_history.size() >= Loot.SLOT_LIMIT: return _fail("All spins used. Clear another wave for more.")
	if credits < Loot.SLOT_COST: return _fail("A spin costs %d credits." % Loot.SLOT_COST)
	# The victory chest ID distinguishes same-board rematches. Drawing from a
	# separate stream keeps the next spin independent of chest and combat RNG.
	var roller := RandomNumberGenerator.new()
	roller.seed = hash("slots/%d/%d/%d/%d" % [seed_value,round_no,_slot_wave_id,slot_history.size()])
	var receipt := Loot.roll_slots(roller,round_no,_next_id)
	if receipt.is_empty(): return _fail("Unable to spin.")
	receipt.before = credits
	credits += int(receipt.credits) - Loot.SLOT_COST
	receipt.after = credits
	fragments += int(receipt.fragments)
	if not receipt.item.is_empty():
		_next_id += 1
		items.append(receipt.item.duplicate())
	# Settle and save immediately. Only the cabinet cues the reveal, so an
	# interrupted animation never loses (or duplicates) an earned prize.
	slot_history.append(receipt)
	return _ok("Spin complete.",receipt.duplicate(true))

static func _valid_slot_history(state: Dictionary) -> bool:
	if not state.has("slot_history"): return true
	var history: Variant = state.slot_history
	if state.phase != "loot" or not history is Array or history.size() > Loot.SLOT_LIMIT: return false
	var last_id := 0
	for receipt: Variant in history:
		if not receipt is Dictionary or not receipt.get("id") is String: return false
		for key in ["cost","credits","fragments","after"]:
			if typeof(receipt.get(key)) not in [TYPE_INT,TYPE_FLOAT]: return false
		var rule := {}
		for row in Loot.SLOT_TABLE:
			if row.id == receipt.id: rule = row
		if rule.is_empty() or receipt.get("cost") != Loot.SLOT_COST: return false
		if receipt.get("credits") != rule.credits or receipt.get("fragments") != rule.fragments: return false
		if not _whole_id(receipt.get("before")) or receipt.before < receipt.cost: return false
		if receipt.get("after") != receipt.before - receipt.cost + receipt.credits: return false
		if not receipt.get("reels") is Array or receipt.reels.size() != 3: return false
		var symbols := {}
		for symbol: Variant in receipt.reels:
			if not symbol is String or symbol not in Loot.SLOT_SYMBOLS: return false
			symbols[symbol] = true
		if rule.id == "mixed":
			if symbols.size() != 3: return false
		elif rule.id == "pair":
			if symbols.size() != 2: return false
		elif symbols.size() != 1 or not symbols.has(rule.symbol): return false
		# Store a snapshot, not an ownership reference. A repair boost may
		# already have been consumed, or a module fitted, before saving.
		var item: Variant = receipt.get("item")
		if not item is Dictionary: return false
		if rule.id in ["mixed","coins"]:
			if not item.is_empty(): return false
			continue
		if not _whole_id(item.get("id")) or item.id <= last_id or item.id >= state.next_id: return false
		last_id = int(item.id)
		for key in ["type","kind","rarity","name","description","color"]:
			if not item.get(key) is String or item[key].is_empty(): return false
		if not Color.html_is_valid(item.color): return false
		if typeof(item.get("power")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(item.power) or item.power <= 0: return false
		if rule.id == "pair":
			if item.kind not in Loot.BOOSTS or item.get("rarity") != "common" or item.get("power") != 1.0: return false
		else:
			if item.kind not in Loot.ATTACHMENTS or item.get("rarity") != ("rare" if rule.id == "bloom" else "legendary"): return false
		if item.type != ("consumable" if rule.id == "pair" else "attachment"): return false
	return true

func _build_route() -> void:
	route = route_for_moves(recent_moves)
	_cache_route()

# Preview and simulation share the route rules without changing the live board.
func route_for_moves(moves: Array[int]) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var entry: float = 0.5
	if not moves.is_empty(): entry = clampf(float(moves.back() % 9) - 0.5,0.5,7.5)
	points.append(Vector2(entry,-0.5))
	var x: float = entry
	for band in range(3):
		var move: int = -1
		for i in range(moves.size()-1,-1,-1):
			if moves[i] / 27 == band:
				move = moves[i]
				break
		var y: float = float(band * 3) + 1.5 if move < 0 else float(move / 9) + 0.5
		var base: int = (7 if band % 2 == 0 else 1) if move < 0 else move % 9
		var next_x: float = float(base) + 0.5
		if absf(next_x-x) < 2.0: next_x = 7.5 if x < 4.0 else 0.5
		for point: Vector2 in [Vector2(x,y),Vector2(next_x,y)]:
			if points.back() != point: points.append(point)
		x = next_x
	for point: Vector2 in [Vector2(x,8.5),Vector2(8.5,8.5)]:
		if points.back() != point: points.append(point)
	return points

func _add_route_point(point: Vector2) -> void:
	if route.is_empty() or route.back() != point: route.append(point)

func _cache_route() -> void:
	_route_distances = [0.0]
	for i in range(1,route.size()): _route_distances.append(_route_distances.back() + route[i-1].distance_to(route[i]))
	route_length = maxf(1.0,_route_distances.back())

func position_on_route(progress: float) -> Vector2:
	var distance: float = clampf(progress,0.0,route_length)
	var index: int = 1
	while index < _route_distances.size()-1 and _route_distances[index] < distance: index += 1
	var span: float = _route_distances[index] - _route_distances[index-1]
	return route[index-1].lerp(route[index],(distance-_route_distances[index-1]) / span if span > 0.0 else 0.0)

func display_position(enemy: Dictionary) -> Vector2:
	var pos: Vector2 = enemy.pos
	if not overgrowth or enemy.kind == "boss" or not enemy.has("file"): return pos
	var progress := float(enemy.progress)
	var facing := position_on_route(progress + .22) - position_on_route(progress - .22)
	return pos + facing.normalized().orthogonal() * (0.28 * clampf(float(enemy.file),-1.0,1.0))

func bloom_label() -> String:
	return ["Box","Row","Column"][bloom_shape]

func bloom_half_size() -> Vector2:
	return BLOOM_EXTENTS[bloom_shape]

func bloom_duration() -> float:
	return BLOOM_DURATION[bloom_shape]

func bloom_center(box_index: int) -> Vector2:
	if bloom_shape == BloomShape.ROW: return Vector2(4,box_index)
	if bloom_shape == BloomShape.COLUMN: return Vector2(box_index,4)
	return Vector2(box_index % 3 * 3 + 1, box_index / 3 * 3 + 1)

func bloom_covers(box_index: int, pos: Vector2) -> bool:
	if box_index < 0 or box_index > 8: return false
	var delta := (bloom_center(box_index) - pos).abs()
	var half := bloom_half_size()
	return delta.x <= half.x + 0.01 and delta.y <= half.y + 0.01

func _box_of(cell: int) -> int:
	return (cell / 27) * 3 + (cell % 9) / 3

func _bloom_region(cell: int) -> int:
	if bloom_shape == BloomShape.ROW: return cell / 9
	if bloom_shape == BloomShape.COLUMN: return cell % 9
	return _box_of(cell)

# The path follows tile edges, so adjacent formations can share a lane.
# Clip the exact same segments for both eligibility and the green preview.
func bloom_segments(box_index: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var center := bloom_center(box_index)
	var low := center - bloom_half_size()
	var high := center + bloom_half_size()
	for i in range(1,route.size()):
		var a := route[i-1]
		var b := route[i]
		if a.max(b).x < low.x or a.min(b).x > high.x or a.max(b).y < low.y or a.min(b).y > high.y: continue
		a = a.clamp(low,high)
		b = b.clamp(low,high)
		if a == b: continue
		result.append(a)
		result.append(b)
	return result

func _bloom_path_length(box_index: int) -> float:
	var points := bloom_segments(box_index)
	var total := 0.0
	for i in range(0,points.size(),2):
		total += points[i].distance_to(points[i+1])
	return total

func bloom_boxes() -> Array[int]:
	var boxes: Array[int] = []
	if not modern: return boxes
	# A legal seed anchors its entire formation, independent of gear.
	for cell: int in towers:
		if towers[cell].illegal: continue
		var index := _bloom_region(cell)
		if not boxes.has(index): boxes.append(index)
	for index in boxes.duplicate():
		if _bloom_path_length(index) < 0.25: boxes.erase(index)
	boxes.sort()
	return boxes

func prep_blink_landing() -> Vector2:
	var stats := wave_stats()
	var version := _battle_plan_version if phase == "battle" else _upcoming_plan_version(int(stats.count))
	var encounter := _encounter_for(version,int(stats.count))
	if not encounter.get("slots",[]).has("blink_runner"): return Vector2(-99,-99)
	return position_on_route(_blink_landing_for(encounter,route_length))

func _recommend_bloom() -> void:
	bloom_shape = BloomShape.BOX
	bloom_box = -1
	var best := -1.0
	var landing := prep_blink_landing()
	for index in bloom_boxes():
		# Prefer the entry or a jump landing. Never read enemy HP, the
		# solution, future RNG, the player's budget or their solve speed.
		var weight := _bloom_path_length(index)
		if bloom_covers(index,route[0]): weight += 6.0
		if bloom_covers(index,landing): weight += 5.5
		if weight > best:
			best = weight
			bloom_box = index

func cycle_bloom_shape(cell: int = -1) -> Dictionary:
	if not modern or phase not in ["prep","battle"]: return _fail("Choose a formation in Prepare or during the wave.")
	if bloom_used: return _fail("Bloom already fired this wave.")
	var origin := bloom_center(bloom_box) if bloom_box >= 0 else Vector2(4,4)
	if cell >= 0 and cell < 81: origin = cell_position(cell)
	var previous := bloom_shape
	for step in [1,2]:
		bloom_shape = (previous + step) % 3
		var nearest := -1
		var best := INF
		for index in bloom_boxes():
			var distance := origin.distance_squared_to(bloom_center(index))
			if distance < best:
				nearest = index
				best = distance
		if nearest >= 0: return set_bloom(nearest)
	bloom_shape = previous
	return _fail("Plant a tower along the route to unlock another formation.")

func set_bloom(box_index: int) -> Dictionary:
	if not modern or phase not in ["prep","battle"]: return _fail("Set Bloom in Prepare or during the wave.")
	if bloom_used: return _fail("Bloom already fired this wave.")
	if not bloom_boxes().has(box_index): return _fail("Choose a planted %s on the gold route." % bloom_label().to_lower())
	bloom_box = box_index
	return _ok("Bloom set in %s %d." % [bloom_label().to_lower(),bloom_box+1],{"box":bloom_box,"shape":bloom_shape})

func bloom_trigger_label() -> String:
	return "Runner, tank or boss"

func _bloom_tick(dt: float) -> void:
	bloom_remaining = maxf(0.0,bloom_remaining-dt)
	if bloom_box < 0 or (bloom_used and bloom_remaining <= 0.0): return
	var just_fired := false
	if not bloom_used:
		for enemy in enemies:
			if float(enemy.hp) <= 0.0 or enemy.get("underground",false) or enemy.kind not in ["tank","runner","boss"]: continue
			if not bloom_covers(bloom_box,enemy.pos): continue
			bloom_used = true
			bloom_remaining = bloom_duration()
			just_fired = true
			break
	if not bloom_used: return
	# Each enemy can take one hit on entering the roots. A bodyguard at
	# the front of a pack can't consume the effect before the pack arrives.
	var burst := float(wave_stats().health)*float(BLOOM_DAMAGE[bloom_shape])
	for enemy in enemies:
		if float(enemy.hp) <= 0.0 or enemy.get("underground",false) or enemy.get("rooted",false) or not bloom_covers(bloom_box,enemy.pos): continue
		enemy.rooted = true
		enemy.slow_time = maxf(float(enemy.slow_time),bloom_duration())
		enemy.slow = minf(float(enemy.slow),float(BLOOM_SPEED[bloom_shape]))
		bloom_hits += 1
		_damage(enemy,burst,BLOOM_COLOR)
	if just_fired:
		_emit("bloom",{"box":bloom_box,"shape":bloom_shape,"pos":bloom_center(bloom_box),"text":bloom_label()+" Bloom!","color":BLOOM_COLOR,"hits":bloom_hits})

func boss_info() -> Dictionary:
	if not modern or (phase == "battle" and not _wild_boss): return {}
	return WildBoss.info(round_no)

func wave_stats() -> Dictionary:
	var stage: int = round_no - 1
	var difficulty: Dictionary = DIFFICULTIES[combat_difficulty]
	var count := roundi((12.0 + floorf(round_no * 0.58)) * float(difficulty.count))
	var packs := 3 if count >= 21 else 2
	var cadence := maxf(0.35,0.94 - stage*0.0105)
	if modern:
		cadence = minf(0.65, (8.8 if round_no % 5 == 0 else 7.7) / float(count))
	return {"health":28.0 * (1.0 + 0.12 * stage) * pow(1.025,stage) * float(difficulty.hp),"speed":(1.0 + minf(0.55,stage*0.011)) * float(difficulty.speed),"count":count,"spawn_interval":cadence,"pack_count":packs if modern else 0,"boss":round_no%5 == 0}

func _upcoming_plan_version(total: int) -> int:
	if combat_difficulty != "hard": return 0
	if round_no == 15 and not _encounter_for(ENCOUNTER_PLAN_V4,total).is_empty(): return ENCOUNTER_PLAN_V4
	if not _encounter_for(ENCOUNTER_PLAN_V5,total).is_empty(): return ENCOUNTER_PLAN_V5
	if not _encounter_for(ENCOUNTER_PLAN_V2,total).is_empty(): return ENCOUNTER_PLAN_V2
	return ENCOUNTER_PLAN_V6 if not _encounter_for(ENCOUNTER_PLAN_V6,total).is_empty() else 0

func _encounter_for(plan_version: int, total: int) -> Dictionary:
	var encounter := _encounter_for_state(plan_version,total,round_no,combat_difficulty)
	if modern and plan_version == ENCOUNTER_PLAN_V5 and round_no == 5 and not encounter.is_empty():
		# Preserve both shield relays while bringing the boss out with the
		# second group. Copy before altering the historic encounter.
		encounter = encounter.duplicate(true)
		encounter.slots[16] = encounter.slots[9]
		encounter.slots[9] = "boss"
	return encounter

func _encounter_for_state(plan_version: int, total: int, round_number: int, difficulty: String) -> Dictionary:
	if difficulty != "hard": return {}
	if plan_version == ENCOUNTER_PLAN_V6: return _hard_campaign_plan(round_number,total)
	var plans: Dictionary = {}
	match plan_version:
		ENCOUNTER_PLAN_V1: plans = HARD_ENCOUNTERS
		ENCOUNTER_PLAN_V2: plans = HARD_ENCOUNTERS_V2
		ENCOUNTER_PLAN_V3: plans = HARD_ENCOUNTERS_V3
		ENCOUNTER_PLAN_V4: plans = HARD_ENCOUNTERS_V4
		ENCOUNTER_PLAN_V5: plans = HARD_ENCOUNTERS_V5
	var encounter: Dictionary = plans.get(round_number,{})
	return encounter if not encounter.is_empty() and encounter.slots.size() == total else {}

# Cadences drive pressure, not a catch-up stat modifier. Build from the legacy
# wave's exact kind multiset; only timing, order and fast-unit behavior change.
# No part of this schedule looks at the player's board, wealth or gear.
func _hard_campaign_plan(round_number: int, total: int) -> Dictionary:
	if round_number < 1 or round_number > 50 or round_number in [5,10,15,20]: return {}
	if total != roundi((12.0 + floorf(round_number * 0.58)) * float(DIFFICULTIES.hard.count)): return {}
	var boss: bool = round_number % 5 == 0
	var pool: Array[String] = []
	var slots: Array[String] = []
	for index in range(total):
		pool.append(_legacy_enemy_kind(index,total,boss))
		slots.append("")
	var later := float(maxi(0,round_number-20)) / 30.0
	var phase_offset := round_number % 3
	var starts: Array[int] = [3 + phase_offset]
	if round_number >= 6: starts.append(floori(total * 0.51))
	if round_number >= 29: starts.append(floori(total * 0.78))
	var delays: Dictionary = {}
	if boss:
		var boss_slot := floori(total * 0.47)
		slots[boss_slot] = "boss"
		pool.erase("boss")
		delays[boss_slot] = 0.24
	for packet_index in range(starts.size()):
		var cursor: int = starts[packet_index]
		var escorted := round_number >= 6 and (packet_index == 0 or round_number >= 23)
		var blinking := round_number >= 11 and (packet_index == 0 or (round_number >= 31 and packet_index == 1))
		if escorted and pool.has("tank"):
			slots[cursor] = "shield_escort"
			pool.erase("tank")
			delays[cursor] = 0.22 - later * 0.06
			cursor += 1
		# Reserve the second runner only if the original wave supplies one.
		for packet_member in range(2):
			if not pool.has("runner") or cursor >= total or not slots[cursor].is_empty(): break
			slots[cursor] = "blink_runner" if blinking and packet_member == 0 else "runner"
			pool.erase("runner")
			delays[cursor] = (0.19 - later * 0.07) if packet_member == 0 else (1.00 - later * 0.15)
			cursor += 1
	for index in range(total):
		if slots[index].is_empty(): slots[index] = pool.pop_front()
	var advice := "Runners arrive together. Cover more than one stretch of the route."
	if round_number >= 6: advice = "Shield escorts intercept one direct hit. Splash hits the pack around them."
	if round_number >= 11: advice = "Frost can delay a blink; keep towers on First beyond the violet landing marker."
	if round_number >= 21:
		advice = "Watch the deeper blink marker and use downstream coverage. Repeated Gravity shoves weaken."
		if boss: advice = "Cover the deeper blink marker and leave some towers on First during the early boss. Repeated Gravity shoves weaken."
	return {"slots":slots,"delays":delays,"note":advice,"runner_factor":1.4+minf(0.57,(round_number-1)*0.012),
		"escort_factor":1.08+minf(0.42,round_number*0.009),
		"blink_fraction":0.40 + later * 0.21,"blink_max":6.5 + later * 19.0}

func _legacy_enemy_kind(index: int, total: int, boss: bool) -> String:
	if boss and index == total-1: return "boss"
	if index%7 == 5: return "tank"
	if index%4 == 2: return "runner"
	if index%5 == 3: return "swarm"
	return "grunt"

func _blink_landing_for(encounter: Dictionary, length: float) -> float:
	return minf(float(encounter.get("blink_max",6.5)),length*float(encounter.get("blink_fraction",0.40)))

func wave_forecast() -> Dictionary:
	var stats: Dictionary = wave_stats()
	var total: int = int(stats.count)
	var plan: int = _battle_plan_version if phase == "battle" else _upcoming_plan_version(total)
	var encounter: Dictionary = _encounter_for(plan,total)
	var grouped: Dictionary = {}
	var slots: Array[Dictionary] = []
	for index in range(total):
		var blueprint: Dictionary = _enemy_blueprint(index,total,stats,encounter)
		var group_kind: String = str(blueprint.get("role",blueprint.kind))
		if not grouped.has(group_kind):
			grouped[group_kind] = blueprint.duplicate()
			grouped[group_kind].kind = group_kind
			grouped[group_kind].count = 0
		grouped[group_kind].count += 1
		if not encounter.is_empty(): slots.append(blueprint)
	var groups: Array[Dictionary] = []
	for kind: String in ["grunt","runner","swarm","tank","shield_escort","blink_runner","boss"]:
		if grouped.has(kind): groups.append(grouped[kind])
	return {"count":total,"boss":bool(stats.boss),"corruption_multiplier":1.0+corruption*0.075,"groups":groups,"spawn_interval":float(stats.spawn_interval),
		"pack_count":1 if overgrowth else stats.pack_count,"encounter_note":"" if overgrowth else str(encounter.get("note","")),"boss_early":bool(stats.boss) and (modern or (not encounter.is_empty() and encounter.slots.find("boss") < total-1)),"slots":slots}

# One deterministic description feeds both the preview and live spawning.
func _enemy_blueprint(index: int, total: int, stats: Dictionary, encounter: Dictionary = {}) -> Dictionary:
	var kind: String = "grunt"
	var role: String = ""
	if not encounter.is_empty():
		kind = str(encounter.slots[index])
		if kind == "shield_escort":
			role = kind
			kind = "tank"
		elif kind == "blink_runner":
			role = kind
			kind = "runner"
	else:
		var source_index := index
		if modern and stats.boss:
			var earlier := total/2
			if index == earlier: source_index = total-1
			elif index == total-1: source_index = earlier
		kind = _legacy_enemy_kind(source_index,total,bool(stats.boss))
	var hp_factors: Dictionary = {"boss":5.0,"tank":2.3,"runner":0.72,"swarm":0.58,"grunt":1.0}
	var speed_factors: Dictionary = {"boss":0.47,"tank":0.57,"runner":1.4,"swarm":0.95,"grunt":0.82}
	var hp: float = float(stats.health) * float(hp_factors[kind]) * (1.0 + corruption*0.075)
	var factor: float = float(speed_factors[kind])
	if kind == "runner": factor = float(encounter.get("runner_factor",factor))
	if role == "shield_escort": factor = float(encounter.get("escort_factor",0.95))
	if modern:
		# Shorter lane traversal keeps a surviving tank from spending half a
		# minute alone. Pace is a function of the roster, never board power.
		factor *= 1.7 if kind == "runner" else 2.20
		if kind == "boss": factor = 1.40
		elif kind == "tank" and role.is_empty(): factor = 1.52
	if overgrowth and kind != "boss": factor *= 1.20
	var blueprint := {"kind":kind,"health":hp,"speed":float(stats.speed)*factor,"core_damage":_core_damage(kind)}
	if not encounter.is_empty():
		blueprint.delay_after = float(encounter.delays.get(index,stats.spawn_interval))
		if not role.is_empty(): blueprint.role = role
	if modern:
		# Preserve authored relay gaps. Give the other enemies a short
		# regrouping beat between packs, skipped when the route is clear.
		var authored: Dictionary = encounter.get("delays",{})
		blueprint.delay_after = minf(float(authored.get(index,stats.spawn_interval)),float(stats.spawn_interval))
		for group in range(1,int(stats.pack_count)):
			var boundary := ceili(float(group * total)/float(stats.pack_count))-1
			while boundary > 0 and float(authored.get(boundary,1.0)) < 0.31:
				boundary -= 1
			if index == boundary: blueprint.delay_after = 1.0
	return blueprint

func _core_damage(kind: String) -> int:
	var damage := 6 if kind == "boss" else (2 if kind == "tank" else 1)
	return damage + int(overgrowth)

# The whole roster enters as one three-wide formation. Start the front
# inside the first stretch of the path, never past the first blink marker.
# The lane offset is cosmetic and never moves a unit out of tower range.
func _rush() -> void:
	var depth := minf(minf(5.6,route_length*0.23),0.22*float(spawn_total-1))
	while spawned < spawn_total:
		var slot := spawned
		_spawn()
		var unit: Dictionary = enemies.back()
		if unit.kind == "boss": continue
		unit.progress = depth * (1.0 - float(slot)/maxi(1,spawn_total-1))
		unit.pos = position_on_route(unit.progress)
		unit.file = (slot % 3) - 1

func _spawn() -> float:
	var stats: Dictionary = wave_stats()
	var encounter := _encounter_for(_battle_plan_version,spawn_total)
	var blueprint: Dictionary = _enemy_blueprint(spawned,spawn_total,stats,encounter)
	spawned += 1
	var kind: String = blueprint.kind
	var hp: float = float(blueprint.health)
	var enemy: Dictionary = {"id":_id(),"pos":route[0],"hp":hp,"max_hp":hp,"progress":0.0,"speed":blueprint.speed,"kind":kind,"slow":1.0,"slow_time":0.0,"poison_time":0.0,"poison_dps":0.0}
	if blueprint.get("role","") == "shield_escort":
		enemy.shield_ready = true
	elif blueprint.get("role","") == "blink_runner":
		enemy.blink_landing = _blink_landing_for(encounter,route_length)
		enemy.blink_ready = true
	if _wild_boss and kind == "boss": WildBoss.start(enemy,round_no)
	enemies.append(enemy)
	_emit("spawn", {"pos":enemy.pos,"kind":kind,"color":Color("ff547d") if kind == "boss" else Color("f2a273")})
	return float(blueprint.get("delay_after",stats.spawn_interval))

# Intercept one ally's direct hit only while both are locally in range.
# This does not change priority, splash position or the intended target's statuses.
func _intercept_direct(target: Dictionary, origin: Vector2, reach: float) -> Dictionary:
	if _battle_plan_version == 0: return target
	var escort: Dictionary = {}
	var closest: float = INF
	for enemy: Dictionary in enemies:
		if not bool(enemy.get("shield_ready",false)) or float(enemy.hp) <= 0.0 or int(enemy.id) == int(target.id): continue
		if (enemy.pos as Vector2).distance_to(origin) > reach: continue
		var distance: float = absf(float(enemy.progress) - float(target.progress))
		if distance > SHIELD_ESCORT_RADIUS: continue
		if distance < closest or (distance == closest and not escort.is_empty() and int(enemy.id) < int(escort.id)):
			closest = distance
			escort = enemy
	if escort.is_empty(): return target
	escort.shield_ready = false
	_emit("shield_break", {"pos":escort.pos,"color":Color("94f6ff")})
	return escort

# Marked from spawn. Frost pauses the jump; a unit that walks past the
# marker while slowed forfeits its jump. Never blink backwards or into the core.
func _try_blink(enemy: Dictionary, slow: float) -> void:
	if not bool(enemy.get("blink_ready",false)): return
	var progress: float = float(enemy.progress)
	var landing: float = float(enemy.blink_landing)
	if progress >= landing or landing > route_length-BLINK_MIN_CLEARANCE:
		enemy.blink_ready = false
		return
	var charge_distance := BLINK_CHARGE_DISTANCE
	if _battle_plan_version == ENCOUNTER_PLAN_V6 and round_no >= 21:
		# Show the destination long enough to read the marker on a deeper jump.
		charge_distance = clampf(landing*0.46,BLINK_CHARGE_DISTANCE,2.35)
	if slow < 0.999 or progress < charge_distance: return
	enemy.blink_ready = false
	var origin: Vector2 = position_on_route(progress)
	enemy.progress = landing
	enemy.pos = position_on_route(landing)
	_emit("blink", {"pos":enemy.pos,"origin":origin,"color":BLINK_COLOR})

# A box with several attackers divides its fire first. Only duplicate
# direct shots within one volley are reduced. A lone tower retains its
# full Rapid effect, and upgrading the strongest tower always pays off.
func _in_volley(enemy: Dictionary, box_key: String, cell: int) -> bool:
	if not modern or not enemy.has("volleys"): return false
	var burst: Array = enemy.volleys.get(box_key,[])
	return not burst.is_empty() and int(burst[1]) != cell and battle_time - float(burst[0]) < VOLLEY_WINDOW

func _volley_damage(enemy: Dictionary, cell: int, amount: float) -> float:
	if not modern: return amount
	var key := str(_box_of(cell))
	if not enemy.has("volleys"): enemy.volleys = {}
	if not _in_volley(enemy,key,cell):
		enemy.volleys[key] = [battle_time,cell,amount]
		return amount
	var volley: Array = enemy.volleys[key]
	var previous := float(volley[2])
	volley[2] = maxf(previous,amount)
	# Max hit plus a fraction of the rest, independent of tower iteration order.
	return amount - minf(previous,amount)*(1.0-SHARED_HIT_FACTOR)

func _select_target(tower: Dictionary, stats: Dictionary) -> Dictionary:
	var origin: Vector2 = cell_position(int(tower.cell))
	var priority: String = str(tower.get("target_priority","first"))
	var target: Dictionary = {}
	var best_metric: float = -INF
	var cell := int(tower.cell)
	var box_key := str(_box_of(cell))
	for enemy in enemies:
		if float(enemy.hp) <= 0.0 or enemy.get("underground",false): continue
		var distance: float = (enemy.pos as Vector2).distance_to(origin)
		if distance > float(stats.range): continue
		var metric: float = float(enemy.progress)
		if priority == "first" and _in_volley(enemy,box_key,cell) and metric < route_length * 0.86:
			metric -= 3.0
		if priority == "strongest": metric = float(enemy.hp)
		elif priority == "nearest": metric = -distance
		var tied: bool = not target.is_empty() and metric == best_metric
		var leads: bool = tied and ["strongest","nearest"].has(priority) and (float(enemy.progress) > float(target.progress) or (float(enemy.progress) == float(target.progress) and int(enemy.id) < int(target.id)))
		if target.is_empty() or metric > best_metric or leads:
			target = enemy
			best_metric = metric
	return target

func _damage(enemy: Dictionary, amount: float, color: Color, quiet: bool = false, source_cell: int = -1) -> void:
	if float(enemy.hp) <= 0.0 or amount <= 0.0 or not is_finite(amount): return
	var effective_damage: float = minf(float(enemy.hp),amount)
	combat_report.damage += effective_damage
	if towers.has(source_cell):
		var key: String = "%d:%d" % [round_no,source_cell]
		if not combat_report.towers.has(key):
			combat_report.towers[key] = {"round":round_no,"cell":source_cell,"number":int(towers[source_cell].number),"damage":0.0,"kills":0}
		combat_report.towers[key].damage += effective_damage
		if amount >= float(enemy.hp): combat_report.towers[key].kills += 1
	enemy.hp = float(enemy.hp) - amount
	if not quiet: _emit("hit", {"pos":enemy.pos,"color":color,"amount":amount,"source_cell":source_cell,"max_hp":enemy.max_hp})
	if float(enemy.hp) > 0.0: return
	kills += 1
	AchievementFacts.count(achievement_stats,"kills")
	if str(enemy.kind) == "boss":
		AchievementFacts.count(achievement_stats,"boss_kills")
		AchievementFacts.earn(achievement_stats,"SD_FIRST_BOSS")
	if enemy.get("spore",false):
		_emit("kill", {"pos":enemy.pos,"kind":enemy.kind,"text":"","color":color})
		return
	score += roundi(float(enemy.max_hp)*2.0)
	var earned: int = 12 if str(enemy.kind) == "boss" else (2 if str(enemy.kind) == "tank" else 1)
	credits += earned
	var energy: int = 8 if str(enemy.kind) == "boss" else (2 if str(enemy.kind) == "tank" else 1)
	if rng.randf() < minf(0.75,0.05*int(passives.salvage)): energy += 1
	fragments += energy
	_emit("kill", {"pos":enemy.pos,"kind":enemy.kind,"text":"+%d" % earned,"color":color})
	_emit("fragment", {"pos":enemy.pos,"amount":energy,"text":"+%d fragments" % energy,"color":Color("75eab8")})
	var chance: float = 0.09 + (0.045 if puzzle_difficulty == "hard" else (0.015 if puzzle_difficulty == "medium" else 0.0))
	if str(enemy.kind) == "boss" or rng.randf() < chance:
		_add_chest(Loot.roll_rarity(rng,_luck()),enemy.pos)

func _fire(tower: Dictionary, target: Dictionary, stats: Dictionary) -> void:
	var cell: int = int(tower.cell)
	var origin: Vector2 = cell_position(cell)
	var effects: Dictionary = stats.effects
	var color: Color = color_for(int(tower.number))
	var kind: String = "basic"
	for candidate in ["nova","gravity","electric","blast","venom","frost","rapid","power","range"]:
		if float(effects.get(candidate,0.0)) > 0.0:
			kind = candidate
			break
	var impact: Vector2 = target.pos
	var direct_target: Dictionary = _intercept_direct(target,origin,float(stats.range))
	tower.aim = direct_target.pos
	_emit("shot", {"cell":cell,"pos":origin,"target":direct_target.pos,"number":tower.number,"kind":kind,"color":color,"height":0.5+tower.attachments.size()*0.18})
	var direct_damage := WildBoss.direct_hit(self,direct_target,origin,float(stats.damage))
	_damage(direct_target,_volley_damage(direct_target,cell,direct_damage),color,false,cell)
	var frost: float = float(effects.get("frost",0.0))
	if frost > 0.0 and float(target.hp)>0.0:
		target.slow_time = 2.0
		target.slow = minf(float(target.slow),1.0-minf(0.70,0.18*frost))
	var venom: float = float(effects.get("venom",0.0))
	if venom > 0.0 and float(target.hp)>0.0:
		target.poison_time = 3.0
		var poison_damage: float = 0.30*venom*float(stats.damage)
		if poison_damage >= float(target.poison_dps):
			target.poison_dps = poison_damage
			target.poison_source = cell
	var electric: float = float(effects.get("electric",0.0))
	if electric > 0.0:
		var last: Dictionary = target
		var used: Array[int] = [int(target.id)]
		var reach: float = 1.5+0.06*electric
		var jump_damage: float = float(stats.damage)*minf(1.0,0.30+0.12*electric)
		for jump in range(mini(7,1+floori(electric))):
			var next: Dictionary = {}
			var nearest: float = reach
			for enemy in enemies:
				if float(enemy.hp)<=0.0 or enemy.get("underground",false) or used.has(int(enemy.id)): continue
				var distance: float = (enemy.pos as Vector2).distance_to(last.pos)
				if distance < nearest:
					nearest = distance
					next = enemy
			if next.is_empty(): break
			_emit("shot", {"pos":last.pos,"target":next.pos,"color":Color("c6a0ff"),"kind":"electric","height":0.25})
			_damage(next,jump_damage*pow(0.75,jump),Color("c6a0ff"),false,cell)
			used.append(int(next.id))
			last = next

	var blast: float = float(effects.get("blast",0.0))
	if blast > 0.0:
		var radius: float = minf(2.3,0.65+0.12*blast)
		for enemy in enemies:
			if int(enemy.id) != int(target.id) and float(enemy.hp)>0.0 and not enemy.get("underground",false) and (enemy.pos as Vector2).distance_to(impact)<radius:
				_damage(enemy,float(stats.damage)*minf(3.0,0.35*blast),Color("ffae68"),false,cell)
		_emit("explosion", {"pos":impact,"radius":radius,"color":Color("ffae68"),"kind":"blast"})
	var gravity: float = float(effects.get("gravity",0.0))
	if gravity > 0.0:
		for enemy in enemies:
			if float(enemy.hp)>0.0 and not enemy.get("underground",false) and (enemy.pos as Vector2).distance_to(impact)<1.25:
				var displacement := minf(0.8,0.14*gravity)*(0.3 if str(enemy.kind)=="boss" else 1.0)
				if _battle_plan_version == ENCOUNTER_PLAN_V6 and round_no >= 21:
					# A first shove still pays off. Repeated clumping cannot pin a
					# late wave for minutes, even under maximum Frost slowdown.
					var off_balance_until: float = float(enemy.get("gravity_off_balance_until",0.0))
					if battle_time < off_balance_until: continue
					if off_balance_until > 0.0 and battle_time < off_balance_until + 1.8:
						displacement = minf(displacement,float(enemy.speed)*0.30*LATE_GRAVITY_OFF_BALANCE_SECONDS*0.65)
					enemy.gravity_off_balance_until = battle_time + LATE_GRAVITY_OFF_BALANCE_SECONDS
				enemy.progress = maxf(0.0,float(enemy.progress)-displacement)
				enemy.pos = position_on_route(float(enemy.progress))
		_emit("explosion", {"pos":impact,"radius":1.25,"color":Color("bb9bff"),"kind":"gravity"})
	var nova: float = float(effects.get("nova",0.0))
	if nova > 0.0:
		for enemy in enemies:
			if float(enemy.hp)>0.0 and not enemy.get("underground",false) and (enemy.pos as Vector2).distance_to(origin)<=1.4:
				_damage(enemy,float(stats.damage)*minf(2.5,0.20*nova),Color("ff7289"),false,cell)
		_emit("explosion", {"pos":origin,"radius":1.4,"color":Color("ff7289"),"kind":"nova"})

func update(dt: float) -> void:
	if not is_finite(dt) or dt <= 0.0: return
	var remaining: float = minf(dt,10.0)
	while remaining > 0.000001:
		var step: float = minf(remaining,0.05)
		_step(step)
		remaining -= step

func _step(dt: float) -> void:
	for tower: Dictionary in towers.values(): tower.growth = minf(1.0,float(tower.growth)+dt/0.8)
	if phase == "solve":
		if solve_pace == "untimed": return
		timer = maxf(0.0,timer-dt)
		if timer <= 0.000001: advance_phase()
		return
	if phase != "battle": return
	battle_time += dt
	timer = battle_time
	for effect in active_effects: effect.remaining = maxf(0.0,float(effect.remaining)-dt)
	active_effects = active_effects.filter(func(effect: Dictionary) -> bool: return float(effect.remaining)>0.0)
	_spawn_clock -= dt
	if modern and spawned > 0 and enemies.is_empty():
		_spawn_clock = minf(_spawn_clock,0.06)
	if spawned < spawn_total and _spawn_clock <= 0.0:
		if overgrowth: _rush()
		else: _spawn_clock = _spawn()
	# Advance the boss before iterating units so summoned spores join the
	# normal movement, targeting, Bloom and cleanup pass exactly once.
	var bound: Array = []
	var was_digging := false
	if _wild_boss:
		var boss: Dictionary = {}
		for unit in enemies:
			if unit.has("wild") and float(unit.hp) > 0.0:
				boss = unit
				break
		if not boss.is_empty():
			was_digging = bool(boss.underground)
			bound = WildBoss.advance(self,boss,dt)
	var global_slow: float = 0.4 if _has_effect("freeze") else 1.0
	for enemy in enemies:
		if float(enemy.hp) <= 0.0: continue
		if float(enemy.poison_time)>0.0:
			enemy.poison_time = maxf(0.0,float(enemy.poison_time)-dt)
			_damage(enemy,float(enemy.poison_dps)*dt,Color("9be878"),true,int(enemy.get("poison_source",-1)))
		if float(enemy.hp)<=0.0: continue
		var slow: float = minf(global_slow,float(enemy.slow) if float(enemy.slow_time)>0.0 else 1.0)
		enemy.slow_time = maxf(0.0,float(enemy.slow_time)-dt)
		if float(enemy.slow_time)<=0.0: enemy.slow = 1.0
		# Sample Bloom at the exact amber exit before taking the next step.
		if not enemy.get("underground",false) and not (was_digging and enemy.has("wild")):
			enemy.progress = float(enemy.progress) + float(enemy.speed)*slow*dt
		_try_blink(enemy,slow)
		enemy.pos = position_on_route(float(enemy.progress))
		if float(enemy.progress) >= route_length:
			enemy.hp = 0.0
			var kind: String = str(enemy.kind)
			var core_damage: int = _core_damage(kind)
			wave_damage += core_damage
			wave_leaks[kind] = int(wave_leaks.get(kind,0)) + 1
			combat_report.core_damage += core_damage
			combat_report.leaks[kind] = int(combat_report.leaks.get(kind,0))+1
			AchievementFacts.count(achievement_stats,"leaks")
			AchievementFacts.count(achievement_stats,"core_damage",core_damage)
			if kind == "boss": AchievementFacts.count(achievement_stats,"boss_leaks")
			health -= core_damage
			_emit("leak", {"pos":enemy.pos,"kind":kind,"text":"%s: -%d CORE" % [kind.to_upper(),core_damage],"color":Color("ff7289")})
	if health <= 0.0:
		health = 0.0
		phase = "lost"
		_emit("phase", {"phase":phase,"text":"THE CORE FELL","color":Color("ff7289")})
		return
	if modern: _bloom_tick(dt)
	for tower: Dictionary in towers.values():
		if float(tower.growth)<1.0 or bound.has(int(tower.cell)): continue
		tower.cooldown = float(tower.cooldown)-dt
		if float(tower.cooldown)>0.0: continue
		var stats: Dictionary = tower_stats(int(tower.cell))
		var target: Dictionary = _select_target(tower,stats)
		if not target.is_empty():
			_fire(tower,target,stats)
			# Carry elapsed time past the shot boundary into the next interval,
			# so larger steps at 2x/4x do not reduce the tower's fire rate.
			tower.cooldown = float(tower.cooldown) + float(stats.interval)
		else: tower.cooldown = 0.0
	enemies = enemies.filter(func(enemy: Dictionary) -> bool: return float(enemy.hp)>0.0)
	if spawned >= spawn_total and enemies.is_empty(): _finish_wave()

func _finish_wave() -> void:
	if phase != "battle" or _settled or spawned < spawn_total or not enemies.is_empty(): return
	_settled = true
	var removed: Array[int] = []
	for cell: int in towers:
		var tower: Dictionary = towers[cell]
		if bool(tower.illegal):
			board[cell] = 0
			for item: Dictionary in tower.attachments: items.append(item)
			removed.append(cell)
	for cell in removed: towers.erase(cell)
	_achievement_wave()
	last_wave_bonus = roundi(((44.0 if modern else 22.0) + round_no*2.0)*float(DIFFICULTIES[combat_difficulty].reward))
	credits += last_wave_bonus
	score += roundi(500.0+health*10.0)
	health = minf(max_health,health+3.0)
	_slot_wave_id = int(_add_chest(Loot.roll_rarity(rng,_luck())).id)
	slot_history.clear()
	phase = "won" if round_no >= max_rounds else "loot"
	if overgrowth:
		wild_medals = mini(50,wild_medals+1)
		wild_best = maxi(wild_best,wild_tier())
	_emit("phase", {"phase":phase,"text":"GRID SECURED" if phase=="won" else "Round clear · +%d credits" % last_wave_bonus,"color":Color("ffe188")})

# JSON-safe saves keep the 64-bit RNG state as text, avoiding JSON precision loss.
func save_data() -> Dictionary:
	var state: Dictionary = {
		"phase":phase,"round_no":round_no,"max_rounds":max_rounds,"mode":mode,"solve_pace":solve_pace,
		"puzzle_difficulty":puzzle_difficulty,"combat_difficulty":combat_difficulty,"seed_value":str(seed_value),
		"board":board.duplicate(),"solution":solution.duplicate(),"givens":givens.duplicate(),
		"recent_moves":recent_moves.duplicate(),"credits":credits,"fragments":fragments,"health":health,
		"max_health":max_health,"score":score,"timer":timer,"kills":kills,"spawned":spawned,"spawn_total":spawn_total,
		"items":items.duplicate(true),"chests":chests.duplicate(true),"family_levels":family_levels.duplicate(),
		"inventory":inventory.duplicate(),"passives":passives.duplicate(),"active_effects":active_effects.duplicate(true),
		"corruption":corruption,"combo":combo,"round_solved":round_solved,"solve_duration":solve_duration,
		"last_wave_bonus":last_wave_bonus,"battle_time":battle_time,"next_id":_next_id,"spawn_clock":_spawn_clock,
		"settled":_settled,"rewarded_units":_rewarded_units.duplicate(),"locked_puzzle":_locked_puzzle,"locked_combat":_locked_combat,
		"towers":[],"enemies":[],"route":[],"combat_report":combat_report.duplicate(true),"achievement_stats":achievement_stats.duplicate(true)
	}
	state.gear_presets = gear_presets.duplicate(true)
	state.pinned_kind = pinned_kind
	if _slot_wave_id: state.slot_wave_id = _slot_wave_id
	if not slot_history.is_empty(): state.slot_history = slot_history.duplicate(true)
	if modern:
		state.wild = {"rush":overgrowth,"medals":wild_medals,"best":wild_best}
	state.wave_damage = wave_damage
	state.wave_leaks = wave_leaks.duplicate()
	if modern:
		state.bloom = {"box":bloom_box,"shape":bloom_shape,"used":bloom_used,"hits":bloom_hits,"remaining":bloom_remaining}
	# A missing field keeps already-launched saves on their original spawn schedule.
	if _battle_plan_version != 0: state.battle_plan_version = _battle_plan_version
	# Missing marker preserves any suspended pre-0.5 battle, even before its boss spawns.
	if _wild_boss: state.boss_adds = boss_adds
	for tower: Dictionary in towers.values():
		var saved: Dictionary = tower.duplicate(true)
		var aim: Vector2 = tower.aim
		saved.aim = [aim.x,aim.y]
		state.towers.append(saved)
	for enemy in enemies:
		var saved: Dictionary = enemy.duplicate(true)
		var pos: Vector2 = enemy.pos
		saved.pos = [pos.x,pos.y]
		state.enemies.append(saved)
	for point in route: state.route.append([point.x,point.y])
	return {"version":1,"rng_state":str(rng.state),"state":state}

func load_data(data: Dictionary) -> bool:
	if int(data.get("version",0)) != 1 or not data.get("state") is Dictionary: return false
	var state: Dictionary = data.state
	for key in ["board","solution","givens"]:
		if not state.get(key) is Array or state[key].size() != 81: return false
	for key in ["family_levels","inventory"]:
		if not state.get(key) is Array or state[key].size() != 10: return false
	for key in ["items","chests","active_effects","towers","enemies","route","recent_moves","rewarded_units"]:
		if not state.get(key) is Array: return false
	for key in ["credits","fragments","health","max_health","timer","kills","spawned","spawn_total","next_id","battle_time","solve_duration"]:
		if not state.has(key) or float(state[key]) < 0.0 or not is_finite(float(state[key])): return false
	if not ["solve","prep","battle","loot","won","lost"].has(str(state.get("phase",""))): return false
	if not ["campaign","freeplay","locked"].has(str(state.get("mode",""))): return false
	if state.get("solve_pace","timed") not in ["timed","untimed"]: return false
	if not DIFFICULTIES.has(str(state.get("puzzle_difficulty",""))) or not DIFFICULTIES.has(str(state.get("combat_difficulty",""))): return false
	if int(state.get("round_no",0)) < 1 or int(state.round_no) > 50: return false
	if not state.get("passives") is Dictionary or state.route.size()<2: return false
	# Validate the original puzzle separately from player moves: emergency
	# towers can deliberately violate Sudoku during battle and after a loss.
	var clue_board: Array[int] = []
	for i in range(81):
		var digit: Variant = state.board[i]
		if not (digit is int or digit is float) or not state.givens[i] is bool: return false
		var value: float = float(digit)
		if not is_finite(value) or value != floorf(value) or value < 0.0 or value > 9.0: return false
		clue_board.append(int(digit) if state.givens[i] else 0)
	if not Sudoku.valid_puzzle({"board":clue_board,"solution":state.solution,"givens":state.givens}): return false
	if not str(state.phase) in ["battle","lost"]:
		for i in range(81):
			if int(state.board[i]) != 0 and int(state.board[i]) != int(state.solution[i]): return false
	for point in state.route:
		if not point is Array or point.size()!=2: return false
	for tower in state.towers:
		if not tower is Dictionary or not tower.get("aim") is Array or tower.aim.size()!=2: return false
		if not tower.get("attachments") is Array or tower.attachments.size()>5: return false
		if int(tower.get("cell",-1))<0 or int(tower.cell)>=81 or int(tower.get("number",0))<1 or int(tower.number)>9: return false
	var saved_plan: Variant = state.get("battle_plan_version",0)
	if (not saved_plan is int and not saved_plan is float) or float(saved_plan) not in [0.0,1.0,2.0,3.0,4.0,5.0,6.0]: return false
	var saved_encounter := _encounter_for_state(int(saved_plan),int(state.spawn_total),int(state.round_no),str(state.combat_difficulty))
	if int(saved_plan) != 0 and (state.phase not in ["battle","loot","won","lost"] or saved_encounter.is_empty()): return false
	var saved_slots: Array = saved_encounter.get("slots",[])
	var wild_wave := state.has("boss_adds")
	var adds: Variant = state.get("boss_adds",0)
	if wild_wave:
		if not state.has("bloom") or int(state.round_no) % 5 != 0 or state.phase in ["solve","prep"]: return false
		if typeof(adds) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(adds)) or adds != floorf(adds) or adds < 0 or adds > WildBoss.spore_limit(int(state.round_no)): return false
	var saved_route_length: float = 0.0
	for i in range(1,state.route.size()):
		var previous: Array = state.route[i-1]
		var next: Array = state.route[i]
		saved_route_length += Vector2(float(previous[0]),float(previous[1])).distance_to(Vector2(float(next[0]),float(next[1])))
	for enemy in state.enemies:
		if not enemy is Dictionary or not enemy.get("pos") is Array or enemy.pos.size()!=2: return false
		if not WildBoss.valid(enemy,int(state.round_no),wild_wave,saved_route_length): return false
		if enemy.has("file") and (typeof(enemy.file) not in [TYPE_INT,TYPE_FLOAT] or float(enemy.file) not in [-1.0,0.0,1.0]): return false
		if enemy.has("shield_ready") and (not enemy.shield_ready is bool or not saved_slots.has("shield_escort") or enemy.get("kind","") != "tank"): return false
		if enemy.has("blink_ready") or enemy.has("blink_landing"):
			if not saved_slots.has("blink_runner") or enemy.get("kind","") != "runner" or not enemy.get("blink_ready") is bool or not (enemy.get("blink_landing") is int or enemy.get("blink_landing") is float): return false
			if not is_equal_approx(float(enemy.blink_landing),_blink_landing_for(saved_encounter,saved_route_length)): return false
		if enemy.has("rooted") and not enemy.rooted is bool: return false
		if enemy.has("volleys"):
			if not enemy.volleys is Dictionary or enemy.volleys.size() > 9: return false
			for key in enemy.volleys:
				var volley: Variant = enemy.volleys[key]
				if not volley is Array or volley.size() != 3: return false
				for field in volley:
					if typeof(field) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(field)): return false
				if volley[0] < 0 or volley[0] > state.battle_time or volley[1] < 0 or volley[1] > 80 or volley[2] < 0: return false
		if enemy.has("gravity_off_balance_until"):
			var until: Variant = enemy.gravity_off_balance_until
			if int(saved_plan) != ENCOUNTER_PLAN_V6 or int(state.round_no) < 21 or not (until is int or until is float): return false
			if not is_finite(float(until)) or float(until) < 0.0 or float(until) > float(state.battle_time) + LATE_GRAVITY_OFF_BALANCE_SECONDS + 0.00001: return false
	var bloom: Dictionary = {}
	if state.has("bloom"):
		if not state.bloom is Dictionary: return false
		bloom = state.bloom
		if not bloom.get("used") is bool: return false
		for key in ["box","hits","remaining"]:
			if typeof(bloom.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(bloom[key])): return false
		if float(bloom.box) != floorf(float(bloom.box)) or bloom.box < -1 or bloom.box > 8: return false
		if bloom.hits < 0 or bloom.hits > state.spawn_total + adds or float(bloom.hits) != floorf(float(bloom.hits)): return false
		var shape: Variant = bloom.get("shape",BloomShape.BOX)
		if typeof(shape) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(shape)): return false
		if shape < 0 or shape > 2 or shape != floorf(float(shape)): return false
		if bloom.remaining < 0.0 or bloom.remaining > BLOOM_DURATION[int(shape)]: return false
		if not bloom.used and (bloom.hits > 0 or bloom.remaining > 0.0): return false
		if bloom.used and (bloom.box == -1 or bloom.hits == 0): return false
	var wild: Variant = state.get("wild",{"rush":false,"medals":0,"best":0})
	if not wild is Dictionary or not wild.get("rush") is bool: return false
	if wild.rush and (not state.has("bloom") or state.phase == "solve"): return false
	for key in ["medals","best"]:
		if typeof(wild.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(wild[key])): return false
		if wild[key] < 0 or wild[key] > (3 if key == "best" else 50) or float(wild[key]) != floorf(wild[key]): return false
	var pin: Variant = state.get("pinned_kind","")
	if not pin is String or (not pin.is_empty() and pin not in Loot.ATTACHMENTS): return false
	if state.has("slot_wave_id") and not _whole_id(state.slot_wave_id): return false
	if not _valid_slot_history(state): return false
	# 0.5.2 trades were already settled. Accept their saves without applying
	# the trade again or treating the old purchase as a slot result.
	if state.has("swap_wave_id") and not _whole_id(state.swap_wave_id): return false
	if state.has("swap_receipt"):
		var spent: Variant = state.swap_receipt
		if not spent is Dictionary or state.phase != "loot": return false
		if not _whole_id(spent.get("source_id")) or not _whole_id(spent.get("received_id")): return false
		if spent.source_id == spent.received_id: return false
		for key in ["source","target"]:
			if not spent.get(key) is String or spent[key] not in Loot.ATTACHMENTS: return false
		if spent.source == spent.target or not spent.get("rarity") is String or spent.rarity not in Loot.RARITIES: return false
		if typeof(spent.get("power")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(spent.power) or spent.power <= 0: return false
	# Everything below is assignment from a validated own-format save.
	pinned_kind = pin
	_slot_wave_id = int(state.get("slot_wave_id",state.get("swap_wave_id",0)))
	slot_history.assign(state.get("slot_history",[]).duplicate(true))
	for receipt in slot_history:
		for key in ["cost","credits","fragments","before","after"]: receipt[key] = int(receipt[key])
		if not receipt.item.is_empty(): receipt.item.id = int(receipt.item.id)

	overgrowth = wild.rush
	wild_medals = int(wild.medals)
	wild_best = int(wild.best)
	modern = state.has("bloom")
	gear_presets = state.gear_presets.duplicate(true) if state.get("gear_presets") is Dictionary else {}
	bloom_box = int(bloom.get("box",-1))
	bloom_shape = int(bloom.get("shape",BloomShape.BOX))
	bloom_used = bool(bloom.get("used",false))
	bloom_hits = int(bloom.get("hits",0))
	bloom_remaining = float(bloom.get("remaining",0.0))
	wave_damage = 0
	wave_leaks = {}
	if state.get("wave_leaks") is Dictionary:
		for kind: String in ENEMY_KINDS:
			var leaks: Variant = state.wave_leaks.get(kind,0)
			if typeof(leaks) in [TYPE_INT,TYPE_FLOAT] and leaks > 0 and leaks <= 100:
				wave_leaks[kind] = int(leaks)
				wave_damage += int(leaks)*_core_damage(kind)
	phase = str(state.phase)
	round_no = int(state.round_no)
	max_rounds = int(state.max_rounds)
	mode = str(state.mode)
	solve_pace = state.get("solve_pace","timed")
	puzzle_difficulty = str(state.puzzle_difficulty)
	combat_difficulty = str(state.combat_difficulty)
	seed_value = int(state.seed_value)
	board.clear()
	solution.clear()
	givens.clear()
	for i in range(81):
		board.append(int(state.board[i]))
		solution.append(int(state.solution[i]))
		givens.append(bool(state.givens[i]))
	recent_moves.clear()
	for cell in state.recent_moves: recent_moves.append(int(cell))
	credits = int(state.credits)
	fragments = int(state.fragments)
	health = float(state.health)
	max_health = float(state.max_health)
	score = int(state.score)
	timer = float(state.timer)
	kills = int(state.kills)
	spawned = int(state.spawned)
	spawn_total = int(state.spawn_total)
	_battle_plan_version = int(saved_plan)
	_wild_boss = wild_wave
	boss_adds = int(adds)
	items.assign(state.items.duplicate(true))
	chests.assign(state.chests.duplicate(true))
	active_effects.assign(state.active_effects.duplicate(true))
	family_levels.clear()
	inventory.clear()
	for i in range(10):
		family_levels.append(int(state.family_levels[i]))
		inventory.append(int(state.inventory[i]))
	passives = state.passives.duplicate()
	corruption = int(state.corruption)
	combo = int(state.combo)
	round_solved = int(state.round_solved)
	solve_duration = float(state.solve_duration)
	last_wave_bonus = int(state.last_wave_bonus)
	battle_time = float(state.battle_time)
	_next_id = int(state.next_id)
	_spawn_clock = float(state.spawn_clock)
	_settled = bool(state.settled)
	_rewarded_units.assign(state.rewarded_units)
	_locked_puzzle = str(state.locked_puzzle)
	_locked_combat = str(state.locked_combat)
	combat_report = _read_combat_report(state.get("combat_report"))
	achievement_stats = AchievementFacts.read(state.get("achievement_stats"),round_no)
	towers.clear()
	for value in state.towers:
		var tower: Dictionary = value.duplicate(true)
		tower.cell = int(tower.cell)
		tower.number = int(tower.number)
		tower.level = int(tower.level)
		tower.aim = Vector2(float(tower.aim[0]),float(tower.aim[1]))
		var priority: String = str(tower.get("target_priority","first"))
		tower.target_priority = priority if TARGET_PRIORITIES.has(priority) else "first"
		towers[int(tower.cell)] = tower
	enemies.clear()
	for value in state.enemies:
		var enemy: Dictionary = value.duplicate(true)
		enemy.pos = Vector2(float(enemy.pos[0]),float(enemy.pos[1]))
		enemies.append(enemy)
	route.clear()
	for value in state.route: route.append(Vector2(float(value[0]),float(value[1])))
	_cache_route()
	rng.seed = seed_value
	rng.state = int(data.get("rng_state","0"))
	_events.clear()
	_hinting = false
	return true
