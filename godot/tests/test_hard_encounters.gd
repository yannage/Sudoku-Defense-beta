extends SceneTree

# Exact-snapshot, in-memory combat proof. Bots know answers instantly, and no
# test result should be read as a human win rate or a claim that tuning is final.
const Run = preload("res://scripts/run.gd")
const Seeds = [1023,2046,4092]
var checks: int = 0
var failures: Array[String] = []
var low_module_pressure_deltas: Array[float] = []
var low_module_clean_clears := 0

func _initialize() -> void:
	_verify_forecast(5,17,16)
	_verify_forecast(10,20,7)
	_verify_forecast(15,24,8)
	_verify_forecast(20,27,12)
	_verify_campaign_schedule()
	_verify_bloom_schedule()
	_verify_mid_campaign_resume()
	_verify_late_gravity_recovery()
	_verify_r15_resume()
	_verify_r15_budget()
	_verify_resume()
	_verify_shield()
	_verify_blink()
	if "--schedule-only" in OS.get_cmdline_user_args():
		_finish("HARD_SCHEDULE_PASS")
		return
	for round_no: int in [5,10,15,20]:
		for seed: int in Seeds:
			for placements: int in ([7,18,81] if round_no == 15 else [8,18,81]):
				for policy: String in ["starter","bare_stack","bare_spread","stack","spread","max_stack","max_spread"]:
					_observe(seed,round_no,placements,policy)
	low_module_pressure_deltas.sort()
	_check(low_module_clean_clears >= 16,"At least 16 of the 18 low-module partial boards still clear Round 5 without damage")
	_check(low_module_pressure_deltas.size() == 18 and low_module_pressure_deltas[9] >= 0.025,"Round 5 mid-route pressure improves across partial low-module setups")
	_finish("HARD_ENCOUNTERS_PASS")

func _finish(marker: String) -> void:
	if failures.is_empty():
		print("%s: %d checks" % [marker,checks])
	else:
		for failure: String in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _new(round_no: int, seed_value: int = 1023, combat: String = "hard") -> DefenseRun:
	var run: DefenseRun = Run.new()
	run.new_run(seed_value,{"mode":"locked","puzzle_difficulty":"hard","combat_difficulty":combat})
	# Preserve regression comparisons between legacy Hard Siege versions.
	# The modern encounter path is covered in _verify_bloom_schedule().
	run.modern = false
	run.round_no = round_no
	run._new_board()
	return run

func _verify_forecast(round_no: int, total: int, boss_slot: int) -> void:
	var run: DefenseRun = _new(round_no)
	_check(run.advance_phase().ok,"Prepare allowed on a partial board")
	var before: Dictionary = run.save_data()
	var forecast: Dictionary = run.wave_forecast()
	_check(run.save_data() == before,"Forecast is nonmutating")
	_check(forecast.count == total and forecast.slots.size() == total,"Hard encounter keeps enemy count")
	_check(forecast.boss and forecast.boss_early == (round_no != 5) and not str(forecast.encounter_note).is_empty(),"Preparation identifies the actual encounter")
	_check(run.advance_phase().ok,"Start authored encounter")
	var boss_count: int = 0
	var shield_count: int = 0
	var blink_count: int = 0
	var expected_rewards: int = 0
	for index in range(total):
		var slot: Dictionary = forecast.slots[index]
		var delay: float = run._spawn()
		var enemy: Dictionary = run.enemies.back()
		_check(enemy.kind == slot.kind and is_equal_approx(float(enemy.hp),float(slot.health)) and is_equal_approx(float(enemy.speed),float(slot.speed)),"Forecast/live stats agree for slot %d" % index)
		_check(is_equal_approx(float(slot.delay_after),delay),"Forecast/live timing agrees for slot %d" % index)
		if enemy.has("blink_ready"):
			blink_count += 1
			_check(slot.get("role","") == "blink_runner" and enemy.blink_ready,"Blink matches preview and starts ready")
		expected_rewards += 12 if enemy.kind == "boss" else 2 if enemy.kind == "tank" else 1
		if enemy.kind == "boss":
			boss_count += 1
			_check(index == boss_slot,"Boss is in authored slot")
		if enemy.has("shield_ready"):
			shield_count += 1
			_check(slot.get("role","") == "shield_escort" and enemy.shield_ready,"Shield visible in preview and begins unspent")
	_check(expected_rewards == total+(14 if round_no in [15,20] else 13),"Each encounter retains old coin reward budget")
	_check(boss_count == 1 and shield_count == (2 if round_no in [5,20] else 1) and blink_count == (0 if round_no == 5 else 2),"Only designated units entered wave")
	_check(forecast.slots[{5:5,10:3,15:3,20:5}[round_no]].delay_after < 0.2,"Runner packet spawns close together")
	if round_no == 5:
		for escort_slot: int in [4,10]:
			_check(forecast.slots[escort_slot].role == "shield_escort" and forecast.slots[escort_slot].delay_after <= 0.3,"A cyan escort leads each packet")
			for runner_slot in [escort_slot+1,escort_slot+2]:
				_check(forecast.slots[runner_slot].kind == "runner","Two runners follow each escort")
	for difficulty: String in ["easy","medium"]:
		var regular: DefenseRun = _new(round_no,1023,difficulty)
		var unchanged: Dictionary = regular.wave_forecast()
		_check(unchanged.slots.is_empty() and not unchanged.boss_early and unchanged.encounter_note.is_empty(),"Non-Hard Siege keeps the legacy encounter")

func _verify_campaign_schedule() -> void:
	var previous_early_blink := 0.0
	for stage in range(1,51):
		var model := _new(stage)
		var base := model.wave_stats()
		var forecast := model.wave_forecast()
		var wanted: int = {5:Run.ENCOUNTER_PLAN_V5,10:Run.ENCOUNTER_PLAN_V2,15:Run.ENCOUNTER_PLAN_V4,20:Run.ENCOUNTER_PLAN_V5}.get(stage,Run.ENCOUNTER_PLAN_V6)
		_check(model._upcoming_plan_version(int(base.count)) == wanted and forecast.slots.size() == int(base.count),"Hard plan covers Round %d" % stage)
		_check(forecast.boss == (stage % 5 == 0) and (forecast.boss or not forecast.boss_early),"Round %d boss label follows the actual lineup" % stage)
		var prior_counts: Dictionary = {}
		var actual_counts: Dictionary = {}
		model.advance_phase()
		model.advance_phase()
		_check(model._battle_plan_version == wanted,"Actual launch chooses preview plan at Round %d" % stage)
		for index in range(int(base.count)):
			var base_slot := model._enemy_blueprint(index,int(base.count),base)
			var planned_slot: Dictionary = forecast.slots[index]
			var delay := model._spawn()
			var live: Dictionary = model.enemies.back()
			var kind: String = base_slot.kind
			prior_counts[kind] = int(prior_counts.get(kind,0)) + 1
			kind = live.kind
			actual_counts[kind] = int(actual_counts.get(kind,0)) + 1
			_check(live.kind == planned_slot.kind and is_equal_approx(float(live.hp),float(planned_slot.health)) and is_equal_approx(float(live.speed),float(planned_slot.speed)) and is_equal_approx(delay,float(planned_slot.delay_after)),"Forecast and spawn agree at %d/%d" % [stage,index])
			if live.has("blink_ready"):
				_check(float(live.blink_landing) < model.route_length-Run.BLINK_MIN_CLEARANCE,"Blink cannot spawn at the exit")
		if wanted == Run.ENCOUNTER_PLAN_V6:
			_check(actual_counts == prior_counts,"V6 keeps the whole roster, health, and rewards budget at Round %d" % stage)
			if stage >= 21:
				var landing := model._blink_landing_for(model._encounter_for(wanted,int(base.count)),40.0)
				_check(landing >= previous_early_blink and landing <= 40.0*0.615,"Deep blink marker grows safely across the late campaign")
				previous_early_blink = landing
		for difficulty: String in ["easy","medium"]:
			var normal := _new(stage,1023,difficulty)
			var neutral := normal.wave_forecast()
			_check(neutral.slots.is_empty() and neutral.encounter_note.is_empty(),"Neither easier difficulty adopts the Hard-only schedule")

func _verify_bloom_schedule() -> void:
	# Keep the original roster and distinct shield/jump plans while
	# tightening the gaps and moving the heavy unit off the final slot.
	for difficulty in ["easy","medium","hard"]:
		var run := Run.new()
		run.new_run(1023,{"combat_difficulty":difficulty})
		for stage in range(1,51):
			run.round_no = stage
			run.phase = "solve"
			run.advance_phase()
			var forecast := run.wave_forecast()
			var total := int(forecast.count)
			var gaps := 0
			var bosses := 0
			var last_start := 0.35
			_check(forecast.pack_count == (3 if total >= 21 else 2),"Two or three packs, based on roster")
			_check(forecast.boss_early == forecast.boss,"Every boss is supported by followers")
			_check(forecast.slots.is_empty() == (difficulty != "hard"),"Hard Siege has the special plans")
			run.advance_phase()
			for i in range(total):
				var interval := run._spawn()
				var enemy: Dictionary = run.enemies.back()
				if i < total-1: last_start += interval
				if interval >= 0.95: gaps += 1
				if enemy.kind == "boss":
					bosses += 1
					_check(i < total-1,"A boss never trails the final group")
				if difficulty == "hard":
					var slot: Dictionary = forecast.slots[i]
					_check(slot.kind == enemy.kind and is_equal_approx(slot.delay_after,interval) and is_equal_approx(enemy.speed,slot.speed) and is_equal_approx(enemy.hp,slot.health),"Bloom forecast matches live Hard stats and timing")
			_check(gaps == forecast.pack_count-1 and last_start < 11.5,"Short breaks divide the planned packs")
			_check(bosses == (1 if stage % 5 == 0 else 0),"One boss every fifth round")

func _verify_mid_campaign_resume() -> void:
	var previous := _new(44)
	previous.advance_phase()
	previous.advance_phase()
	previous._battle_plan_version = 0
	for i in range(9): previous._spawn()
	var old := Run.new()
	_check(old.load_data(JSON.parse_string(JSON.stringify(previous.save_data()))) and old._battle_plan_version == 0,"Retail legacy mid-wave save continues without new blink or escort rules")
	_check(is_equal_approx(old._spawn(),float(previous.wave_stats().spawn_interval)) and not old.enemies.back().has("blink_ready"),"Old saved Round 44 preserves the original pending enemy")
	var current := _new(44)
	current.advance_phase()
	current.advance_phase()
	for i in range(9): current._spawn()
	var resumed := Run.new()
	_check(resumed.load_data(JSON.parse_string(JSON.stringify(current.save_data()))) and resumed._battle_plan_version == Run.ENCOUNTER_PLAN_V6,"New late plan and deeper blink resume through the normal JSON save")
	_check(is_equal_approx(current._spawn(),resumed._spawn()) and current.enemies.back().kind == resumed.enemies.back().kind,"Reload preserves the next new-wave slot")
	var blink_seen := false
	for enemy in resumed.enemies:
		if enemy.has("blink_ready"):
			blink_seen = true
			var mark: float = float(enemy.blink_landing)
			enemy.progress = 0.95
			resumed._try_blink(enemy,1.0)
			_check(enemy.blink_ready,"A late blink has a longer visible wind-up")
			enemy.progress = minf(2.35,mark*0.46)
			resumed._try_blink(enemy,0.50)
			_check(enemy.blink_ready,"Frost delays a late blink too")
			resumed._try_blink(enemy,1.0)
			_check(not enemy.blink_ready and is_equal_approx(float(enemy.progress),mark),"Resumed late scout blinks only to its original marker")
	_check(blink_seen,"Late JSON fixture contains a real blink threat")

func _verify_late_gravity_recovery() -> void:
	var run := _new(44)
	var cell := run.board.find(0)
	run.place(cell,run.solution[cell])
	run.advance_phase()
	run.advance_phase()
	run._spawn()
	var enemy: Dictionary = run.enemies.back()
	enemy.progress = 3.0
	enemy.hp = 3000.0
	enemy.max_hp = 3000.0
	enemy.pos = run.position_on_route(3.0)
	var tower: Dictionary = run.towers[cell]
	var stats := run._stats_for_tower(tower)
	stats.effects.gravity = 8.0
	run._fire(tower,enemy,stats)
	var pushed: float = float(enemy.progress)
	_check(pushed < 2.5 and enemy.has("gravity_off_balance_until"),"First late-wave Gravity hit still creates a noticeable shove")
	run._fire(tower,enemy,stats)
	_check(is_equal_approx(float(enemy.progress),pushed),"Repeated hits in the same burst cannot pin the enemy")
	var restored := Run.new()
	_check(restored.load_data(JSON.parse_string(JSON.stringify(run.save_data()))),"Gravity recovery survives a mid-wave JSON save")
	run.battle_time = Run.LATE_GRAVITY_OFF_BALANCE_SECONDS + 0.01
	run._fire(tower,enemy,stats)
	_check(float(enemy.progress) < pushed and pushed-float(enemy.progress) < float(enemy.speed)*0.30*Run.LATE_GRAVITY_OFF_BALANCE_SECONDS,"Repeated shoves preserve net forward movement even under maximum Frost")
	var invalid := run.save_data()
	invalid.state.enemies.back().gravity_off_balance_until = 999.0
	_check(not restored.load_data(invalid),"A corrupted infinite-duration recovery state is rejected")

func _verify_resume() -> void:
	var source: DefenseRun = _new(5)
	source.advance_phase()
	source.advance_phase()
	for i in range(11): source._spawn()
	source.enemies.back().shield_ready = false
	var encoded: Variant = JSON.parse_string(JSON.stringify(source.save_data()))
	var resumed: DefenseRun = Run.new()
	_check(resumed.load_data(encoded),"Authored active save survives JSON")
	_check(resumed._battle_plan_version == 5 and resumed.spawned == 11 and not bool(resumed.enemies.back().shield_ready),"Authored plan and spent shield restore")
	resumed._spawn()
	_check(resumed.enemies.back().kind == "runner","Authored slots continue after reload")
	var v2_r5: DefenseRun = _new(5)
	v2_r5.advance_phase()
	v2_r5.advance_phase()
	v2_r5._battle_plan_version = 2
	for i in range(4): v2_r5._spawn()
	var old_r5: DefenseRun = Run.new()
	_check(old_r5.load_data(JSON.parse_string(JSON.stringify(v2_r5.save_data()))),"Old Round 5 V2 progress restores")
	_check(old_r5.wave_forecast().slots[4].kind == "runner","Old Round 5 keeps its original first runner, not the relay escort")
	old_r5._spawn()
	_check(old_r5._battle_plan_version == 2 and not old_r5.enemies.back().has("shield_ready"),"V2 active Round 5 does not silently adopt V3")
	var malformed := resumed.save_data()
	malformed.state.round_no = 10
	_check(not old_r5.load_data(malformed),"A V5 round plan cannot be loaded against Round 10")
	var previous_r5: DefenseRun = _new(5)
	previous_r5.advance_phase()
	previous_r5.advance_phase()
	previous_r5._battle_plan_version = 3
	for i in range(5): previous_r5._spawn()
	_check(old_r5.load_data(previous_r5.save_data()) and old_r5._battle_plan_version == 3 and is_equal_approx(float(old_r5.wave_forecast().slots[4].delay_after),0.28),"Old V3 Round 5 resumes with its original cadence")
	var legacy: DefenseRun = _new(10)
	legacy.advance_phase()
	legacy.advance_phase()
	legacy._battle_plan_version = 0
	for i in range(7): legacy._spawn()
	var state: Dictionary = legacy.save_data()
	_check(not state.state.has("battle_plan_version"),"Create a legacy-format battle state")
	var legacy_resumed: DefenseRun = Run.new()
	_check(legacy_resumed.load_data(state),"Old in-progress battle is accepted")
	_check(legacy_resumed.wave_forecast().slots.is_empty(),"Old active battle does not acquire a new plan")
	var interval: float = legacy_resumed._spawn()
	_check(legacy_resumed.enemies.back().kind == "grunt" and is_equal_approx(interval,float(legacy_resumed.wave_stats().spawn_interval)),"Old active round 10 does not spawn the early boss or change the cadence")
	while legacy_resumed.spawned < legacy_resumed.spawn_total: legacy_resumed._spawn()
	_check(legacy_resumed.enemies.back().kind == "boss","Legacy battle still ends with its original boss slot")
	var prep: DefenseRun = _new(10)
	prep.advance_phase()
	var old_prep: DefenseRun = Run.new()
	_check(old_prep.load_data(prep.save_data()) and old_prep.wave_forecast().boss_early,"Unlaunched old prep can safely preview the candidate plan")
	old_prep.advance_phase()
	_check(old_prep._battle_plan_version == 2,"Launching an old prep deliberately opts into its visible new forecast")

	var v1: DefenseRun = _new(10)
	v1.advance_phase()
	v1.advance_phase()
	v1._battle_plan_version = 1
	for i in range(9): v1._spawn()
	var previous_qa: DefenseRun = Run.new()
	_check(previous_qa.load_data(JSON.parse_string(JSON.stringify(v1.save_data()))),"Previous QA save restores its own plan")
	previous_qa._spawn()
	_check(previous_qa._battle_plan_version == 1 and not previous_qa.enemies.back().has("blink_ready"),"Reloading V1 never introduces a V2 blink")

func _verify_r15_resume() -> void:
	var live: DefenseRun = _new(15)
	live.advance_phase()
	live.advance_phase()
	for i in range(9): live._spawn()
	var resumed: DefenseRun = Run.new()
	_check(resumed.load_data(JSON.parse_string(JSON.stringify(live.save_data()))),"V4 active wave resumes")
	_check(resumed._battle_plan_version == 4 and resumed.wave_forecast().boss_early,"V4 persists exact forecast")
	resumed._spawn()
	resumed._spawn()
	_check(resumed.enemies.back().has("blink_ready"),"Later blink still spawns after resume")
	live._battle_plan_version = 0
	live.enemies.clear()
	_check(resumed.load_data(JSON.parse_string(JSON.stringify(live.save_data()))),"Old Round 15 save accepted")
	_check(resumed.wave_forecast().slots.is_empty(),"Old Round 15 battle keeps legacy cadence")
	while resumed.spawned < resumed.spawn_total: resumed._spawn()
	_check(resumed.enemies.back().kind == "boss","Old Round 15 still ends with boss")

func _verify_r15_budget() -> void:
	var run: DefenseRun = _new(15)
	for corruption: int in [0,1,7]:
		run.corruption = corruption
		var stats: Dictionary = run.wave_stats()
		var prior: Array[float] = []
		var current: Array[float] = []
		var prior_count: Dictionary = {}
		var current_count: Dictionary = {}
		var authored: Dictionary = run._encounter_for(4,int(stats.count))
		for index in range(int(stats.count)):
			var a: Dictionary = run._enemy_blueprint(index,int(stats.count),stats)
			var b: Dictionary = run._enemy_blueprint(index,int(stats.count),stats,authored)
			prior.append(float(a.health))
			current.append(float(b.health))
			prior_count[a.kind] = int(prior_count.get(a.kind,0))+1
			current_count[b.kind] = int(current_count.get(b.kind,0))+1
		prior.sort()
		current.sort()
		_check(prior == current and prior_count == current_count,"R15 preserves HP and enemy type budgets at every tested corruption")
	var subsequent := _new(16)
	_check(subsequent._upcoming_plan_version(int(subsequent.wave_stats().count)) == Run.ENCOUNTER_PLAN_V6 and not subsequent.wave_forecast().boss,"Round 16 starts its own campaign plan, not the Round 15 breakthrough")

func _enemy(id: int, pos: Vector2, progress: float) -> Dictionary:
	return {"id":id,"pos":pos,"progress":progress,"hp":100.0,"max_hp":100.0,"slow":1.0,"slow_time":0.0,"kind":"runner"}

func _verify_shield() -> void:
	var run: DefenseRun = _new(5)
	var cell: int = run.board.find(0)
	run.place(cell,run.solution[cell])
	run.advance_phase()
	run.advance_phase()
	var origin: Vector2 = run.cell_position(cell)
	var target := _enemy(1,origin+Vector2(0.5,0.0),3.0)
	var escort := _enemy(2,origin+Vector2(0.65,0.10),3.3)
	var splash := _enemy(3,origin+Vector2(0.85,0.0),3.4)
	escort.kind = "tank"
	escort.shield_ready = true
	run.enemies.assign([target,escort,splash])
	run.drain_events()
	var tower: Dictionary = run.towers[cell]
	var stats := {"damage":9.0,"range":2.4,"effects":{"frost":1.0,"blast":1.0}}
	run._fire(tower,target,stats)
	_check(not escort.shield_ready and target.hp == 100.0 and escort.hp < 91.0,"Intercept redirects direct damage once and does not stop splash hitting escort")
	_check(target.slow_time > 0.0 and splash.hp < 100.0,"Frost still slows original target and splash still hits another enemy")
	_check(run.drain_events().any(func(event: Dictionary) -> bool: return event.type == "shield_break"),"Shield break emits its visual event")
	run._fire(tower,target,stats)
	_check(target.hp == 91.0,"Next direct shot reaches the target normally")
	escort.shield_ready = true
	escort.progress = 6.0
	_check(run._intercept_direct(target,origin,2.4) == target and escort.shield_ready,"No redirect for far-apart route positions")
	escort.progress = 3.3
	escort.pos = origin+Vector2(5,0)
	_check(run._intercept_direct(target,origin,2.4) == target and escort.shield_ready,"No redirect to an out-of-range escort")
	escort.pos = origin
	_check(run._intercept_direct(escort,origin,2.4) == escort and escort.shield_ready,"Direct hits on the escort do not spend its ally shield")
	escort.hp = 0.0
	_check(run._intercept_direct(target,origin,2.4) == target,"Defeated escort cannot intercept")

func _verify_blink() -> void:
	var run: DefenseRun = _new(10)
	run.advance_phase()
	run.advance_phase()
	for i in range(10): run._spawn()
	var scout: Dictionary = run.enemies.back()
	var landing: float = float(scout.blink_landing)
	run.drain_events()
	_check(landing > 0.9 and landing <= run.route_length*0.40 and landing <= run.route_length - 1.75,"Blink leaves substantial counterplay route")
	run._try_blink(scout,1.0)
	_check(scout.blink_ready and float(scout.progress) == 0.0,"Blink is not immediate")
	scout.progress = 0.92
	run._try_blink(scout,0.4)
	_check(scout.blink_ready and float(scout.progress) == 0.92,"Frost pauses the readied blink")
	var resumed: DefenseRun = Run.new()
	_check(resumed.load_data(JSON.parse_string(JSON.stringify(run.save_data()))),"Charging scout survives reload")
	scout = resumed.enemies.back()
	resumed._try_blink(scout,1.0)
	_check(not scout.blink_ready and is_equal_approx(float(scout.progress),landing) and scout.pos == resumed.position_on_route(landing),"Blink uses precisely the advertised landing")
	var blink_count: int = 0
	for event in resumed.drain_events():
		if event.type == "blink": blink_count += 1
	resumed._try_blink(scout,1.0)
	_check(blink_count == 1 and resumed.drain_events().is_empty(),"The jump and visual event can happen only once")
	var spent: DefenseRun = Run.new()
	_check(spent.load_data(JSON.parse_string(JSON.stringify(resumed.save_data()))) and not spent.enemies.back().blink_ready,"Spent blink stays spent on reload")
	scout.blink_ready = true
	scout.progress = landing + 0.1
	resumed._try_blink(scout,0.4)
	_check(not scout.blink_ready and float(scout.progress)>landing,"Never blink backwards after being slowed past the marker")
	var malformed: Dictionary = resumed.save_data()
	malformed.state.enemies.back().blink_landing = resumed.route_length
	_check(not spent.load_data(malformed),"Reject corrupt unsafe landing data")

func _observe(seed_value: int, round_no: int, budget: int, policy: String) -> void:
	var seed_run: DefenseRun = _new(round_no,seed_value)
	var left: int = budget
	for offset in range(81):
		var cell: int = (offset*37)%81
		if left > 0 and seed_run.board[cell] == 0 and seed_run.place(cell,seed_run.solution[cell]).ok: left -= 1
	seed_run.advance_phase()
	if policy != "starter": _prep(seed_run,policy)
	seed_run.advance_phase()
	var snapshot: Dictionary = seed_run.save_data()
	var candidate: Dictionary = _battle(snapshot,-1)
	var prior: Dictionary = _battle(snapshot,2 if round_no != 15 else 0)
	var legacy: Dictionary = _battle(snapshot,0)
	var released: Dictionary = _battle(snapshot,{5:3,10:2,15:4,20:0}[round_no])
	_check(not candidate.is_empty() and not prior.is_empty() and not legacy.is_empty() and not released.is_empty(),"Snapshot replays for paired seeded comparisons")
	_check(candidate.settled,"Every comparison finishes within the simulation budget")
	if round_no == 10:
		candidate.erase("runtime_ms")
		prior.erase("runtime_ms")
		_check(candidate == prior,"Round 10 combat outcomes do not change")
	elif round_no == 5 and budget in [8,18] and (policy == "starter" or policy.begins_with("bare_")):
		_check(candidate.damage <= 2,"Partial boards can still finish Round 5 with at most one tank or two runner leaks")
		if candidate.damage == 0: low_module_clean_clears += 1
		low_module_pressure_deltas.append(float(candidate.runner_depth) - float(released.runner_depth))
	print("HARD_PROBE ",JSON.stringify({"seed":seed_value,"round":round_no,"placements":budget-left,"policy":policy,"before":legacy,"v2":prior,"played_037":released,"after":candidate}))

func _prep(run: DefenseRun, policy: String) -> void:
	var ranked: Array[int] = []
	var coverage: Dictionary = {}
	for cell: int in run.towers:
		ranked.append(cell)
		coverage[cell] = 0
		for sample in range(51):
			if run.cell_position(cell).distance_to(run.position_on_route(run.route_length*sample/50.0)) <= 2.4: coverage[cell] += 1
	ranked.sort_custom(func(a: int,b: int) -> bool: return coverage[a] > coverage[b] if coverage[a] != coverage[b] else a < b)
	var best: int = ranked[0]
	var distributed: Array[int] = [best]
	for quartile: float in [0.35,0.75]:
		var point: Vector2 = run.position_on_route(run.route_length*quartile)
		var selected: int = -1
		var nearest: float = INF
		for cell: int in ranked:
			if distributed.has(cell): continue
			var distance: float = run.cell_position(cell).distance_to(point)
			if distance < nearest:
				selected = cell
				nearest = distance
		distributed.append(selected)
	var index: int = 0
	for item: Dictionary in run.items.duplicate():
		if item.type != "attachment" or policy.begins_with("bare_"): continue
		_check(run.equip_item(best if policy.ends_with("stack") else distributed[index],item.id).ok,"Prep spends real earned gear")
		index += 1
	# Same tower level budget in both policies, within the available credits.
	# A single L3 tower costs more; do not assume equal spent credits.
	for step in range(2):
		_check(run.upgrade_tower(best if policy.ends_with("stack") else distributed[step]).ok,"Prep spends real earned credits")

	if policy.begins_with("max_"):
		# Equal synthetic late-game budget, using normal upgrade/equip operations.
		run.credits += 1500
		var builds: Array = [best,best,best,best,best] if policy == "max_stack" else [best,distributed[1],distributed[2],distributed[1],distributed[2]]
		for cell in builds: _check(run.upgrade_tower(cell).ok,"Same total upgrade purchases")
		for gear_index in range(2):
			var power_kind: String = ["power","rapid"][gear_index]
			run.items.append({"id":run._id(),"type":"attachment","kind":power_kind,"power":3.0,"color":"ffd399","name":power_kind})
			_check(run.equip_item(builds[gear_index],run.items.back().id).ok,"Same two strong modules fit within normal stack cap")

func _battle(snapshot: Dictionary, version: int) -> Dictionary:
	var run: DefenseRun = Run.new()
	if not run.load_data(snapshot): return {}
	if version >= 0: run._battle_plan_version = version
	var runner_depth: float = 0.0
	var boss_depth: float = 0.0
	var leaks: int = 0
	var blocks: int = 0
	var blinks: int = 0
	var start := Time.get_ticks_usec()
	run.drain_events()
	for tick in range(2400):
		if run.phase != "battle": break
		run.update(0.05)
		for enemy: Dictionary in run.enemies:
			var depth: float = float(enemy.progress)/run.route_length
			if enemy.kind == "runner": runner_depth = maxf(runner_depth,depth)
			if enemy.kind == "boss": boss_depth = maxf(boss_depth,depth)
		for event: Dictionary in run.drain_events():
			if event.type == "leak":
				leaks += 1
				if event.kind == "runner": runner_depth = 1.0
				if event.kind == "boss": boss_depth = 1.0
			if event.type == "shield_break": blocks += 1
			if event.type == "blink": blinks += 1
	return {"settled":run.phase != "battle","leaks":leaks,"damage":run.combat_report.core_damage,"runner_depth":snappedf(runner_depth,0.01),"boss_depth":snappedf(boss_depth,0.01),"shield_intercepts":blocks,"blinks":blinks,"runtime_ms":snappedf((Time.get_ticks_usec()-start)/1000.0,0.1),"seconds":snappedf(run.battle_time,0.1)}
