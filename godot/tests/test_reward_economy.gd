extends SceneTree
## Reward contract, tested without a UI or any writes to a player's save.
const Run = preload("res://scripts/run.gd")
const Loot = preload("res://scripts/loot.gd")
const Save = preload("res://scripts/run_save.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	test_selected_chests()
	test_payouts()
	test_spin_and_resume()
	print("REWARD_ECONOMY_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func test_selected_chests() -> void:
	var run := Run.new()
	run.new_run(2046,{"achievement_run_id":"reward-check"})
	var rare: int = run._add_chest("rare").id
	var epic: int = run._add_chest("epic").id
	var common: int = run._add_chest("common").id
	run.fragments = 24
	check(run.chest_open_plan().ids == [rare,epic],"Auto-open still quotes affordable chests in collection order")
	var before := run.save_data()
	for ids in [[],[rare,str(rare)],[rare,0],[rare,2.1],[rare,"invalid"],[rare,-1],[rare,9999],[rare,epic,common]]:
		check(not run.open_selected_chests(ids).ok and run.save_data() == before,"Invalid batches never partially spend, grant or draw RNG")
	var result := run.open_selected_chests([str(common),float(rare)])
	check(result.ok and result.opened_ids == [rare,common] and result.rewards.size() == 3,"Custom selection skips an affordable chest and keeps collection order")
	check(result.rarity == "rare" and result.opened_count == 2 and result.spent_fragments == 15,"Batch reports exact spend and highest rarity")
	check(run.fragments == 9 and run.chests.size() == 1 and run.chests[0].id == epic,"Only selected chests spent")
	check(run.achievement_stats.counters.chests_opened == 2 and run.achievement_stats.earned.has("SD_FIRST_CHEST"),"Batch counts real opens")
	run.fragments += 5
	before = run.save_data()
	check(not run.open_selected_chests([epic,rare]).ok and run.save_data() == before,"Repeated stale input cannot open a remaining chest")
	run.phase = "battle"
	check(not run.open_selected_chests([epic]).ok and run.fragments == 14,"Battle cannot open chests")
	run.phase = "loot"
	check(run.open_all_chests().ok and run.fragments == 0 and run.chests.is_empty(),"Saved chests carry into the next opening")

func test_payouts() -> void:
	var expected := {"mixed":40,"pair":30,"coins":16,"bloom":11,"jackpot":3}
	for row in Loot.SLOT_TABLE:
		check(expected.get(row.id) == row.percent,"Published odds match each weighted result")
		expected.erase(row.id)
	check(expected.is_empty() and Loot.SLOT_COST == 10 and Loot.SLOT_LIMIT == 3,"All prizes, cost and limit")
	var seen := {}
	var layouts := {}
	var boosts := {}
	var run := Run.new()
	run.new_run(2046)
	run.phase = "loot"
	run.drain_events()
	var saved := {}
	for i in 512:
		# Independent simulated waves sample the actual purchase path.
		run._slot_wave_id = i+1
		run.slot_history.clear()
		run.credits = 35
		run.fragments = 4
		var count := run.items.size()
		var next_id := run._next_id
		var state := run.rng.state
		var result := run.spin_slots()
		check(result.ok and result.cost == 10 and result.before == 35 and result.after == run.credits and run.credits == 25 + result.credits,"One spin settles one payment including gross payout")
		check(run.fragments == 4 + result.fragments and run.chests.is_empty(),"Fragments are credited directly with no extra chest")
		check(run.rng.state == state and run.drain_events().is_empty(),"No chest/combat RNG draws or early reveal events")
		seen[result.id] = true
		var reels: Array = result.reels
		var symbols := {}
		for symbol in reels: symbols[symbol] = true
		layouts[",".join(reels)] = true
		match result.id:
			"mixed":
				check(symbols.size() == 3 and result.fragments == 2 and result.credits == 0 and result.item.is_empty(),"Three different icons grant two fragments")
			"pair":
				boosts[result.item.kind] = true
				check(symbols.size() == 2 and result.item.type == "consumable" and result.credits == 0 and result.fragments == 0,"A pair grants one boost")
			"coins":
				check(reels == ["credit","credit","credit"] and result.credits == 25 and result.item.is_empty(),"Three coins pay 25 credits, net 15")
			"bloom":
				check(reels == ["bloom","bloom","bloom"] and result.item.type == "attachment" and result.item.rarity == "rare" and result.credits == 0,"Three blooms grant a rare module")
			"jackpot":
				check(reels == ["chest","chest","chest"] and result.item.type == "attachment" and result.item.rarity == "legendary" and result.credits == 25,"Jackpot pays 25 credits and a legendary module")
			_: check(false,"Unexpected payout")
		if result.item.is_empty():
			check(run.items.size() == count and run._next_id == next_id,"Currency does not consume an item ID")
		else:
			check(run.items.size() == count+1 and run.items.back() == result.item and result.item.id == next_id,"Exactly one item assigned the next ID")
			result.item.power = 999
			check(run.items.back().power != 999 and run.slot_history.back().item.power != 999,"Display data cannot change the inventory or receipt")
		if not saved.has(result.id):
			var data: Dictionary = JSON.parse_string(JSON.stringify(run.save_data()))
			check(Save.new()._valid_data(data),"Journal accepts " + result.id)
			saved[result.id] = data
	check(seen.size() == 5 and layouts.size() == 27 and boosts.size() == 4,"Every legal line and every boost can land")
	for entry in [["id","mixed"],["cost",-10],["cost",[]],["credits",999],["credits","25"],["fragments",1],["before",2],["after",1],["reels",["chest","chest"]],["reels",["bloom","bloom","bloom"]],["item",null]]:
		var damaged: Dictionary = saved.jackpot.duplicate(true)
		damaged.state.slot_history[0][entry[0]] = entry[1]
		check(not Save.new()._valid_data(damaged),"Reject forged receipt " + entry[0])
	for entry in [["id",1.1],["power",0],["kind","repair"],["type","consumable"],["rarity","missing"],["rarity",42],["name",null]]:
		var damaged: Dictionary = saved.jackpot.duplicate(true)
		damaged.state.slot_history[0].item[entry[0]] = entry[1]
		check(not Save.new()._valid_data(damaged),"Reject malformed jackpot item " + entry[0])

func test_spin_and_resume() -> void:
	var run := Run.new()
	run.new_run(2046)
	for phase in ["battle","prep","won","lost","solve"]:
		run.phase = phase
		check(not run.spin_slots().ok and run.slot_history.is_empty() and run.credits == 40,"Spins unavailable in " + phase)
	check(not run.set_pinned_kind("overclock").ok and not run.set_pinned_kind("nova").ok,"Boosts and unowned effects cannot be pinned")
	for cell in range(81):
		if run.board[cell] == 0: run.place(cell,run.solution[cell])
	run.advance_phase()
	var first: int = run.towers.keys()[0]
	var fitted: int = run.items[0].id
	run.equip_item(first,fitted)
	var before_launch := run.save_data()
	run.advance_phase()
	for i in range(1200):
		if run.phase != "battle": break
		run.update(0.1)
	check(run.phase == "loot" and run.slot_history.is_empty(),"A real clear offers spins without spare modules")
	check(run.set_pinned_kind("rapid").ok and run.pinned_kind == "rapid","Pin applies to an equipped effect")
	var clear := run.save_data()
	run.credits = 9
	var before := run.save_data()
	check(not run.spin_slots().ok and run.save_data() == before,"Insufficient credits never roll or grant a prize")
	run.credits = 100
	var resumed := Run.new()
	for index in 3:
		var data: Dictionary = JSON.parse_string(JSON.stringify(run.save_data()))
		check(Save.new()._valid_data(data) and resumed.load_data(data) and resumed.pinned_kind == "rapid","Save restores the pin and receipt history")
		check(run.items.size() == resumed.items.size() and run.credits == resumed.credits and resumed.slot_history.size() == index,"Resume never regrants the payout")
		var expected := run.spin_slots()
		var actual := resumed.spin_slots()
		check(expected.ok and actual == expected,"No reroll on resume")
		check(run.towers[first].attachments[0].id == fitted and str(run.rng.state) == clear.rng_state,"Fitted module and run RNG preserved")
	before = run.save_data()
	check(not run.spin_slots().ok and run.save_data() == before,"A fourth spin cannot spend credits or generate loot")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(before))
	check(Save.new()._valid_data(saved) and resumed.load_data(saved) and not resumed.spin_slots().ok,"Loading cannot unlock a fourth spin")
	for value in ["invalid",[{}],saved.state.slot_history + saved.state.slot_history]:
		var damaged := saved.duplicate(true)
		damaged.state.slot_history = value
		check(not run.load_data(damaged) and run.save_data() == before,"Reject malformed history without disturbing current run")
	check(run.next_round().ok and run.pinned_kind == "rapid" and run.slot_history.is_empty(),"Next board keeps the pin and clears the limit")
	check(run.set_pinned_kind("").ok and run.pinned_kind.is_empty(),"Unpin never spends a copy")
	check(resumed.load_data(before_launch) and resumed.slot_history.is_empty(),"Retrying from Prepare resets the limit")
	var old := clear.duplicate(true)
	old.state.swap_wave_id = old.state.slot_wave_id
	old.state.erase("slot_wave_id")
	old.state.swap_receipt = {"source_id":5,"received_id":7,"source":"frost","target":"blast","rarity":"rare","power":1.95}
	check(Save.new()._valid_data(old) and run.load_data(old) and run.items == clear.state.items and run.credits == clear.state.credits and run.slot_history.is_empty(),"0.5.2 trades stay settled without a new charge or prize")
	old.state.swap_receipt.source = null
	check(not run.load_data(old),"Damaged trade receipts still fail validation")
	for key in ["swap_receipt","swap_wave_id","pinned_kind"]: old.state.erase(key)
	check(run.load_data(old) and run.pinned_kind.is_empty() and run.spin_slots().ok,"Pre-redesign saves need no migration")
	run.set_pinned_kind("rapid")
	run.new_run(44)
	check(run.pinned_kind.is_empty() and run.slot_history.is_empty(),"A new run never inherits spins or pins")
