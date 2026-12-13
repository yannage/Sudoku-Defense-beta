extends SceneTree
## Check the actual workshop controls with deterministic paid and free actions.
const Run = preload("res://scripts/run.gd")
const Dock = preload("res://scripts/dock.gd")
const Loot = preload("res://scripts/loot.gd")
const Card = preload("res://scripts/item_card.gd")
const Plan = preload("res://scripts/gear_plan.gd")
var run = Run.new()
var dock = Dock.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(success: bool, message: String) -> void:
	checks += 1
	if not success:
		failures += 1
		push_error(message)

func frames(count := 5) -> void:
	for i in count: await process_frame

func action(id: String) -> Button:
	for node in dock._shell.find_children("*","Button",true,false):
		if node.get_meta("focus_id","") == id: return node
	return null

func detail() -> Label:
	return dock._shell.find_child("SocketDetail",true,false)

func exercise() -> void:
	root.size = Vector2i(1280,800)
	run.new_run(2046,{"mode":"campaign","puzzle_difficulty":"medium","combat_difficulty":"hard"})
	for cell in 81:
		if not run.board[cell]: run.place(cell,run.solution[cell])
	var cell := -1
	for candidate in run.towers:
		if Plan.coverage(run,candidate,2.4).tiles > 1.0:
			cell = candidate
			break
	if cell < 0:
		push_error("No eligible sample tower")
		quit(1)
		return
	var number: int = run.towers[cell].number
	run.items.clear()
	for kind in ["electric","power","rapid","frost","venom","blast","gravity","range","nova"]:
		run.items.append(Loot.make_item(run.rng,"uncommon",1,run._id(),kind,true))
	for i in 2: run.equip_item(cell,run.items[0].id)
	run.credits = 2000
	root.add_child(dock)
	dock.setup(run)
	dock.set_controller_mode(true)
	dock.changed.connect(func(_result): dock.refresh())
	dock.open_controller_workshop(cell)
	await frames()
	check(dock.find_child("RouteCoverage",true,false) == null,"Solve keeps the path hidden")
	dock.close_panel()
	run.advance_phase()
	run.update(1)
	run.drain_events()
	var snapshot: Dictionary = run.save_data()
	dock.open_controller_workshop(cell)
	await frames()
	var area: Rect2 = dock._scroll.get_global_rect()
	check(dock._scroll.scroll_vertical == 0,"First focus keeps the tower name, position and control hints in view")
	check(root.gui_get_focus_owner() == action("slot:2"),"First empty slot is selected")
	check(dock.find_child("RouteCoverage",true,false) != null,"Prepare shows route coverage")
	for id in ["upgrade:tower","slot:0","slot:1","slot:2","slot:3","slot:4","gear:quick","target:first","target:strongest","target:nearest"]:
		var button := action(id)
		check(is_instance_valid(button) and area.encloses(button.get_global_rect()),"Fully visible on Deck at opening: "+id)
	var upgrade := action("upgrade:tower")
	var before: float = run.tower_stats(cell).damage
	var after: float = run.tower_stats(cell,1).damage
	var price: int = run.upgrade_cost(cell)
	check(upgrade.text.contains("%d credits" % price) and upgrade.text.contains("%.1f → %.1f" % [before,after]) and upgrade.text.contains("This board"),"The board-only action quotes the actual damage and credit price")
	check(action("gear:quick").text.contains("Quick Fit") and action("gear:quick").text.contains("→"),"Free fitting is distinct from the credit upgrade and previews the change")
	dock.navigate_focus(Vector2i.LEFT)
	await frames()
	check(detail().text.contains(Card.effect_name(run.towers[cell].attachments[1])) and detail().text.contains(Card._short_stat(run.towers[cell].attachments[1])),"D-pad focus names the installed effect and its magnitude")
	var size_before := detail().size
	action("slot:0").mouse_entered.emit()
	await frames()
	check(detail().text.contains(Card.effect_name(run.towers[cell].attachments[0])),"Hover follows the highlighted socket")
	check(detail().size == size_before,"Reading a different effect does not move controls")
	action("slot:0").mouse_exited.emit()
	check(detail().text.contains(Card.effect_name(run.towers[cell].attachments[1])),"Ending hover restores the controller's exact item")
	check(run.save_data() == snapshot,"Inspection never spends money or changes equipment")
	dock.navigate_focus(Vector2i.UP)
	await frames()
	check(root.gui_get_focus_owner() == upgrade,"One step reaches the board-only upgrade")
	upgrade.pressed.emit()
	await frames()
	check(run.credits == 2000-price and is_equal_approx(run.tower_stats(cell).damage,after),"One activation matches the price and damage preview")
	check(root.gui_get_focus_owner() == action("upgrade:tower"),"Upgrading keeps the next price focused")
	dock.navigate_focus(Vector2i.DOWN)
	dock.navigate_focus(Vector2i.DOWN)
	await frames()
	check(root.gui_get_focus_owner() == action("gear:quick"),"Quick Fit is one step below the sockets")
	action("gear:quick").pressed.emit()
	await frames()
	check(run.towers[cell].attachments.size() == 3 and run.credits == 2000-price,"Quick Fit attaches just one owned module for free")
	check(root.gui_get_focus_owner() == action("slot:3"),"After the free fit, the next empty slot is selected")
	var family := action("upgrade:family")
	check(family.text.contains("Upgrade all %ds" % number) and family.text.contains("%d credits" % run.family_upgrade_cost(number)),"Digit-wide upgrade is separate and quotes its own price")
	run.credits = 0
	dock.refresh()
	await frames()
	check(action("upgrade:tower").disabled and action("upgrade:family").disabled and not action("gear:quick").disabled,"Paid actions are unavailable at zero credits while Quick Fit still works")
	run.credits = 1000
	run.items.clear()
	run.towers[cell].attachments.clear()
	for i in 3:
		run.items.append(Loot.make_item(run.rng,"legendary",10,run._id(),"frost",true))
	for i in 2: run.equip_item(cell,run.items[0].id)
	dock.refresh()
	await frames()
	check(action("gear:quick") == null,"An extra Frost module would do nothing at the slow cap")
	run.items.append(Loot.make_item(run.rng,"common",1,run._id(),"rapid",true))
	dock.refresh()
	await frames()
	check(action("gear:quick").text.contains(Card.effect_name(run.items[1])),"Useful modules outrank redundant high-rarity suggestions")
	run.phase = "loot"
	dock.refresh()
	await frames()
	check(action("upgrade:tower") == null and not action("upgrade:family").disabled,"No purchase of disappearing tower levels after combat")
	dock.queue_free()
	await frames()
	print("TOWER_WORKSHOP_%s %d checks / %d failures" % ["PASS" if not failures else "FAIL",checks,failures])
	quit(1 if failures else 0)
