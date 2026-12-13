class_name DefenseLootTable
extends Control
## The loot screen is a persistent scene, not a list rebuilt after every click.
## Economy commits once at the start; the opening/reveal is presentation only.
signal changed(result: Dictionary)
signal gear_requested(items: Array)

const ChestStage = preload("res://scripts/chest_stage.gd")
const CanvasChestStage = preload("res://scripts/chest_canvas.gd")
const RenderProfile = preload("res://scripts/render_profile.gd")
const Loot = preload("res://scripts/loot.gd")
const Icon = preload("res://scripts/voxel_icon.gd")
const ItemCard = preload("res://scripts/item_card.gd")
const PAGE_SIZE := 6
const TEXT := Color("edf7ef")
const MUTED := Color("9cb5bc")
const MINT := Color("83e7c1")
const FRAGMENT := Color("c5b4ff")
const CREDIT := Color("ffc184")

var run
var reduced_motion := false
var controller_mode := false
var fallback_focus: Control
var reward: Dictionary = {}
var opening := false
var _page := 0
var _clock := 0.0
var _reveal_pop := 0.0
var _generation := 0
var _view: Control
var _title: Label
var _subtitle: Label
var _empty: Label
var _footer: Label
var _message := ""
var _cards: Array[Button] = []
var _stages: Array[Control] = []
var _reward_cards: Array[Control] = []
var _hero: Control
var _continue: Button
var _equip: Button
var _previous: Button
var _next: Button
var _buy: Button
var _buy_note: Label
var _open_all: Button
var _page_label: Label
var _reward_page := 0
var _reward_previous: Button
var _reward_next: Button
var _reward_page_label: Label
var _opening_stage: Control
var _opening_id := ""
var _sequence: Tween
var _focused_id := ""
var _shown_page_size := PAGE_SIZE
var _capacity_refresh_pending := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0,352)
	resized.connect(_layout)
	visibility_changed.connect(_visibility_changed)
	if run != null: refresh()

func setup(game_run, reduce_motion: bool = false) -> void:
	run = game_run
	reduced_motion = reduce_motion
	if is_inside_tree(): refresh()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	for stage in _stages:
		if is_instance_valid(stage): stage.set_reduced_motion(value)
	if is_instance_valid(_hero): _hero.set_reduced_motion(value)
	queue_redraw()

func reset_for_run() -> void:
	_generation += 1
	if is_instance_valid(_sequence): _sequence.kill()
	opening = false
	reward.clear()
	_opening_id = ""
	_opening_stage = null
	_page = 0
	_reward_page = 0
	_message = ""
	refresh()

func _visibility_changed() -> void:
	if not is_visible_in_tree(): _message = ""
	# Native previews update only while this screen is visible.
	for stage in _stages:
		if is_instance_valid(stage) and stage.has_method("set_preview_active"):
			stage.set_preview_active(is_visible_in_tree())
	if is_instance_valid(_hero) and _hero.has_method("set_preview_active"):
		_hero.set_preview_active(is_visible_in_tree())

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	queue_redraw()

func refresh() -> void:
	if run == null or not is_inside_tree(): return
	# A parent HUD refresh after spending fragments must not replace the chest
	# being opened or clear its rewards. Resize is handled without rebuilding.
	if opening or not reward.is_empty():
		_layout()
		return
	var owner: Control = get_viewport().gui_get_focus_owner()
	_focused_id = str(owner.get_meta("focus_id", "")) if is_instance_valid(owner) and is_ancestor_of(owner) else ""
	_clear_view()
	_title = _label("Sealed chests",24,TEXT)
	_subtitle = _label("Use fragments to find tower modules and single-use boosts.",15,MUTED)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.clip_text = true
	_footer = _label("Defeat enemies to collect fragments.",13,MUTED)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view.add_child(_title)
	_view.add_child(_subtitle)
	_view.add_child(_footer)
	var count: int = run.chests.size()
	var plan: Dictionary = run.chest_open_plan()
	_shown_page_size = _page_capacity()
	var pages: int = maxi(1,ceili(float(count)/_shown_page_size))
	_page = clampi(_page,0,pages-1)
	for index in range(_page*_shown_page_size,mini(count,(_page+1)*_shown_page_size)):
		_add_chest(run.chests[index], int(plan.remaining_count) > 0 and run.chests[index].id in plan.ids)
	if count == 0:
		var stage: Control = _make_stage("common")
		stage.modulate = Color(0.70,0.80,0.85,0.72)
		_view.add_child(stage)
		stage.custom_minimum_size = Vector2.ZERO
		_hero = stage
		_empty = _label("No sealed chests.\nEnemies and waves drop more.",17,MUTED)
		_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_view.add_child(_empty)
	if pages > 1:
		_previous = _button("‹ Previous",func(): _page -= 1; refresh(); _focus_after_page(),"loot:previous")
		_previous.disabled = _page == 0
		_next = _button("Next ›",func(): _page += 1; refresh(); _focus_after_page(),"loot:next")
		_next.disabled = _page >= pages-1
		_page_label = _label("%d / %d" % [_page+1,pages],12,MUTED)
		_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_view.add_child(_previous)
		_view.add_child(_next)
		_view.add_child(_page_label)
	if str(run.phase) == "loot":
		var price: int = run.chest_price("common")
		_buy = _button("Buy sealed chest  ·  %d credits" % price,_buy_chest,"buy:chest",CREDIT)
		_buy.disabled = int(run.credits) < price
		_buy_note = _label("Common chest  ·  %d fragments to open" % Loot.FRAGMENT_COSTS[0],13,CREDIT)
		_buy_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_buy.tooltip_text = _buy_note.text
		_view.add_child(_buy)
		_view.add_child(_buy_note)
	if count > 0:
		var ready: int = int(plan.count)
		var left: int = int(plan.remaining_count)
		var action := "Open all %d" % ready if left == 0 else "Open %d of %d" % [ready,count]
		if count == 1: action = "Open chest"
		action += "  ·  %d fragments" % int(plan.cost)
		if ready == 0:
			var cheapest: int = int(run.chests[0].cost)
			for chest in run.chests: cheapest = mini(int(chest.cost),cheapest)
			var missing := cheapest - int(run.fragments)
			action = "Need %d more fragment%s" % [missing,"s" if missing != 1 else ""]
		elif left > 0:
			_footer.text = "%d stay sealed. Enemies drop fragments." % left if left > 1 else "1 stays sealed. Enemies drop fragments."
		if str(run.phase) not in ["solve","prep","loot","won"]:
			action = "Open after battle"
		_open_all = _button(action,open_all_chests,"loot:open_all",FRAGMENT)
		_open_all.disabled = ready == 0
		_open_all.tooltip_text = "Open affordable chests in collected order. Choose an individual chest above to open it separately."
		_view.add_child(_open_all)
		if ready > 0: _accent_button(_open_all,FRAGMENT)
	if not _message.is_empty(): _subtitle.text = _message
	if str(run.phase) not in ["solve","prep","loot","won"]:
		_subtitle.text = "Finish the wave to open chests with fragments."
	_layout()
	if not reduced_motion:
		for i in range(_cards.size()):
			var card: Control = _cards[i]
			card.pivot_offset = card.size*0.5
			card.scale = Vector2.ONE*0.92
			card.modulate.a = 0.0
			var arrival := card.create_tween().set_parallel(true)
			arrival.tween_property(card,"scale",Vector2.ONE,0.30).set_delay(i*0.035).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			arrival.tween_property(card,"modulate:a",1.0,0.18).set_delay(i*0.035)
	_restore_focus.call_deferred()

func _clear_view() -> void:
	if is_instance_valid(_view):
		remove_child(_view)
		_view.queue_free()
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_cards.clear()
	_stages.clear()
	_reward_cards.clear()
	_hero = null
	_empty = null
	_continue = null
	_equip = null
	_previous = null
	_next = null
	_buy = null
	_buy_note = null
	_open_all = null
	_page_label = null
	_reward_previous = null
	_reward_next = null
	_reward_page_label = null
	_footer = null

func _make_stage(rarity: String) -> Control:
	var stage: Control = CanvasChestStage.new() if RenderProfile.uses_canvas() else ChestStage.new()
	stage.set_rarity(rarity)
	stage.set_reduced_motion(reduced_motion)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return stage

func _add_chest(data: Dictionary, included: bool) -> void:
	var rarity: String = str(data.get("rarity","common"))
	var tint: Color = Loot.rarity_color(rarity)
	var id: String = str(data.id)
	var cost: int = int(data.get("cost",5))
	var unlocked: bool = int(run.fragments) >= cost
	var allowed: bool = str(run.phase) in ["solve","prep","loot","won"]
	var button: Button = _button("",func(): open_chest(id),"chest:"+id,tint)
	button.tooltip_text = "%s chest · %d fragments · %d item%s" % [rarity.capitalize(),cost,_reward_count(rarity),"s" if _reward_count(rarity)>1 else ""]
	button.set_meta("chest_id",id)
	button.disabled = not unlocked or not allowed
	_view.add_child(button)
	_cards.append(button)
	var stage: Control = _make_stage(rarity)
	button.add_child(stage)
	stage.custom_minimum_size = Vector2.ZERO
	stage.set_meta("chest_stage",true)
	stage.modulate.a = 1.0 if unlocked else 0.55
	_stages.append(stage)
	var rarity_label: Label = _label(rarity.to_upper(),13,tint)
	rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity_label.set_meta("part","rarity")
	button.add_child(rarity_label)
	var action: Label = _label("Open  ·  %d fragments" % cost if unlocked else "%d / %d fragments" % [int(run.fragments),cost],15,FRAGMENT if unlocked else MUTED)
	if not allowed: action.text = "After battle"
	action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action.set_meta("part","action")
	button.add_child(action)
	var count: Label = _label("%d ITEM%s INSIDE" % [_reward_count(rarity),"S" if _reward_count(rarity)>1 else ""],10,Color(tint,0.7))
	if included:
		count.text = "%d ITEM%s  ·  IN BATCH" % [_reward_count(rarity),"S" if _reward_count(rarity)>1 else ""]
		count.add_theme_color_override("font_color",MINT)
	count.set_meta("part","count")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(count)
	button.mouse_entered.connect(func(): _chest_hover(button,true))
	button.mouse_exited.connect(func(): _chest_hover(button,false))
	button.focus_entered.connect(func(): _chest_hover(button,true))
	button.focus_exited.connect(func(): _chest_hover(button,false))

func _chest_hover(button: Button, active: bool) -> void:
	if opening or button.disabled: return
	var stage: Control = button.get_child(0)
	if not reduced_motion:
		stage.pivot_offset = stage.size*0.5
		stage.create_tween().tween_property(stage,"scale",Vector2.ONE*(1.06 if active else 1.0),0.14)

func open_chest(id: Variant) -> void:
	if run == null or opening or not reward.is_empty(): return
	var stage: Control
	var before: int = int(run.fragments)
	var rarity := "common"
	for data in run.chests:
		if str(data.id) == str(id): rarity = str(data.rarity)
	for i in range(_cards.size()):
		if str(_cards[i].get_meta("chest_id","")) == str(id): stage = _stages[i]
	# Assign presentation state before emitting changed: the host synchronously
	# saves/refreshes on this signal. A second press cannot spend or grant twice.
	opening = true
	var result: Dictionary = run.open_chest(id)
	if not bool(result.get("ok",false)):
		opening = false
		_message = str(result.get("message",""))
		refresh()
		changed.emit(result)
		return
	result.spent_fragments = before - int(run.fragments)
	result.remaining_count = run.chests.size()
	_present_opening(result,str(id),stage,"Opening %s chest…" % rarity)
	changed.emit(result)

func open_all_chests() -> void:
	if run == null or opening or not reward.is_empty(): return
	opening = true
	var result: Dictionary = run.open_all_chests()
	if not bool(result.get("ok",false)):
		opening = false
		_message = str(result.get("message",""))
		refresh()
		changed.emit(result)
		return
	var stage: Control
	for i in range(_cards.size()):
		if int(_cards[i].get_meta("chest_id",-1)) in result.opened_ids:
			stage = _stages[i]
			break
	_present_opening(result,"batch",stage,"Opening %d chest%s…" % [int(result.opened_count),"s" if int(result.opened_count) != 1 else ""])
	changed.emit(result)

func present_rewards(result: Dictionary) -> bool:
	# The host can present an already-committed automatic opening at a safe
	# moment. This does not spend fragments, grant rewards, or emit changed.
	if opening or not reward.is_empty() or not bool(result.get("ok",false)) or result.get("rewards",[]).is_empty(): return false
	reward = result.duplicate(true)
	_reward_page = 0
	_build_reveal()
	return true

func _present_opening(result: Dictionary, id: String, stage: Control, caption: String) -> void:
	reward = result.duplicate(true)
	_reward_page = 0
	_opening_id = id
	_opening_stage = stage
	for card in _cards: card.disabled = true
	if is_instance_valid(_buy): _buy.disabled = true
	if is_instance_valid(_open_all): _open_all.disabled = true
	if is_instance_valid(_previous): _previous.disabled = true
	if is_instance_valid(_next): _next.disabled = true
	if is_instance_valid(_subtitle): _subtitle.text = caption
	if is_instance_valid(stage): stage.open_chest()
	_generation += 1
	var generation: int = _generation
	_sequence = create_tween()
	_sequence.tween_interval(0.10 if reduced_motion else 0.58)
	_sequence.tween_callback(func():
		if generation != _generation: return
		opening = false
		_build_reveal()
	)

func _build_reveal() -> void:
	if reward.is_empty(): return
	_clear_view()
	var rarity: String = str(reward.get("rarity","common"))
	var rewards: Array = reward.get("rewards",[])
	var opened_count: int = int(reward.get("opened_count",1))
	var modules := rewards.any(func(item): return item.type == "attachment")
	var boosts := rewards.any(func(item): return item.type == "consumable")
	var left: int = int(reward.get("remaining_count",run.chests.size()))
	_title = _label("%d chests opened" % opened_count if opened_count > 1 else "%s chest opened" % rarity.capitalize(),24,TEXT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var receipt := "%d fragments spent" % int(reward.get("spent_fragments",0))
	if left > 0: receipt += "   ·   %d still sealed" % left
	_subtitle = _label(receipt,15,FRAGMENT)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view.add_child(_title)
	_view.add_child(_subtitle)
	_hero = _make_stage(rarity)
	_view.add_child(_hero)
	_hero.custom_minimum_size = Vector2.ZERO
	_hero.show_opened()
	var pages: int = maxi(1,ceili(float(rewards.size()) / 3.0))
	_reward_page = clampi(_reward_page,0,pages-1)
	for item in rewards.slice(_reward_page*3,mini(rewards.size(),(_reward_page+1)*3)):
		if item is Dictionary: _add_reward_card(item)
	if pages > 1:
		_reward_previous = _button("‹ Rewards",func(): _change_reward_page(-1),"loot:reward_previous")
		_reward_previous.disabled = _reward_page == 0
		_reward_next = _button("Rewards ›",func(): _change_reward_page(1),"loot:reward_next")
		_reward_next.disabled = _reward_page >= pages-1
		_reward_page_label = _label("%d / %d" % [_reward_page+1,pages],12,MUTED)
		_reward_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_view.add_child(_reward_previous)
		_view.add_child(_reward_next)
		_view.add_child(_reward_page_label)
	var next := "View new modules" if modules else "View new boosts"
	var hint := "Added to Modules. Fit them to any tower." if modules else "Saved under Modules. Each boost works once."
	if modules and boosts:
		next = "Modules & boosts"
		hint = "Fit modules to towers. Use boosts once."
	_footer = _label(hint,15,MUTED)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view.add_child(_footer)
	_continue = _button("Back to chests",dismiss_reward,"loot:continue")
	_equip = _button(next,_request_new_gear,"loot:equip",MINT)
	_view.add_child(_continue)
	_view.add_child(_equip)
	_accent_button(_equip,MINT)
	_reveal_pop = 1.0 if reduced_motion else 0.0
	_layout()
	if not reduced_motion:
		create_tween().tween_property(self,"_reveal_pop",1.0,0.44).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for card in _reward_cards:
			card.pivot_offset = card.size*0.5
			card.scale = Vector2.ONE*0.84
			card.modulate.a = 0.0
			var tween := card.create_tween().set_parallel(true)
			tween.tween_property(card,"scale",Vector2.ONE,0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(card,"modulate:a",1.0,0.18)
	if is_visible_in_tree(): _apply_preferred_focus.call_deferred()

func _change_reward_page(direction: int) -> void:
	if opening or reward.is_empty(): return
	_reward_page += direction
	_build_reveal()
	_focus_reward_page.call_deferred(direction)

func _focus_reward_page(direction: int) -> void:
	var target: Button = _reward_next if direction > 0 else _reward_previous
	if not is_instance_valid(target) or target.disabled:
		target = _reward_previous if direction > 0 else _reward_next
	if is_visible_in_tree() and is_instance_valid(target) and not target.disabled: target.grab_focus()

func _add_reward_card(item: Dictionary) -> void:
	var color: Color = Loot.rarity_color(str(item.get("rarity","common")))
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_meta("reward_item_id",str(item.get("id","")))
	card.add_theme_stylebox_override("panel",_style(Color("142b36"),Color(color,0.75),2))
	_view.add_child(card)
	_reward_cards.append(card)
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	var icon: Control = ItemCard.BoostIcon.new() if item.get("type") == "consumable" else Icon.new()
	icon.kind = str(item.get("kind","power"))
	icon.tint = Color(str(item.get("color","83e7c1")))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(icon)
	var name_label: Label = _label(ItemCard.effect_name(item),17,TEXT)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.clip_text = true
	body.add_child(name_label)
	var stat: Label = _label(ItemCard._short_stat(item),14,MINT)
	stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat.clip_text = true
	body.add_child(stat)
	var tag: Label = _label(str(item.get("rarity","common")).to_upper()+"  ·  "+("ONE-USE BOOST" if str(item.get("type","")) == "consumable" else "TOWER MODULE"),10,color)
	body.add_child(tag)
	card.tooltip_text = str(item.get("name",""))+"\n"+Loot.description(item)

func dismiss_reward() -> void:
	if opening: return
	reward.clear()
	_reward_page = 0
	_opening_id = ""
	_message = ""
	refresh()
	_focus_after_page()

func _request_new_gear() -> void:
	if opening or reward.is_empty(): return
	# Rewards are already owned. Hand their identity to the bag so the player
	# sees this discovery, without equipping or using anything automatically.
	var earned: Array = reward.get("rewards",[]).duplicate(true)
	dismiss_reward()
	gear_requested.emit(earned)

func _buy_chest() -> void:
	if run == null or opening or not reward.is_empty(): return
	var result: Dictionary = run.buy_chest("common")
	_message = str(result.get("message",""))
	if result.ok:
		_message = "Sealed chest added. Open it for %d fragments." % int(result.chest.cost)
		result.message = _message
	changed.emit(result)
	if result.ok: focus_chest(int(result.chest.id))
	else: refresh()

func focus_chest(id: int) -> void:
	# Purchases and spin rewards land on the actual chest even on a later page.
	# Keep any unacknowledged reveal intact and never spend on the player's behalf.
	if run == null or not is_inside_tree() or opening or not reward.is_empty(): return
	# The table may still be switching from a narrow dock to the full sheet.
	# Resolve pagination after the new width has reached the child controls.
	var generation := _generation
	await get_tree().process_frame
	if generation != _generation or not is_visible_in_tree() or opening or not reward.is_empty(): return
	for i in run.chests.size():
		var chest: Dictionary = run.chests[i]
		if int(chest.id) != id: continue
		var missing: int = int(chest.cost) - int(run.fragments)
		_page = floori(float(i)/_page_capacity())
		var name_text := str(chest.rarity).capitalize()
		_message = "%s chest added. Open it for %d fragments." % [name_text,int(chest.cost)]
		if missing > 0: _message = "%s chest added. Collect %d more fragment%s to open it." % [name_text,missing,"s" if missing != 1 else ""]
		refresh()
		_focus_new_chest.call_deferred(id)
		return

func _focus_new_chest(id: int) -> void:
	if not is_visible_in_tree() or opening or not reward.is_empty(): return
	var owner: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(owner) and is_instance_valid(get_parent()) and not get_parent().is_ancestor_of(owner): return
	for card in _cards:
		if int(card.get_meta("chest_id",-1)) != id: continue
		if not card.disabled:
			card.grab_focus()
		else:
			card.add_theme_stylebox_override("disabled",_style(Color("163248"),FRAGMENT,2))
		return

func _focus_after_page() -> void:
	_apply_preferred_focus.call_deferred()

func _apply_preferred_focus() -> void:
	if not is_inside_tree() or not is_visible_in_tree(): return
	# Do not take focus back if an opening finished behind another dialog.
	var owner: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(owner) and not get_parent().is_ancestor_of(owner): return
	var focus: Control = preferred_focus()
	if is_instance_valid(focus) and focus.is_inside_tree(): focus.grab_focus()

func preferred_focus() -> Control:
	if is_instance_valid(_equip): return _equip
	if is_instance_valid(_open_all) and not _open_all.disabled: return _open_all
	for card in _cards:
		if not card.disabled: return card
	if is_instance_valid(_next) and not _next.disabled: return _next
	if is_instance_valid(_previous) and not _previous.disabled: return _previous
	# A confirm after the last reveal should never purchase a sealed chest.
	if is_instance_valid(fallback_focus) and fallback_focus.is_visible_in_tree(): return fallback_focus
	return null

func _restore_focus() -> void:
	if not is_visible_in_tree() or _focused_id.is_empty(): return
	for button in find_children("*","Button",true,false):
		if str(button.get_meta("focus_id","")) == _focused_id and not button.disabled and button != _buy:
			button.grab_focus()
			return

func _layout() -> void:
	if not is_instance_valid(_view): return
	var w: float = size.x
	var h: float = size.y
	var portrait: bool = w < 680
	var compact: bool = h < 460 and not portrait
	if not reward.is_empty() and not opening:
		_title.add_theme_font_size_override("font_size",20 if w < 460 else 24)
		_place(_title,Rect2(8,6,w-16,34))
		_place(_subtitle,Rect2(8,39,w-16,24))
		var paged: bool = is_instance_valid(_reward_previous)
		var hero_h: float = (34.0 if paged else 60.0) if compact else clampf(h*0.25,100,168)
		if portrait: hero_h = minf(hero_h,maxf(0,h-66-154-3*96-20))
		_hero.visible = hero_h > 24
		_place(_hero,Rect2((w-240)*0.5,64,240,hero_h))
		var card_top: float = 66+hero_h
		var foot_h: float = (132 if paged else 84) + (22 if portrait else 0)
		var available: float = maxf(90 if paged else 130,h-card_top-foot_h)
		var count: int = _reward_cards.size()
		for i in range(count):
			var card: Control = _reward_cards[i]
			if portrait:
				var card_h: float = minf(142,(available-10*(count-1))/maxi(1,count))
				_place(card,Rect2(12,card_top+i*(card_h+10),w-24,card_h))
			else:
				var card_w: float = minf(278,(w-32-14*(count-1))/maxi(1,count))
				var total: float = card_w*count+14*(count-1)
				_place(card,Rect2((w-total)*0.5+i*(card_w+14),card_top,card_w,minf(232,available)))
			_layout_reward(card,portrait or compact)
		_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_footer.clip_text = true
		_place(_footer,Rect2(12,h-foot_h+4,w-24,45 if portrait else 25))
		if paged:
			_place(_reward_previous,Rect2(12,h-98,125,38))
			_place(_reward_next,Rect2(w-137,h-98,125,38))
			_place(_reward_page_label,Rect2(141,h-98,w-282,38))
		var button_y: float = h-50
		for action in [_equip,_continue]:
			action.add_theme_font_size_override("font_size",13 if w < 430 else 15)
		if portrait:
			_place(_continue,Rect2(12,button_y,w*0.44-18,44))
			_place(_equip,Rect2(w*0.44,button_y,w*0.56-12,44))
		else:
			_place(_continue,Rect2(w*0.5-240,button_y,214,44))
			_place(_equip,Rect2(w*0.5-14,button_y,254,44))
		return
	if _shown_page_size != _page_capacity() and not opening and not _capacity_refresh_pending:
		_capacity_refresh_pending = true
		_refresh_capacity.call_deferred()
	_place(_title,Rect2(16,4,w-32,34))
	_place(_subtitle,Rect2(16,38,w-32,42 if portrait else 24))
	var buying := is_instance_valid(_buy)
	var opening_action := is_instance_valid(_open_all)
	var stack: bool = portrait and buying and opening_action
	var footer_space: float = 156 if stack else 82 if buying or opening_action else 34
	var pager_space: float = 50 if is_instance_valid(_previous) else 0
	var table_top: float = 86 if portrait else 68
	var table_h: float = h-table_top-footer_space-pager_space
	var columns: int = mini(2 if portrait else 3,maxi(1,_cards.size()))
	var rows: int = maxi(1,ceili(float(_cards.size())/columns))
	var card_w: float = minf(290,(w-32-14*(columns-1))/columns)
	var card_h: float = minf(258,(table_h-12*(rows-1))/rows)
	var total: float = card_w*columns+14*(columns-1)
	for i in range(_cards.size()):
		var card: Button = _cards[i]
		_place(card,Rect2((w-total)*0.5+(i%columns)*(card_w+14),table_top+floori(float(i)/columns)*(card_h+12),card_w,card_h))
		_place(_stages[i],Rect2(8,3,card_w-16,maxf(12,card_h-70)))
		for child in card.get_children():
			if child is Label:
				var part: String = str(child.get_meta("part",""))
				if part == "action": child.add_theme_font_size_override("font_size",12 if card_w < 175 else 15)
				var y: float = card_h-66 if part == "rarity" else card_h-43 if part == "action" else card_h-20
				_place(child,Rect2(4,y,card_w-8,22 if part != "count" else 18))
	if is_instance_valid(_empty):
		var block: float = minf(234,table_h)
		var start := table_top + (table_h-block)*0.5
		_place(_hero,Rect2(w*0.5-150,start,300,block-62))
		_place(_empty,Rect2(20,start+block-60,w-40,58))
	if is_instance_valid(_previous):
		var y: float = h-footer_space-46
		var page_w := minf(125,w*0.28)
		_place(_previous,Rect2(16,y,page_w,40))
		_place(_next,Rect2(w-16-page_w,y,page_w,40))
		_place(_page_label,Rect2(16+page_w,y,w-32-page_w*2,40))
	# The two currencies have separate actions and explicit, visible costs.
	var both := buying and opening_action
	var column_w := minf(344,w*0.5-24) if both and not stack else minf(450,w-32)
	var open_x := w*0.5-column_w-8 if both and not stack else (w-column_w)*0.5
	var buy_x := w*0.5+8 if both and not stack else (w-column_w)*0.5
	var open_y := h-footer_space+6.0
	_footer.visible = not buying or opening_action
	if opening_action: _place(_open_all,Rect2(open_x,open_y,column_w,44))
	_place(_footer,Rect2(open_x,open_y+48 if opening_action else h-27,column_w,21))
	if buying:
		_place(_buy,Rect2(buy_x,h-76,column_w,44))
		_place(_buy_note,Rect2(buy_x,h-28,column_w,21))

func _page_capacity() -> int:
	if size.x < 680:
		return 2 if size.y < 558 else 4 if size.y < 706 else PAGE_SIZE
	return 3 if size.y < 460 else PAGE_SIZE

func _refresh_capacity() -> void:
	_capacity_refresh_pending = false
	if opening or not reward.is_empty(): return
	refresh()

func _layout_reward(card: Control, portrait: bool) -> void:
	var body: Control = card.get_child(0)
	var w: float = card.size.x
	var h: float = card.size.y
	if portrait:
		var compact_card: bool = h < 125
		var narrow: bool = w < 290
		var art: float = minf(46 if narrow else 70 if w < 350 else 100,h-8)
		var start: float = art+10
		var width: float = w-start-10
		_place(body.get_child(0),Rect2(5,10 if narrow else 4,art,art))
		body.get_child(1).add_theme_font_size_override("font_size",14 if narrow else 16 if compact_card else 17)
		body.get_child(2).add_theme_font_size_override("font_size",12 if compact_card or narrow else 14)
		body.get_child(3).add_theme_font_size_override("font_size",10)
		_place(body.get_child(1),Rect2(start,6 if compact_card else 10,width,24 if compact_card else 30))
		_place(body.get_child(2),Rect2(start,32 if compact_card else 40,width,40 if compact_card else 48))
		_place(body.get_child(3),Rect2(8 if narrow else start,h-22,w-16 if narrow else width,18))
	else:
		body.get_child(1).add_theme_font_size_override("font_size",17)
		body.get_child(2).add_theme_font_size_override("font_size",14)
		body.get_child(3).add_theme_font_size_override("font_size",10)
		var art_h: float = maxf(40,h-108)
		_place(body.get_child(0),Rect2(w*0.5-60,2,120,art_h))
		_place(body.get_child(1),Rect2(14,art_h+4,w-28,42))
		_place(body.get_child(2),Rect2(14,art_h+46,w-28,36))
		_place(body.get_child(3),Rect2(14,h-23,w-28,20))

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO,size)
	draw_style_box(_style(Color("091c26"),Color("294653"),1),rect)
	# A recessed, beveled salvage worktop: quiet texture leaves chest silhouettes clear.
	var top: float = 82.0 if size.x < 680 else 64.0
	var bottom: float = size.y-80.0
	draw_rect(Rect2(8,top,size.x-16,maxf(1,bottom-top)),Color("102936"))
	for line in range(12):
		var y: float = top+float(line)*42.0
		if y > bottom: break
		draw_line(Vector2(10,y),Vector2(size.x-10,y),Color("1a3540"),1)
	for side in [12.0,size.x-12.0]:
		draw_line(Vector2(side,top),Vector2(side,bottom),Color("3b5359"),2)
	for x in [19.0,size.x-19.0]:
		for y in [top+10,bottom-10]: draw_rect(Rect2(x-2,y-2,4,4),Color("67857e"))
	if not reward.is_empty():
		var tint: Color = Loot.rarity_color(str(reward.get("rarity","common")))
		var center := Vector2(size.x*0.5,164)
		var strength: float = 0.14 if reduced_motion else 0.12+sin(_clock*1.3)*0.025
		for ray in range(10):
			var angle: float = -PI+float(ray)*PI/9.0
			var length: float = 140.0+float(ray%3)*25.0
			var points := PackedVector2Array([center,center+Vector2(cos(angle-0.035),sin(angle-0.035))*length,center+Vector2(cos(angle+0.035),sin(angle+0.035))*length])
			draw_colored_polygon(points,Color(tint,strength))
		if not reduced_motion and not opening:
			for i in range(20):
				var t: float = fposmod(_clock*0.16+float(i)*0.061,1.0)
				var p := Vector2(24+fposmod(float(i)*73.0,maxf(1,size.x-48)),size.y*(1.0-t))
				draw_rect(Rect2(p,Vector2(3,3)),Color(tint,sin(t*PI)*0.24*_reveal_pop))

static func _reward_count(rarity: String) -> int:
	return 3 if rarity == "legendary" else 2 if rarity in ["rare","epic"] else 1

func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(value: String, callback: Callable, focus_id: String, color: Color = Color("7697a3")) -> Button:
	var button := Button.new()
	button.text = value
	button.set_meta("focus_id",focus_id)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",15)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var tint: Color = TEXT if state == "focus" else color if state in ["hover","pressed"] else Color(color,0.42)
		var fill: Color = Color("173442") if state == "hover" else Color("0d222e")
		if state == "focus": fill = Color.TRANSPARENT
		if state == "disabled": fill = Color("0c202a")
		var style := _style(fill,tint,2 if state == "focus" else 1)
		if state == "focus": style.shadow_size = 0
		button.add_theme_stylebox_override(state,style)
	button.add_theme_color_override("font_color",TEXT)
	button.pressed.connect(callback)
	return button

func _accent_button(button: Button, color: Color) -> void:
	for state in ["normal","hover","pressed","focus"]:
		var fill := color.lightened(0.15) if state == "hover" else color.darkened(0.12) if state == "pressed" else color
		# Focus sits on top of the existing button. Keep the label readable.
		var style := _style(Color.TRANSPARENT if state == "focus" else fill,TEXT if state == "focus" else color,3 if state == "focus" else 1)
		if state == "focus":
			style.expand_margin_left = 3
			style.expand_margin_right = 3
			style.expand_margin_top = 3
			style.expand_margin_bottom = 3
			style.shadow_size = 0
		button.add_theme_stylebox_override(state,style)
		if state != "normal": button.add_theme_color_override("font_"+state+"_color",Color("102029"))
	button.add_theme_color_override("font_color",Color("102029"))

func _style(fill: Color, outline: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(width)
	style.set_corner_radius_all(9)
	style.shadow_color = Color(0,0,0,0.28)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0,4)
	return style

func _place(control: Control, rect: Rect2) -> void:
	if not is_instance_valid(control): return
	control.position = rect.position
	control.size = rect.size
