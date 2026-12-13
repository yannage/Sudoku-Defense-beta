extends SceneTree
## Ability timings, warning markers, save boundaries and both boss renderers.
## Pass -- --boss-captures under a graphics display for 1280x800 frames.
const Run = preload("res://scripts/run.gd")
const Save = preload("res://scripts/run_save.gd")
const Boss = preload("res://scripts/wild_boss.gd")
const BossArt = preload("res://scripts/wild_boss_art.gd")
const Native = preload("res://scripts/board.gd")
const Canvas = preload("res://scripts/board_canvas.gd")
var checks := 0
var failures := 0
var captures := false

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _exercise() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280,800)
	captures = "--boss-captures" in OS.get_cmdline_user_args()
	for stage in range(1,51):
		var info := Boss.info(stage)
		_check(info.is_empty() == (stage % 5 != 0), "Boss cadence %d" % stage)
		if info.is_empty(): continue
		_check(info.hint.length() <= 41 and not info.name.is_empty(),"Short HUD hint %d" % stage)
		for rush in [false,true]:
			_ability(stage,rush)
	_legacy()
	for canvas in [false,true]: await _render(canvas)
	print("WILD_BOSSES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures > 0 else 0)

func _prepare(stage: int, rush: bool) -> DefenseRun:
	var run = Run.new()
	run.new_run(2046,{"puzzle_difficulty":"medium","combat_difficulty":"hard"})
	run.round_no = stage
	run._new_board()
	for cell in range(81):
		if run.board[cell] == 0: run.place(cell,run.solution[cell])
	run.advance_phase()
	if rush: run.toggle_overgrowth()
	run.advance_phase()
	return run

func _boss(run: DefenseRun) -> Dictionary:
	for enemy in run.enemies:
		if enemy.kind == "boss": return enemy
	return {}

func _isolate(run: DefenseRun) -> Dictionary:
	# Exercise the actual spawn slots but keep one boss on a controlled lane
	# with tower cooldowns held, so no amount of DPS can skip a telegraph.
	if run.overgrowth: run._rush()
	else:
		while run.spawned < run.spawn_total: run._spawn()
	var enemy := _boss(run)
	run.enemies.assign([enemy])
	run.bloom_box = -1
	for tower in run.towers.values(): tower.cooldown = 45.0
	run.drain_events()
	return enemy

func _ability(stage: int, rush: bool) -> void:
	var run := _prepare(stage,rush)
	var enemy := _isolate(run)
	var id: String = enemy.wild.id
	_check(run.boss_info().id == id,"Prepare and battle agree")
	var expected_exit := Boss.dig_landing(run)
	if id == "spore":
		run.update(0.15)
		_check(enemy.wild.mode == "rest","Healthy Spore Mother holds her spores")
		run._damage(enemy,enemy.max_hp*0.25,Color.WHITE)
	var warnings := {}
	var casts := {}
	var restored = Run.new()
	var resuming := false
	var checked_bind := false
	for i in range(160):
		if run.phase != "battle": break
		var before: Dictionary = {}
		for cell in enemy.wild.cells: before[cell] = run.towers[cell].cooldown
		var underground: bool = enemy.underground
		run.update(0.05)
		if underground and not enemy.underground:
			_check(enemy.pos.is_equal_approx(run.position_on_route(enemy.wild.landing)),"Dig resurfaces exactly on the marker")
		if resuming: restored.update(0.05)
		for event in run.drain_events():
			if event.type == "boss_warn":
				warnings[event.ability] = run.battle_time
				if event.ability == "dig" and int(enemy.wild.step) == 0:
					_check(is_equal_approx(float(enemy.wild.landing),expected_exit),"Burrow marker agrees with actual first dig")
			if event.type != "boss_cast": continue
			var ability: String = event.ability
			_check(warnings.has(ability) and run.battle_time-warnings[ability] >= 0.55,"Warn before %s" % ability)
			casts[ability] = int(casts.get(ability,0))+1
			if ability == "armor":
				var facing := Boss.heading(run,enemy)
				_check(Boss.direct_hit(run,enemy,enemy.pos+facing,10.0) < 10.0,"Frontal fire meets shell")
				_check(Boss.direct_hit(run,enemy,enemy.pos-facing,10.0) == 10.0,"Fire from behind bypasses shell")
			if ability == "dig":
				_check(enemy.underground and enemy.wild.landing < run.route_length-2.9,"Underground phase leaves room")
				_check(run._select_target(run.towers.values()[0],{"range":100.0}).is_empty(),"Towers hold fire while boss is underground")
			if ability == "vine":
				_check(not enemy.wild.cells.is_empty() and enemy.wild.cells.size() <= 4,"Localized vines")
				for cell in enemy.wild.cells:
					_check(is_equal_approx(float(before[cell]),run.towers[cell].cooldown),"Vines pause the marked tower")
				checked_bind = true
			var data: Dictionary = JSON.parse_string(JSON.stringify(run.save_data()))
			_check(Save.new()._valid_data(data),"Run journal accepts %s" % ability)
			resuming = restored.load_data(data)
			_check(resuming,"Mid-ability resume %s" % ability)
			data.state.enemies[0].wild.cells = [81]
			_check(not Run.new().load_data(data),"Reject malformed vine targets")
	_check(not casts.is_empty() and resuming,"Round %d ability fired" % stage)
	if resuming:
		_check(run.boss_adds == restored.boss_adds and run.enemies.size() == restored.enemies.size(),"Resume retains all adds")
		if not _boss(restored).is_empty():
			_check(absf(_boss(restored).progress-enemy.progress) < 0.001,"Boss movement resumes")
	if id == "king": _check(casts.has("dig") and checked_bind and casts.has("spores"),"King combines the earlier abilities")
	if id == "strangler": _check(checked_bind,"Vines bind")
	if id == "snail": _check(casts.get("armor",0) > 1,"Armor cycles")
	if id == "burrower": _check(casts.get("dig",0) == (1 if stage == 5 else 2),"Late boss digs twice")
	if id in ["king","spore"]:
		_check(run.boss_adds == Boss.spore_limit(stage),"Spore count is bounded")
		var bank := [run.credits,run.fragments,run.chests.size(),run.rng.state]
		for add in run.enemies:
			if add.get("spore",false): run._damage(add,add.hp+1.0,Color.WHITE)
		_check(bank == [run.credits,run.fragments,run.chests.size(),run.rng.state],"Spores have no loot or RNG effects")

func _legacy() -> void:
	var run := _prepare(5,false)
	var data := run.save_data()
	data.state.erase("boss_adds")
	data.state.erase("wild")
	_check(run.load_data(data) and run.boss_info().is_empty(),"Resume 0.4.5 before a regular boss arrives")
	var boss := _isolate(run)
	_check(not boss.has("wild"),"Regular boss stays regular across migration")
	_check(run.load_data(run.save_data()) and run.boss_info().is_empty(),"Legacy launch marker survives resaving")

func _capture(name: String) -> void:
	if not captures: return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://build/wild-bosses")
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(path.path_join(name+".png")) == OK,"Capture "+name)

func _render(canvas: bool) -> void:
	root.disable_3d = canvas
	var run := _prepare(25,false)
	var unit := _isolate(run)
	run.towers.clear()
	run.enemies.clear()
	# Lineup for art inspection only. All five models use the live block
	# definitions, incoming damage, native HealthBar and web painter paths.
	for index in range(5):
		var enemy := unit.duplicate(true)
		enemy.id = 100+index
		enemy.pos = Vector2(1.0+1.5*index,4.0)
		Boss.start(enemy,5*(index+1))
		run.enemies.append(enemy)
	var board = Canvas.new() if canvas else Native.new()
	root.add_child(board)
	board.setup(run)
	board.set_board_rect(Rect2(64,20,1152,760))
	board.set_reduced_motion(true)
	for tick in 20: board.tick(0.05)
	var styles := {}
	for enemy in run.enemies:
		styles[BossArt._key(enemy)] = true
		if not canvas:
			var entry: Dictionary = board._enemy_nodes[enemy.id]
			_check(entry.body.get_child_count() >= 10 and entry.bar.visible,"Detailed boss with health bar")
	_check(styles.size() == 5,"Distinct silhouettes for all bosses")
	var label := "canvas" if canvas else "native"
	await _capture(label+"-lineup")
	for enemy in run.enemies:
		enemy.wild.ability = ["dig","spores","armor","vine","armor"][int(enemy.id)-100]
		enemy.wild.mode = "cast"
		enemy.wild.cells = [33,45]
		if enemy.wild.ability == "dig":
			enemy.underground = true
			enemy.wild.landing = 4.8
	board.tick(0.05)
	await _capture(label+"-cast")
	run.enemies.clear()
	board.tick(0.05)
	if not canvas: _check(board._enemy_nodes.is_empty(),"Boss and markers cleared")
	board.queue_free()
	await process_frame
