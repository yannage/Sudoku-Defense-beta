extends SceneTree

var scene
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func find_button(caption: String) -> Button:
	for item in scene.overlay.find_children("*","Button",true,false):
		if item.text == caption: return item
	return null

func finish_wave() -> void:
	for i in range(10000):
		if scene.run.phase != "battle": break
		scene.run.update(0.05)

func plant_towers(count: int) -> void:
	for cell in range(81):
		if scene.run.towers.size() >= count: return
		if scene.run.board[cell] == 0:
			scene._action(scene.run.place(cell,scene.run.solution[cell]))

func relay_probe(enabled: bool, arrangement: String) -> void:
	var model = scene.RunScript.new()
	model.new_run(42)
	model.chain_relay_trial = enabled
	# Origin (0,0), single natural bounce just beyond its range (2.5,0).
	# A downstream receiver (4,0) can relay to (3.4,0) but not recur.
	var cells := [0,4,8] if arrangement != "stacked_choke" else [0,9,18]
	for cell: int in cells:
		model.towers[cell] = {"cell":cell,"number":1,"level":1,"illegal":false,"attachments":[{"kind":"electric","power":0.9}]}
	if arrangement == "stacked_modules":
		model.towers[8].attachments = []
		model.towers[0].attachments.append({"kind":"electric","power":0.1})
	if arrangement == "illegal_receiver":
		model.towers[4].illegal = true
	var targets: Array[Dictionary] = []
	for index in range(4):
		targets.append({"id":index+101,"kind":"runner","hp":100.0,"max_hp":100.0,"pos":Vector2([1.5,2.5,3.4,4.2][index],0)})
	model.enemies.assign(targets)
	var expected: bool = enabled and arrangement == "spread"
	var expected_hops: int = 2 if arrangement == "stacked_modules" else 1
	model._fire(model.towers[0],targets[0],model.tower_stats(0))
	var relay_hits := 0
	var ordinary_hops := 0
	for event: Dictionary in model.drain_events():
		if event.type != "shot" or event.has("cell"): continue
		if event.get("relay",false): relay_hits += 1
		else: ordinary_hops += 1
	check(relay_hits == int(expected), "Exact relay cap and gating: " + arrangement)
	check(ordinary_hops == expected_hops,"Natural chain count remains unchanged: " + arrangement)
	check(is_equal_approx(float(targets[0].hp),91.0),"Direct shot damage never gains a multiplier")
	if expected:
		check(is_equal_approx(float(targets[2].hp),100.0 - 9.0 * (0.30+0.12*0.9) * 0.75),"Relay uses regular falloff")
	check(float(targets[3].hp) == 100.0,"No repeated relay or return hit")
	model.new_run(43)
	check(not model.chain_relay_trial,"Reset removes test feature state")

func exercise() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	relay_probe(false,"spread")
	for arrangement in ["spread","stacked_choke","stacked_modules","illegal_receiver"]:
		relay_probe(true,arrangement)
	check(OS.get_user_data_dir().get_file() == "Sudoku Defense Demo Hard Siege QA","Separate demo data directory")
	check(not Engine.has_singleton("Steam") and not scene.steam_platform.get_status().available,"Demo has no Steam SDK or authenticated account")
	check(find_button("Play the guided first wave") != null and find_button("Settings") != null,"Try the guide or open settings from launch")
	scene._start_demo_guide()
	await process_frame
	check(scene.tutorial.active and scene.run.max_rounds == 1,"Guided real wave is capped at round one")
	for i in range(2):
		var cell: int = scene.tutorial.target_cell
		scene._action(scene.run.place(cell,scene.run.solution[cell]))
		scene.tutorial.observe()
	scene._advance()
	check(scene.run.phase == "prep","Planting real answers unlocks preparation")
	scene._action(scene.run.equip_item(scene.run.towers.keys()[0],scene.run.items[0].id))
	scene.tutorial.observe()
	scene._advance()
	check(scene.run.phase == "battle","A fitted tower can launch")
	finish_wave()
	check(scene.run.phase == "won","Guided battle ends at wave one")
	scene.tutorial.observe()
	var cheapest: Dictionary = scene.run.chests[0]
	for chest: Dictionary in scene.run.chests:
		if int(chest.cost) < int(cheapest.cost): cheapest = chest
	check(scene.run.open_chest(cheapest.id).ok,"Reward opens after guided wave")
	for event in scene.run.drain_events(): scene.tutorial.event_seen(event)
	scene.tutorial.observe()
	check(scene.tutorial.step == 7,"Wave and reward completed")
	scene.tutorial.finish()
	check(find_button("Play a fresh board") != null,"Completion leads directly to replay")
	check(find_button("Buy or wishlist on Steam") != null,"Full game is available from result")
	scene._start_fresh_board()
	var first_seed: int = scene.run.seed_value
	check(not scene.tutorial.active and scene.run.mode == "freeplay" and scene.run.solve_pace == "untimed","Replay uses one-wave untimed free play")
	check(not scene.run.chain_relay_trial and scene.run.items.size() == 4,"Fresh board retains starter supplies and no relay")
	plant_towers(10)
	scene._advance()
	scene._advance()
	finish_wave()
	scene._show_result()
	check(scene.run.phase == "won" and find_button("Play a fresh board") != null,"Replay victory ends the demo")
	scene._start_fresh_board()
	check(scene.run.seed_value != first_seed,"Replaying produces a fresh puzzle")
	check(scene.run.achievement_stats.run_id.is_empty(),"Demo replay produces no eligible achievements")
	scene._show_demo_end(false,0)
	check(find_button("Buy or wishlist on Steam") != null,"A loss also offers replay and the full game")
	scene._show_menu(true)
	var shield_button := find_button("Hard Siege 5 · Shield Escort")
	check(shield_button != null and find_button("Hard Siege 10 · Boss Ambush") != null,"Both Hard encounters are accessible from the demo menu")
	var trial_names := {5:"Hard Siege 5 · Shield Escort",10:"Hard Siege 10 · Boss Ambush",15:"Hard Siege 15 · Breakthrough",20:"Hard Siege 20 · Double Breach"}
	for trial_round: int in trial_names:
		var name_text: String = trial_names[trial_round]
		var trial_button := find_button(name_text)
		check(trial_button != null,"Trial button exists")
		if trial_button == null: continue
		trial_button.pressed.emit()
		check(scene.run.round_no == trial_round and scene.run.max_rounds == trial_round and scene.run.combat_difficulty == "hard" and scene.run.seed_value == 1023,"Trial is seeded, Hard, and capped at the selected wave")
		var preview: Dictionary = scene.run.wave_forecast()
		check(not str(preview.encounter_note).is_empty() and bool(preview.boss_early) == (trial_round != 5),"Encounter forecast matches requested trial")
		check(scene.overlay.has_meta("wave_intel"),"Trial opens Wave Intel before solving")
		scene._close_overlay()
		plant_towers(7 if trial_round == 15 else 54)
		scene._advance()
		check(scene.run.items.size() == 16 and scene.run.chain_relay_trial,"Only the dedicated Hard trial uses the test stash and synergy")
		check(scene._chain_relay_status() == "Chain Relay 0/3","Prepare communicates build progress before equipping")
		var gear_index := 0
		for gear: Dictionary in scene.run.items.duplicate():
			if gear.kind != "electric" or gear_index >= 3: continue
			var cell: int = scene.run.towers.keys()[gear_index]
			scene._action(scene.run.equip_item(cell,gear.id))
			gear_index += 1
			if gear_index == 2: check(scene._chain_relay_status() == "Chain Relay 2/3","Prepare updates to two")
		check(gear_index == 3 and scene._chain_relay_status() == "Chain Relay active","Three distinct electric towers activate Chain Relay")
		if trial_round == 15:
			check(scene.run.towers.size() == 7,"Round 15 tested with seven actual Sudoku placements")
			var equipped := 0
			for gear: Dictionary in scene.run.items.duplicate():
				if gear.type != "attachment": continue
				check(scene.run.equip_item(scene.run.towers.keys()[equipped % 7],gear.id).ok,"Round 15 can equip the whole test stash")
				equipped += 1
			check(equipped == 12,"All remaining attachments fit across seven towers")
		scene._advance()
		check(scene.run.phase == "battle","Trial launches through normal prepare flow")
		finish_wave()
		scene._show_result()
		check(scene.run.phase in ["won","lost"] and not scene.has_active_run,"Trial ends after exactly one battle")
		scene._show_menu(true)
	scene._save()
	check(not scene.run_save.has_save() and not FileAccess.file_exists("user://sudoku-defense-achievements.json"),"Demo writes no run or achievement files")
	scene.queue_free()
	await process_frame
	if failures == 0: print("DEMO_FLOW_PASS")
	quit(1 if failures else 0)
