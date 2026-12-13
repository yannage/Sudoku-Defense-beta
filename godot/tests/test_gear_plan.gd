extends SceneTree
## Exercise loadout UI, preview safety and save roundtrips without touching disk.
const Run = preload("res://scripts/run.gd")
const Dock = preload("res://scripts/dock.gd")
const GearPlan = preload("res://scripts/gear_plan.gd")

var run = Run.new()
var dock = Dock.new()
var checks := 0
var failed := false

func _initialize() -> void:
	call_deferred("_exercise")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error(message)

func frames() -> void:
	for i in range(4): await process_frame

func button(id: String) -> Button:
	for control in dock._focusable_buttons():
		if control.get_meta("focus_id","") == id: return control
	return null

func press(id: String) -> void:
	var control := button(id)
	check(control != null, "Missing action " + id)
	if control == null: return
	control.grab_focus()
	control.pressed.emit()
	await frames()
	check(root.get_visible_rect().grow(2).encloses(dock._shell.get_global_rect()),"Dock fits at " + id)

func plant() -> void:
	for cell in range(81):
		if not run.board[cell]: run.place(cell,run.solution[cell])
	run.advance_phase()

func _exercise() -> void:
	root.size = Vector2i(1280,800)
	run.new_run(2046, {"mode":"campaign","puzzle_difficulty":"medium"})
	plant()
	root.add_child(dock)
	dock.setup(run)
	dock.set_controller_mode(true)
	dock.changed.connect(func(_result): dock.refresh())
	var cell: int = -1
	for candidate in run.towers:
		if GearPlan.coverage(run,candidate,2.4).tiles > 1.0:
			cell = candidate
			break
	dock.open_controller_workshop(cell)
	await frames()
	var credits: int = run.credits
	await press("gear:quick")
	check(run.towers[cell].attachments.size() == 1 and run.credits == credits, "Quick fit uses exactly one owned module")
	var first: int = int(run.towers[cell].attachments[0].id)
	var digit: int = run.towers[cell].number
	await press("tab:bag")
	await press("plan:open")
	await press("plan:save")
	check(run.gear_presets.A.size() == 1, "Save captures current board")
	await press("plan:save")
	check(dock._confirm_replace and root.gui_get_focus_owner() == button("plan:cancel"), "Replacing needs a separate confirmation")
	await press("plan:cancel")
	check(not dock._confirm_replace,"Cancel preserves current plan")
	dock.close_panel()
	dock.remember_loadout()
	run.advance_phase()
	for i in range(60):
		if run.phase != "battle": break
		run.update(1)
	check(run.next_round().ok, "Play a second board")
	plant()
	var copy = Run.new()
	check(copy.load_data(JSON.parse_string(JSON.stringify(run.save_data()))),"Roundtrip with presets")
	run = copy
	dock.run = run
	dock.selected_cell = -1
	var before: String = JSON.stringify(run.save_data())
	dock.open_panel("bag")
	await frames()
	check(root.gui_get_focus_owner() == button("plan:open"), "Previous is easy to reach in Prepare")
	await press("plan:open")
	var plan := GearPlan.preview(run,"previous")
	check(plan.available == 1 and plan.fits[0].digit == digit, "A matching tower reuses the correct module")
	if plan.fits.is_empty():
		print("GEAR_PLAN_FAIL ", plan, " ", run.gear_presets)
		quit(1)
		return
	check(before == JSON.stringify(run.save_data()), "Preview is side-effect free")
	credits = run.credits
	await press("plan:fit")
	var target: int = plan.fits[0].cell
	check(run.credits == credits and run.towers[target].attachments[0].id == first, "Fit transfers the exact ID without spending")
	check(not GearPlan.install(run,"previous",plan).ok, "Repeated press cannot duplicate equipment")
	run.unequip_item(target,0)
	var old: Array = run.gear_presets.previous
	var saved_role: int = old[0].role
	for tower in run.towers.values():
		if tower.number == digit: tower.illegal = true
	var remapped := GearPlan.preview(run,"previous")
	check(remapped.available == 1 and remapped.fits[0].digit != digit and remapped.fits[0].role == saved_role,"Absent digit falls back to the same route area")
	run.gear_presets.A = [null,{},{"digit":1,"role":1,"ids":["garbage",[]]}]
	check(GearPlan.preview(run,"A").available == 0,"Malformed snapshot ignored")
	run.new_run(2046)
	check(run.gear_presets.is_empty(), "No presets leak to a new run")
	dock.queue_free()
	await frames()
	print("GEAR_PLAN_%s %d checks" % ["FAIL" if failed else "PASS",checks])
	quit(1 if failed else 0)
