extends SceneTree

const Run = preload("res://scripts/run.gd")
const History = preload("res://scripts/tray_history.gd")
const Facts = preload("res://scripts/achievement_facts.gd")
const Loot = preload("res://scripts/loot.gd")
var history = History.new()
var run = Run.new()
var checks := 0
var failed := false
var a: int
var b: int

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error(message)

func prepare() -> void:
	history.clear()
	run.new_run(2046, {"achievement_run_id":"tray-test"})
	for cell in range(81):
		if run.board[cell] == 0:
			run.place(cell, run.solution[cell])
			if run.towers.size() == 2: break
	a = run.recent_moves[0]
	b = run.recent_moves[1]
	run.advance_phase()
	run.credits = 500
	for kind in ["rapid","power"]:
		run.items.append(Loot.make_item(run.rng, "common", 1, run._id(), kind))

func fit(cell: int, id: int) -> bool:
	return history.edit(run,cell,"equip_item",[cell,str(id)]).ok

func stale(why: String) -> void:
	var now: Dictionary = run.save_data()
	check(not history.can_undo(run) and not history.undo(run).ok and run.save_data() == now, "Refuse stale undo after " + why)

func _initialize() -> void:
	prepare()
	var before: Dictionary = run.save_data()
	var first: Dictionary = run.items[2]
	check(fit(a, first.id), "Fit a module from the middle of the bag")
	check(fit(a, run.items[1].id), "Fit a second module")
	check(history.edit(run,b,"upgrade_tower",[b]).ok, "Buy a level on a different tower")
	check(history.edit(run,a,"unequip_item",[a,0]).ok, "Return the first of two modules")
	check(not fit(a,999999), "Rejected command leaves history intact")
	check(history.undo(run).cell == a and is_same(first,run.towers[a].attachments[0]), "Return undo restores exact socket and object")
	check(history.undo(run).cell == b and run.credits == 500 and run.towers[b].level == 1, "Cross-tower undo refunds exactly once")
	check(history.undo(run).ok and history.undo(run).ok, "Undo both fits")
	check(run.save_data() == before and is_same(first,run.items[2]), "Full reversal restores order, facts and saved state")
	check(not history.undo(run).ok, "Empty undo never duplicates anything")
	for i in range(4):
		check(history.edit(run,b,"upgrade_tower",[b]).ok, "Level purchase")
	check(run.achievement_stats.earned.has("SD_TOWER_FIVE"), "Level five recorded")
	for i in range(4): check(history.undo(run).ok, "Level undo")
	check(run.save_data() == before, "Undo rolls back newly earned run facts")
	for index in [5,4,2,1,0]:
		check(fit(a,run.items[index].id), "Fit to full")
	check(run.achievement_stats.earned.has("SD_FIVE_SOCKETS") and run.achievement_stats.earned.has("SD_STACK_MODULES"), "Module feats recorded")
	for i in range(5): check(history.undo(run).ok, "Fit undo")
	check(run.save_data() == before, "No achievement farming by undo")
	check(fit(a,first.id), "Equip before unrelated progress")
	Facts.count(run.achievement_stats,"kills")
	Facts.earn(run.achievement_stats,"SD_FIRST_CHEST")
	check(history.undo(run).ok and run.achievement_stats.counters.kills == 1 and run.achievement_stats.earned.has("SD_FIRST_CHEST"), "Unrelated gains survive")
	prepare()
	fit(a,run.items[0].id)
	run.move_attachment(a,0,b)
	stale("module moved")
	prepare()
	fit(a,run.items[0].id)
	run.items.reverse()
	stale("bag reordered")
	prepare()
	fit(a,run.items[0].id)
	run.towers[a] = run.towers[a].duplicate(true)
	stale("tower replaced")
	prepare()
	history.edit(run,b,"upgrade_tower",[b])
	run.credits += 1
	stale("currency changed")
	prepare()
	fit(a,run.items[0].id)
	run.advance_phase()
	stale("wave launched")
	check(fit(b,run.items[0].id), "Battle edit")
	run.update(0.05)
	stale("combat resumed")
	prepare()
	fit(a,run.items[0].id)
	run.round_no += 1
	stale("round changed")
	prepare()
	fit(a,run.items[0].id)
	check(not history.can_undo(Run.new()), "Other run cannot reuse history")
	history.clear()
	check(not history.can_undo(run), "Closing the tray discards history")
	check(not history.edit(run,b,"upgrade_tower",[a]).ok and not history.edit(run,a,"advance_phase",[]).ok, "Reject mismatched target and unsupported methods")
	print("TRAY_HISTORY_%s %d checks" % ["FAIL" if failed else "PASS", checks])
	quit(1 if failed else 0)
