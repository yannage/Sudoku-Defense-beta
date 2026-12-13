extends "res://tests/test_controller_upgrades.gd"
## Actual controller events through the same SceneTree as the campaign.
const Preview = preload("res://scripts/module_preview.gd")

func exercise() -> void:
	root.size = Vector2i(1280,800)
	group = "One-press upgrade"
	await fixture([40,41],0)
	var credits: int = scene.run.credits
	var cost: int = scene.run.upgrade_cost(40)
	var level: int = scene.run.towers[40].level
	var family: Array = scene.run.family_levels.duplicate()
	scene.selected_cell = -1
	scene.dock.set_selected(-1)
	await press(JOY_BUTTON_A)
	check(scene.dock.tray_active() and scene.selected_cell == 40,"First A from the unselected board opens Quick Tray on the first tower")
	await press(JOY_BUTTON_Y,32)
	check(scene.dock.tray_active() and scene.run.phase == "prep","Quick Tray blocks launch while upgrading")
	check(scene.run.credits == credits - cost and scene.run.towers[40].level == level+1,"Hold Y in Quick Tray upgrades exactly once")
	await press(JOY_BUTTON_X)
	check(scene.run.credits == credits and scene.run.towers[40].level == level,"X undoes the purchase before entering Details")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(scene.dock.controller_context_active() and focused_id() == "slot:0","Details targets the first free socket")
	focused_visible("socket")
	await press(JOY_BUTTON_Y,32)
	check(scene.run.credits == credits - cost and scene.run.towers[40].level == level+1,"Hold Y upgrades exactly once")
	check(scene.run.towers[41].level == level and scene.run.family_levels == family,"No other tower or family changed")
	check(scene.run.phase == "prep" and focused_id() == "slot:0","No launch or focus jump")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(scene.selected_cell == 41,"Bumpers work without spare modules")
	scene.run.credits = 0
	scene.dock.refresh()
	await frames()
	await press(JOY_BUTTON_Y)
	check(scene.run.phase == "prep" and scene.run.credits == 0 and scene.run.towers[41].level == level,"Unaffordable Y is harmless")

	group = "Compare and swap"
	await fixture([40,41],3)
	var old := add_item("frost")
	check(scene.run.equip_item(40,old.id).ok,"Fitted a frost module")
	var ids := all_module_ids()
	credits = scene.run.credits
	await enter_socket(1)
	await press(JOY_BUTTON_DPAD_LEFT)
	await press(JOY_BUTTON_A)
	check(focused_id() == "upgrade:back","Inspecting an occupied socket defaults to keeping the item")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(focused_id().begins_with("item:"),"Down goes to a replacement module")
	var chosen := focused_id().trim_prefix("item:")
	var comparison: Label = scene.dock._comparison
	check(comparison.text.contains("→") and comparison.text.contains("Slow"),"Comparison displays both lost and gained effects")
	check(not scene.dock._scroll.is_ancestor_of(comparison) and root.get_visible_rect().encloses(comparison.get_global_rect()),"Comparison stays pinned and visible")
	await press(JOY_BUTTON_Y)
	check(scene.run.credits == credits and scene.run.towers[40].attachments[0].id == old.id and scene.run.phase == "prep","No accidental spend or launch in picker")
	await press(JOY_BUTTON_A)
	check(str(scene.run.towers[40].attachments[0].id) == chosen and inventory_ids().has(str(old.id)),"A swaps modules, returning the original")
	check(focused_id() == "slot:0" and all_module_ids() == ids and scene.run.credits == credits,"Same socket, all gear, no credits spent")
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(focused_id() == "upgrade:remove","Explicit Remove is reachable")
	# External replacement leaves the same item count but invalidates the picker.
	scene.run.swap_attachment(40,0,old.id)
	await press(JOY_BUTTON_A)
	check(scene.run.towers[40].attachments.size() == 1 and scene.run.towers[40].attachments[0].id == old.id,"Stale Remove cannot affect another item")
	check(all_module_ids() == ids,"Stale chooser cannot lose an item")
	await press(JOY_BUTTON_B)

	group = "Every module"
	for kind: String in Loot.ATTACHMENTS:
		var incoming := add_item(kind)
		var prior: String = JSON.stringify(scene.run.save_data())
		var lines := Preview.compare(scene.run,40,0,incoming)
		check(lines.size() == (1 if kind == old.kind else 2), "Shows all changes for " + kind)
		check(prior == JSON.stringify(scene.run.save_data()),"Preview never touches inventory or RNG for " + kind)
		for line in lines:
			var pixels: float = ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
			check(pixels <= 284, "Comparison fits side panel: "+line)
	scene.run.phase = "solve"
	var radius := Preview.compare(scene.run,40,0,add_item("range"))[0]
	check(radius.contains("Range") and not radius.contains("Path"),"Solve never reveals the route")
	scene.queue_free()
	await frames(3)
	print("WORKSHOP_FLOW_%s %d checks / %d failures" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
