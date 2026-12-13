extends SceneTree
## Reward contract, tested without a UI or any writes to a player's save.
const Run = preload("res://scripts/run.gd")
const Loot = preload("res://scripts/loot.gd")
const Save = preload("res://scripts/run_save.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	test_selected_chests()
	test_offer_rolls()
	test_swap_and_resume()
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

func test_offer_rolls() -> void:
	for kind: String in Loot.ATTACHMENTS:
		var seen := {}
		for seed_value in range(64):
			var source := Loot.fixed_item(7,kind,Loot.RARITIES[seed_value % 5],1.73)
			var offers := Loot.swap_offers(seed_value,source,8)
			check(offers.size() == 2 and offers[0].kind != offers[1].kind,"Offer pair is distinct")
			for offer in offers:
				check(offer.type == "attachment" and offer.kind != kind and offer.rarity == source.rarity and offer.power == source.power,"Different effect, same tier and roll")
				seen[offer.kind] = true
		check(seen.size() == 8,"All other effects can appear")

func test_swap_and_resume() -> void:
	var run := Run.new()
	run.new_run(2046)
	check(not run.lucky_swap_preview().ok and not run.lucky_swap(1,"nova").ok,"Trades are available only between waves")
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
	check(run.phase == "loot" and not run.lucky_swap_preview().ok,"A real clear with no duplicate never offers your only copy")
	check(run.set_pinned_kind("rapid").ok and run.pinned_kind == "rapid","Pin applies to an equipped effect")
	var protected_id := run._id()
	var spare := run._id()
	run.items.append(Loot.fixed_item(protected_id,"rapid","common",1.03))
	run.items.append(Loot.fixed_item(spare,"rapid","rare",1.97))
	run.gear_presets = {"A":[{"digit":2,"role":1,"ids":[protected_id]}],"B":[null,{},{"ids":[[]]}]}
	var before := run.save_data()
	var preview := run.lucky_swap_preview()
	check(preview.ok and not preview.used and preview.source.id == spare and preview.cost == 10,"Saved and fitted copies cannot be spent, even when weaker")
	check(preview == run.lucky_swap_preview() and before == run.save_data(),"Free preview does not change state or RNG")
	var target: String = preview.offers[1].kind
	preview.source.power = 100
	preview.offers[1].power = 100
	check(before == run.save_data(),"A view cannot mutate the source")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(before))
	var resumed := Run.new()
	check(Save.new()._valid_data(saved) and resumed.load_data(saved) and resumed.pinned_kind == "rapid","Save journal and game restore the pin")
	check(resumed.lucky_swap_preview().offers[1].kind == target,"Reload cannot reroll the offers")
	resumed.credits = 9
	before = resumed.save_data()
	check(resumed.lucky_swap_preview().ok and not resumed.lucky_swap(spare,target).ok and before == resumed.save_data(),"Preview remains free when short on credits")
	resumed.credits = 100
	before = resumed.save_data()
	check(not resumed.lucky_swap(fitted,target).ok and not resumed.lucky_swap(spare,"rapid").ok and before == resumed.save_data(),"Invalid source or target cannot spend")
	resumed.gear_presets.previous = [{"ids":[spare]}]
	check(not resumed.lucky_swap_preview().ok and not resumed.lucky_swap(spare,target).ok,"An offer becoming reserved invalidates confirmation")
	resumed.gear_presets.erase("previous")
	var result := resumed.lucky_swap(spare,target)
	check(result.ok and result.item.id != spare and result.item.kind == target and result.item.rarity == "rare" and is_equal_approx(result.item.power,1.97),"Trade creates a fresh ID with the exact offered effect and quality")
	check(resumed.items.size() == before.state.items.size() and resumed._item_index(spare) < 0 and resumed._item_index(protected_id) >= 0,"One replacement, no extra items")
	check(resumed.towers[first].attachments[0].id == fitted and resumed.credits == 90 and str(resumed.rng.state) == before.rng_state,"One payment, fitted copy and run RNG preserved")
	before = resumed.save_data()
	check(not resumed.lucky_swap(spare,target).ok and before == resumed.save_data(),"Double input cannot spend twice")
	saved = JSON.parse_string(JSON.stringify(before))
	check(Save.new()._valid_data(saved) and run.load_data(saved),"Paid receipt reloads via actual journal validation")
	var receipt := run.lucky_swap_preview()
	check(receipt.used and not receipt.ok and receipt.offers.size() == 2 and receipt.received.kind == target and receipt.source.id == spare,"Paid receipt keeps both choices across reload")
	check(not run.lucky_swap(spare,target).ok and run.credits == 90,"Loading cannot unlock a second swap")
	for entry in [["power",0],["received_id",1.25],["target","repair"],["source",null],["rarity","missing"]]:
		var damaged := saved.duplicate(true)
		damaged.state.swap_receipt[entry[0]] = entry[1]
		check(not run.load_data(damaged) and run.lucky_swap_preview().used,"Reject malformed receipt without disturbing current run")
	check(run.next_round().ok and run.pinned_kind == "rapid" and not run.lucky_swap_preview().used,"New round keeps the pin and clears the receipt")
	check(run.set_pinned_kind("").ok and run.pinned_kind.is_empty(),"Unpin never spends a copy")
	check(resumed.load_data(before_launch) and not resumed.lucky_swap_preview().used,"Trial retry or rematch from Prepare resets the limit")
	for key in ["swap_receipt","swap_wave_id","pinned_kind"]: saved.state.erase(key)
	check(run.load_data(saved) and run.pinned_kind.is_empty() and not run.lucky_swap_preview().used,"Pre-redesign saves need no migration")
	run.set_pinned_kind("rapid")
	run.new_run(44)
	check(run.pinned_kind.is_empty() and not run.lucky_swap_preview().used,"A new run cannot inherit a pin or a paid trade")
