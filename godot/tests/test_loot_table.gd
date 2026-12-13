extends SceneTree
const Run = preload("res://scripts/run.gd")
const Table = preload("res://scripts/loot_table.gd")
const Dock = preload("res://scripts/dock.gd")
var checks := 0
var failures := 0
var table
var game
var signals_seen := 0
var gear_signals := 0
var earned_items: Array = []

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count := 3) -> void:
	for i in range(count): await process_frame

func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path := "res://build/render-checks"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	image.save_png(path.path_join(name+".png"))

func exercise() -> void:
	root.size = Vector2i(1100,650)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if "--canvas-graphics" in OS.get_cmdline_user_args(): root.disable_3d = true
	game = Run.new()
	game.new_run(54321)
	game.phase = "loot"
	game.fragments = 100
	game.credits = 100
	for rarity in ["common","uncommon","rare","epic","legendary","rare","common"]: game._add_chest(rarity)
	table = Table.new()
	root.add_child(table)
	table.position = Vector2(20,20)
	table.size = Vector2(1060,610)
	table.setup(game,true)
	table.changed.connect(func(_result): signals_seen += 1; table.refresh())
	table.gear_requested.connect(func(items): gear_signals += 1; earned_items = items)
	await frames(5)
	check(table._cards.size()==6,"Loot table pages its chest previews rather than rendering an unbounded inventory")
	check(table._next != null and not table._next.disabled,"More than six chests expose a next-page control")
	check(table.preferred_focus()!=null,"Controller can reach an available chest")
	await screenshot("loot-table-deck")
	var legendary: Dictionary = game.chests[4].duplicate()
	var before: int = game.items.size()
	var fragments: int = game.fragments
	table.open_chest(legendary.id)
	check(table.opening,"Opening starts an animation before the reward view")
	check(game.fragments==fragments-int(legendary.cost),"Opening spends the advertised fragments once")
	check(game.items.size()==before+3,"Legendary chest grants all three items atomically")
	check(table.reward.rewards.size()==3,"Persistent reveal remembers every granted reward")
	for i in range(5): table.open_chest(legendary.id)
	check(signals_seen==1 and game.items.size()==before+3,"Repeated chest taps during animation do not emit or grant again")
	table.hide()
	table.refresh()
	await create_timer(0.22).timeout
	check(not table.opening and table._reward_cards.size()==3,"Closing or refreshing cannot discard an opening's rewards")
	table.show()
	await frames()
	check(table._hero._opened,"Completed reward view shows the hinged-open chest pose")
	check(table.preferred_focus()==table._equip,"Reward view has a deliberate controller focus target")
	for card in table._reward_cards:
		check(Rect2(Vector2.ZERO,table.size).encloses(card.get_rect()),"Every reward card fits inside the reveal screen")
	await screenshot("loot-reveal-deck")
	root.size = Vector2i(680,1050)
	table.size = Vector2(640,1010)
	await frames(5)
	for card in table._reward_cards:
		check(Rect2(Vector2.ZERO,table.size).encloses(card.get_rect()),"Every reward is visible in the portrait reveal")
	await screenshot("loot-reveal-portrait")
	root.size = Vector2i(1100,400)
	table.size = Vector2(1060,352)
	await frames(5)
	for card in table._reward_cards:
		check(card.get_rect().end.y <= table._footer.position.y,"All rewards fit above the actions in a short landscape window")
	await screenshot("loot-reveal-short")
	table.open_chest(game.chests[0].id)
	check(game.items.size()==before+3,"Unacknowledged rewards block opening another chest")
	var earned_ids: Array = table.reward.rewards.map(func(item): return item.id)
	table._equip.pressed.emit()
	check(gear_signals==1 and earned_items.map(func(item): return item.id)==earned_ids,"Equip new gear hands every earned item identity to the inventory")
	check(table.reward.is_empty(),"Equip new gear acknowledges the completed reveal")
	table._request_new_gear()
	check(gear_signals==1,"Repeated equipment handoff cannot reopen stale loot")
	await frames(5)
	check(table._cards.size()==3,"Short landscape uses three generous chest previews per page")
	for card in table._cards:
		check(card.get_rect().end.y <= table._previous.position.y,"Short landscape previews do not overlap paging controls")
	await screenshot("loot-table-short")
	root.size = Vector2i(680,1050)
	table.size = Vector2(640,1010)
	await frames(5)
	check(table.reward.is_empty() and table._cards.size()==6,"Acknowledging rewards returns to the remaining chest table")
	check(game.items.size()==before+3,"Acknowledging does not grant items a second time")
	game.fragments = 0
	table.refresh()
	var remaining: int = game.chests.size()
	var locked: int = game.chests[0].id
	table.open_chest(locked)
	check(game.chests.size()==remaining and game.fragments==0,"Insufficient fragments leave chest and balance unchanged")
	check(not table.opening and table.reward.is_empty(),"Failed opening cannot leave a reveal locked")
	check(table._cards[0].disabled,"Unaffordable chest is visibly locked")
	game.fragments = 100
	game.phase = "battle"
	table.refresh()
	table.open_chest(locked)
	check(game.chests.size()==remaining,"Battle phase cannot open a chest through the presentation")
	game.phase = "prep"
	table.set_reduced_motion(false)
	table.refresh()
	table.open_chest(locked)
	table.reset_for_run()
	await create_timer(0.85).timeout
	check(not table.opening and table.reward.is_empty(),"Reset invalidates an in-flight reveal callback")
	check(not is_instance_valid(table._equip),"Old run's reveal never reappears after reset")
	await test_affordability_and_handoff()
	table.queue_free()
	await frames()
	await test_last_chest_focus()
	print("LOOT_TABLE_CHECKS: %d assertions, %d failures" % [checks,failures])
	print("LOOT_TABLE_PASS" if failures==0 else "LOOT_TABLE_FAIL")
	quit(1 if failures else 0)

func check_actions() -> void:
	var bounds := Rect2(Vector2.ZERO,table.size)
	var clickable: Array[Button] = []
	for control in table._view.get_children():
		if not control.visible: continue
		check(bounds.grow(1).encloses(control.get_rect()),"Within %s · %s / %s" % [bounds.size,control.text if control is Label else control.get_meta("focus_id",control.name),control.get_rect()])
		if control is Button:
			for other in clickable:
				check(not control.get_rect().intersects(other.get_rect()),"Separate hit targets at %s · %s / %s" % [bounds.size,control.get_meta("focus_id"),other.get_meta("focus_id")])
			clickable.append(control)
	for card in table._cards + table._reward_cards:
		var previous: Label
		for line in card.find_children("*","Label",true,false):
			check(card.get_global_rect().grow(1).encloses(line.get_global_rect()),"Card fits '%s' at %s" % [line.text,bounds.size])
			if is_instance_valid(previous):
				check(not line.get_global_rect().intersects(previous.get_global_rect()),"Card lines separate '%s' and '%s' at %s" % [line.text,previous.text,bounds.size])
			previous = line

func test_affordability_and_handoff() -> void:
	root.size = Vector2i(1280,800)
	game.phase = "loot"
	game.chests.clear()
	game.credits = 120
	game.fragments = 10
	table.set_reduced_motion(true)
	for rarity in ["legendary","common","common","rare","epic","uncommon","common"]: game._add_chest(rarity)
	table.size = Vector2(1216,540)
	table.reset_for_run()
	await frames()
	check(table._cards[0].disabled and not table._cards[1].disabled,"Locked legendary chest does not block cheaper choices")
	check(table.preferred_focus()==table._open_all,"Opening available chests comes before buying")
	check("2 of 7" in table._open_all.text and "10 fragments" in table._open_all.text and "5 stay sealed" in table._footer.text,"Partial opening shows count, price and remainder")
	check("30 credits" in table._buy.text and "5 fragments" in table._buy_note.text,"Buying shows both steps without a tooltip")
	for dimensions in [Vector2(1216,540),Vector2(1060,352),Vector2(680,352),Vector2(370,655),Vector2(640,1010)]:
		table.size = dimensions
		await frames(4)
		check_actions()
	var won: int = int(game.chests.back().id)
	table.focus_chest(won)
	await frames()
	check(table._page==1 and root.gui_get_focus_owner()==table._cards[0],"Spin shortcut finds the actual new chest across pages")
	check(game.credits==120 and game.fragments==10 and game.chests.size()==7,"Chest shortcut only inspects the prize")
	table._buy.pressed.emit()
	await frames()
	check(game.credits==90 and game.fragments==10 and game.chests.size()==8,"Buy spends only credits and leaves a sealed chest")
	check(root.gui_get_focus_owner()==table._cards[1],"Buying lands on the new chest and releases the purchase action")
	table._cards[1].pressed.emit()
	await create_timer(0.2).timeout
	check("5 fragments spent" in table._subtitle.text and "7 still sealed" in table._subtitle.text,"Individual receipt records actual spend and remaining count")
	table.dismiss_reward()
	game.fragments = 0
	table.focus_chest(won)
	await frames()
	check("5 more fragments" in table._subtitle.text and table.preferred_focus()!=table._buy,"Locked prize explains the shortfall without prompting another purchase")
	game.phase = "prep"
	game.fragments = 200
	table.refresh()
	check(not is_instance_valid(table._buy),"Purchases disappear outside the reward phase")
	table.open_all_chests()
	await create_timer(0.20).timeout
	for dimensions in [Vector2(1216,540),Vector2(1060,352),Vector2(680,352),Vector2(370,655),Vector2(640,1010)]:
		table.size = dimensions
		await frames(4)
		check_actions()
	table.dismiss_reward()
	var boost: Dictionary = Table.Loot.make_item(game.rng,"common",1,game._id(),"overcharge")
	game.items.append(boost)
	table.present_rewards({"ok":true,"rewards":[boost],"spent_fragments":5})
	await frames()
	check("boost" in table._equip.text and "once" in table._footer.text,"A single-use reward is identified as a boost instead of a fitted module")
	table._equip.pressed.emit()
	check(earned_items.size()==1 and earned_items[0].id==boost.id and game._item_index(boost.id)>=0,"Inspecting a boost never consumes it")

func test_last_chest_focus() -> void:
	# The shell also rebuilds on currency changes, so use the real dock.
	root.size = Vector2i(1280,800)
	game = Run.new()
	game.new_run(9402)
	game.phase = "loot"
	game.chests.clear()
	game.fragments = 5
	game.credits = 120
	game._add_chest("common")
	var dock := Dock.new()
	root.add_child(dock)
	dock.setup(game)
	dock.set_layout(Vector2(root.size),false,600)
	dock.set_controller_mode(true)
	dock.set_reduced_motion(true)
	dock.changed.connect(func(_result): dock.refresh())
	dock.open_panel("loot")
	await frames(5)
	table = dock._loot_table
	check(root.gui_get_focus_owner()==table._open_all,"Controller starts on the affordable opening action")
	table._open_all.pressed.emit()
	await create_timer(0.20).timeout
	await frames()
	check(root.gui_get_focus_owner()==table._equip,"Controller reaches new items when the last chest opens")
	check(dock.controller_back(),"Back acknowledges the reveal without leaving the table")
	await frames()
	var after: Control = root.gui_get_focus_owner()
	check(is_instance_valid(after) and after.get_meta("focus_id","")=="close","No unopened chests returns focus to Close")
	check(game.credits==120 and game.chests.is_empty(),"Returning to the table never purchases a chest")
	dock.navigate_focus(Vector2i.DOWN)
	await frames()
	check(root.gui_get_focus_owner()==table._buy,"An intentional navigation still reaches the shop")
	table._buy.pressed.emit()
	await frames(6)
	after = root.gui_get_focus_owner()
	check(is_instance_valid(after) and after.get_meta("focus_id","")=="close","Buying with no fragments leaves focus on Close")
	check(game.chests.size()==1 and game.fragments==0 and game.credits==90,"Buying once leaves one sealed chest and deducts only credits")
	dock.queue_free()
	await frames()
