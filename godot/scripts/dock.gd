class_name DefenseDock
extends Control

const CampArt = preload("res://scripts/camp_art.gd")
const ModulePreview = preload("res://scripts/module_preview.gd")
const GearPlan = preload("res://scripts/gear_plan.gd")
const StrategyFeedback = preload("res://scripts/strategy_feedback.gd")

signal changed(result: Dictionary)
signal closed()
signal cell_requested(cell: int)
signal item_armed(item_id: String)
signal family_preview_requested(number: int)
signal controller_module_equipped(cell: int)

const LootTable = preload("res://scripts/loot_table.gd")
const Card = preload("res://scripts/item_card.gd")
const Icon = preload("res://scripts/voxel_icon.gd")
const QuickIcon = preload("res://scripts/quick_icon.gd")
const Loot = preload("res://scripts/loot.gd")
const ChestStage = preload("res://scripts/chest_stage.gd")
const CanvasChestStage = preload("res://scripts/chest_canvas.gd")
const RenderProfile = preload("res://scripts/render_profile.gd")
const INK: Color = Color("081923")
const PANEL: Color = Color("0b1923")
const LINE: Color = Color("2b424c")
const TEXT: Color = Color("e9f4ee")
const MUTED: Color = Color("91aab4")
const MINT: Color = Color("74e0c3")
const GOLD: Color = Color("ffc184")
const FAMILY_COLORS: Array[Color] = [Color("ffffff"), Color("6de8ff"), Color("a4c7ff"), Color("c6a0ff"), Color("ffae68"), Color("fb86c3"), Color("9be878"), Color("ffe188"), Color("bb9bff"), Color("dec3ed")]

class TowerDropButton extends Button:
	signal module_dropped(item_id: String)
	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return not disabled and data is Dictionary and str(data.get("type", "")) == "attachment"
	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		module_dropped.emit(str(data.get("item_id", "")))

var run
var tray = preload("res://scripts/quick_tray.gd").new()
var current_panel: String = "bag"
var selected_cell: int = -1
var _opened: bool = false
var _armed_id: String = ""
var _selected_module_ids: Array[String] = []
var _message: String = ""
var _reward: Dictionary = {}
var _slot_result: Dictionary = {}
var _show_odds: bool = false
var _reveal_animated: bool = false
var _slot_animated: bool = false
var _camp_spin_open := false
var _shell: PanelContainer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _focus_target: Control
var _portrait: bool = false
var _layout_size: Vector2 = Vector2(1280, 800)
var _board_bottom: float = 760.0
var controller_mode: bool = false
var controller_hint: Callable
var focus_allowed: Callable
var _hovered_family: int = 0
var _focused_family: int = 0
var _bag_filter: String = "all"
var _show_reserves: bool = false
var _recent_item_ids: Array[String] = []
var _loot_table: Control
var reduced_motion: bool = false
var controller_workshop_cell := -1
var controller_picker_slot := -1
var pointer_socket_picker := false
var controller_context_phase := ""
var _controller_focus_id := ""
var _controller_tower: Dictionary = {}
var _controller_picker_count := -1
var _picker_original_id := ""
var _picker_origin := "tower"
var _comparison: Label
var _loadout_key := ""
var _loadout_page := 0
var _confirm_replace := false

func _hint(text: String) -> String:
	return str(controller_hint.call(text)) if controller_hint.is_valid() else text

func tray_active() -> bool:
	return _opened and tray.visible

func show_tray(cell: int) -> void:
	if run.phase not in ["prep","battle"] or not run.towers.has(cell): return
	cancel_controller_context()
	_clear_family_preview()
	_selected_module_ids.clear()
	_armed_id = ""
	_focus_target = null
	if is_instance_valid(_loot_table): _loot_table.hide()
	if get_viewport().gui_get_focus_owner(): get_viewport().gui_release_focus()
	current_panel = "tower"
	_opened = true
	selected_cell = cell
	show()
	_shell.hide()
	tray.enter(cell)

func _leave_tray() -> void:
	if not tray.visible: return
	tray.leave()
	_shell.show()

func controller_context_active() -> bool:
	return _opened and controller_workshop_cell >= 0 and current_panel in ["tower","bag"] and selected_cell == controller_workshop_cell and run != null and run.phase == controller_context_phase and run._gear_phase() and run.towers.has(controller_workshop_cell) and is_same(run.towers[controller_workshop_cell],_controller_tower)

func validate_controller_context() -> bool:
	if controller_workshop_cell < 0: return false
	if controller_context_active(): return true
	cancel_controller_context(true)
	return false

func cancel_controller_context(refresh_ui: bool = false) -> void:
	var was_picker := controller_picker_slot >= 0
	pointer_socket_picker = false
	controller_workshop_cell = -1
	controller_picker_slot = -1
	controller_context_phase = ""
	_controller_focus_id = ""
	_controller_tower = {}
	_controller_picker_count = -1
	_picker_original_id = ""
	if is_instance_valid(_shell): _shell.set_meta("controller_module_picker",false)
	if was_picker: current_panel = "tower"
	if refresh_ui and _opened:
		refresh(false)
		_focus_current.call_deferred()

func _set_workshop_target(cell: int) -> void:
	controller_workshop_cell = cell
	controller_picker_slot = -1
	controller_context_phase = str(run.phase)
	_controller_tower = run.towers[cell]
	_controller_picker_count = -1
	_picker_original_id = ""
	_armed_id = ""

func open_controller_workshop(cell: int, focus_slot: int = -1) -> void:
	if not run._gear_phase() or not run.towers.has(cell): return
	pointer_socket_picker = false
	_picker_origin = "tower"
	_set_workshop_target(cell)
	var used: int = run.towers[cell].attachments.size()
	var slot: int = focus_slot if focus_slot >= 0 and focus_slot < 5 else used
	_controller_focus_id = "slot:%d" % mini(slot,4)
	open_panel("tower",cell,true)

func _open_socket_picker(cell: int, slot: int) -> void:
	if not run._gear_phase() or not run.towers.has(cell): return
	if not controller_context_active():
		_picker_origin = current_panel
		_set_workshop_target(cell)
		pointer_socket_picker = true
	open_controller_picker(slot)

func open_controller_picker(slot: int) -> void:
	if not validate_controller_context(): return
	var fitted: Array = run.towers[controller_workshop_cell].attachments
	if slot < 0 or slot >= 5: return
	controller_picker_slot = slot
	_controller_picker_count = fitted.size()
	_picker_original_id = str(fitted[slot].id) if slot < fitted.size() else ""
	var available := _controller_modules()
	# Opening an occupied socket only inspects it. A second inadvertent A
	# must never remove equipment or spend currency.
	_controller_focus_id = "item:" + str(available[0].id) if _picker_original_id.is_empty() and not available.is_empty() else "upgrade:back"
	open_panel("bag",controller_workshop_cell,true)

func controller_back() -> bool:
	if tray_active():
		tray.go_back()
		return true
	if not _opened: return false
	if current_panel == "camp" and _camp_back(): return true
	if current_panel == "loot" and is_instance_valid(_loot_table) and not _loot_table.opening and not _loot_table.reward.is_empty():
		_loot_table.dismiss_reward()
		return true
	if not _loadout_key.is_empty():
		if _confirm_replace: _show_plan(_loadout_key)
		else: _hide_plan()
		return true
	if not validate_controller_context(): return false
	if pointer_socket_picker:
		var origin := controller_picker_slot
		open_panel(_picker_origin,controller_workshop_cell)
		_focus_id("slot:%d" % origin)
	elif controller_picker_slot >= 0: open_controller_workshop(controller_workshop_cell,controller_picker_slot)
	else: close_panel()
	return true

func _controller_modules() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in run.items:
		if str(item.get("type","")) == "attachment": result.append(item)
	# Stable ties keep the focused choice predictable after inventory changes.
	result.sort_custom(func(a,b):
		var ar: int = Loot.rarity_index(str(a.get("rarity","common")))
		var br: int = Loot.rarity_index(str(b.get("rarity","common")))
		if ar != br: return ar > br
		if str(a.kind) != str(b.kind): return str(a.kind) < str(b.kind)
		if float(a.get("power",1)) != float(b.get("power",1)): return float(a.get("power",1)) > float(b.get("power",1))
		return int(a.id) < int(b.id)
	)
	return result

func _socket_still_current() -> bool:
	if not validate_controller_context() or controller_picker_slot < 0: return false
	var fitted: Array = run.towers[controller_workshop_cell].attachments
	var current := str(fitted[controller_picker_slot].id) if controller_picker_slot < fitted.size() else ""
	if fitted.size() != _controller_picker_count or current != _picker_original_id:
		open_controller_workshop(controller_workshop_cell)
		return false
	return true

func _choose_controller_module(item_id: String) -> void:
	if not _socket_still_current(): return
	var cell := controller_workshop_cell
	var slot := controller_picker_slot
	var swap := not _picker_original_id.is_empty()
	var by_pointer := pointer_socket_picker
	var result: Dictionary
	if swap: result = run.swap_attachment(cell,slot,item_id)
	else:
		result = run.equip_item(cell,item_id)
		if result.ok:
			result.message = "%s fitted to tower %d (R%d C%d)." % [Card.effect_name(result.item),run.towers[cell].number,cell / 9 + 1,cell % 9 + 1]
	_message = str(result.get("message",""))
	changed.emit(result)
	if bool(result.get("ok",false)):
		if by_pointer: open_panel(_picker_origin,cell)
		elif swap: open_controller_workshop(cell,slot)
		else: controller_module_equipped.emit(cell)

func _remove_socket_module() -> void:
	if not _socket_still_current() or _picker_original_id.is_empty(): return
	var cell := controller_workshop_cell
	var by_pointer := pointer_socket_picker
	var result: Dictionary = run.unequip_item(cell,controller_picker_slot)
	changed.emit(result)
	if not result.ok: return
	if by_pointer: open_panel(_picker_origin,cell)
	else: open_controller_workshop(cell)

func _preview_socket_item(item: Dictionary) -> void:
	if not is_instance_valid(_comparison) or not controller_context_active() or controller_picker_slot < 0: return
	var lines := ModulePreview.compare(run,controller_workshop_cell,controller_picker_slot,item)
	_comparison.text = "\n".join(lines) if not lines.is_empty() else "Choose a module to preview its effect."

func _controller_picker_panel(content: VBoxContainer) -> void:
	var cell := controller_workshop_cell
	var swapping := not _picker_original_id.is_empty()
	var available := _controller_modules()
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",6)
	content.add_child(actions)
	var back := _button("Keep fitted" if swapping else ("Back to modules" if _picker_origin == "bag" else "Back to tower"),controller_back,false,false,40,"upgrade:back")
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(back)
	var fitted: Array = run.towers[cell].attachments
	if swapping and controller_picker_slot < fitted.size():
		var old: Dictionary = fitted[controller_picker_slot]
		var remove := _button("Remove",_remove_socket_module,false,false,40,"upgrade:remove")
		remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(remove)
		var inspect := func(): _comparison.text = "%s fitted\n%s" % [Card.effect_name(old),Card._short_stat(old)]
		back.focus_entered.connect(inspect)
		back.mouse_entered.connect(inspect)
		remove.focus_entered.connect(_preview_socket_item.bind({}))
		remove.mouse_entered.connect(_preview_socket_item.bind({}))
		inspect.call()
	if available.is_empty():
		_note(content,"No spare modules. Open a chest to find more. Boosts are single-use items.",GOLD)
		content.add_child(_button("Chests  ·  %d sealed" % run.chests.size(),open_panel.bind("loot",cell),false,false,40,"upgrade:chests"))
		return
	if not swapping: _preview_socket_item(available[0])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",9)
	content.add_child(grid)
	for item: Dictionary in available:
		var id := str(item.id)
		var card: Button = Card.new()
		card.configure(item,false,controller_mode and not pointer_socket_picker,true,_recent_item_ids.has(id))
		for text in card.find_children("*","Label",true,false):
			if text.text == "A SELECT": text.text = _hint("A SWAP" if swapping else "A EQUIP")
			elif text.text == "DRAG / TAP": text.text = "SWAP" if swapping else "EQUIP"
		card.focus_entered.connect(_preview_socket_item.bind(item))
		card.mouse_entered.connect(_preview_socket_item.bind(item))
		card.pressed.connect(_choose_controller_module.bind(id))
		grid.add_child(card)

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if is_instance_valid(_loot_table): _loot_table.set_reduced_motion(value)

func _ensure_loot_table() -> void:
	if is_instance_valid(_loot_table): return
	_loot_table = LootTable.new()
	add_child(_loot_table)
	_loot_table.setup(run, reduced_motion)
	_loot_table.changed.connect(func(result):
		_reward = _loot_table.reward
		changed.emit(result)
	)
	_loot_table.gear_requested.connect(_show_new_gear)
	_loot_table.hide()

func _show_new_gear(items: Array) -> void:
	_armed_id = ""
	_selected_module_ids.clear()
	item_armed.emit("")
	_recent_item_ids.clear()
	# Present newly won attachments first, even when the bag already contains
	# rarer equipment. Consumables remain reachable without activating them.
	for kind in ["attachment", "consumable"]:
		for item: Dictionary in items:
			if str(item.get("type", "")) == kind:
				_recent_item_ids.append(str(item.get("id", "")))
	_bag_filter = "all" if items.any(func(item): return str(item.get("type", "")) == "attachment") else "items"
	open_panel("bag", selected_cell)
	if _recent_item_ids.is_empty(): return
	for button in _focusable_buttons():
		if str(button.get_meta("focus_id", "")) == "item:" + _recent_item_ids[0]:
			_focus_target = button
			_focus_current.call_deferred()
			break

func _preview_family(number: int, focused: bool, active: bool) -> void:
	if focused: _focused_family = number if active else 0
	else: _hovered_family = number if active else 0
	family_preview_requested.emit(_focused_family if _focused_family > 0 else _hovered_family)

func _clear_family_preview() -> void:
	_hovered_family = 0
	_focused_family = 0
	family_preview_requested.emit(0)

func _family_tower_count(number: int) -> int:
	var count: int = 0
	for tower in run.towers.values():
		if int(tower.number) == number: count += 1
	return count

func set_controller_mode(value: bool) -> void:
	if controller_mode == value: return
	controller_mode = value
	if _opened: refresh()

func cycle_panel(direction: int) -> void:
	var panels: Array[String] = ["tower", "bag", "loot", "camp"]
	var index: int = panels.find(current_panel)
	open_panel(panels[posmod(index + direction, panels.size())], selected_cell)

func set_layout(viewport_size: Vector2, portrait: bool, board_bottom: float) -> void:
	var mode_changed: bool = _portrait != portrait
	_portrait = portrait
	_layout_size = viewport_size
	_board_bottom = board_bottom
	_apply_layout()
	if mode_changed and _opened:
		refresh()

func _apply_layout() -> void:
	if not is_instance_valid(_shell): return
	_shell.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	if current_panel == "loot":
		_shell.position = Vector2(16, 16 if _layout_size.y < 700 else 22 if _portrait else 80)
		_shell.size = Vector2(_layout_size.x - 32, _layout_size.y - _shell.position.y - 16)
	elif _portrait:
		# The battlefield stays visible above this sheet, including while a module
		# is armed or dragged. Long equipment lists scroll inside the sheet.
		var top: float = clampf(_board_bottom + 8.0, 16.0, _layout_size.y - 300.0)
		_shell.position = Vector2(16, top)
		_shell.size = Vector2(_layout_size.x - 32, _layout_size.y - top - 16)
	else:
		# The wide-phone HUD has shorter bars. Use the freed height so the
		# target row and the whole quick-fit action fit above the footer.
		var top := 76.0 if _layout_size.y < 700 else 96.0
		_shell.position = Vector2(_layout_size.x - 340, top)
		_shell.size = Vector2(320, maxf(300, _layout_size.y - top - 108))

func setup(game_run) -> void:
	run = game_run
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	add_child(tray)
	tray.setup(self)
	visible = false

func _build_shell() -> void:
	if is_instance_valid(_shell):
		remove_child(_shell)
		_shell.queue_free()
	_shell = PanelContainer.new()
	_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame := _style(PANEL, LINE, 10, 1, 16)
	frame.corner_detail = 1
	frame.border_width_top = 3
	frame.border_width_bottom = 4
	frame.shadow_color = Color(0,0,0,0.42)
	frame.shadow_size = 12
	frame.shadow_offset = Vector2(0,5)
	_shell.add_theme_stylebox_override("panel", frame)
	add_child(_shell)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_shell.add_child(outer)
	_body = outer
	_apply_layout()

func open_panel(kind: String, cell: int = -1, preserve_controller_context: bool = false) -> void:
	_leave_tray()
	if not preserve_controller_context: cancel_controller_context()
	_camp_reset()
	current_panel = kind
	_loadout_key = ""
	_confirm_replace = false
	if is_instance_valid(_scroll): _scroll.scroll_vertical = 0
	if cell >= 0:
		if cell != selected_cell: _selected_module_ids.clear()
		selected_cell = cell
	_opened = true
	visible = true
	_message = ""
	refresh(false)
	_focus_current.call_deferred()
	_shell.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_shell, "modulate:a", 1.0, 0.16)

func _focus_current() -> void:
	# A queued workshop refresh must not take focus from a covering dialog.
	if focus_allowed.is_valid() and not focus_allowed.call(): return
	if _opened and is_instance_valid(_focus_target) and _focus_target.is_inside_tree():
		_focus_target.grab_focus()
		if str(_focus_target.get_meta("focus_id","")) == _controller_focus_id: _controller_focus_id = ""
		if is_instance_valid(_scroll) and _scroll.is_ancestor_of(_focus_target):
			_scroll.ensure_control_visible.call_deferred(_focus_target)

func close_panel(preserve_armed: bool = false) -> void:
	_leave_tray()
	_camp_reset()
	_loadout_key = ""
	_confirm_replace = false
	cancel_controller_context()
	_clear_family_preview()
	_opened = false
	visible = false
	if not preserve_armed:
		_armed_id = ""
		_selected_module_ids.clear()
	closed.emit()

func reset_for_run() -> void:
	_reward.clear()
	if is_instance_valid(_loot_table): _loot_table.reset_for_run()
	_bag_filter = "all"
	_show_reserves = false
	_recent_item_ids.clear()
	_slot_result.clear()
	_armed_id = ""
	_message = ""
	selected_cell = -1
	current_panel = "bag"
	close_panel()

func is_open() -> bool:
	return _opened

func set_selected(cell: int) -> void:
	if tray_active():
		if run.towers.has(cell) and run.phase in ["prep","battle"]:
			if cell != selected_cell: show_tray(cell)
			return
		close_panel()
	if selected_cell != cell: _selected_module_ids.clear()
	selected_cell = cell
	if _opened: refresh()

func clear_armed() -> void:
	_armed_id = ""
	_selected_module_ids.clear()
	if _opened: refresh()

func refresh(preserve_focus: bool = true) -> void:
	if not _opened or run == null: return
	if tray_active():
		tray.refresh()
		return
	_prune_selected_modules()
	if controller_workshop_cell >= 0 and not controller_context_active(): cancel_controller_context()
	_shell.set_meta("controller_module_picker",controller_picker_slot >= 0)
	_clear_family_preview()
	var old_scroll: int = _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	var restore_focus: bool = preserve_focus and is_instance_valid(focus_owner) and _shell.is_ancestor_of(focus_owner)
	var focus_id: String = str(focus_owner.get_meta("focus_id", "")) if restore_focus else ""
	if current_panel == "loot" and focus_id == "buy:chest": restore_focus = false
	var old_focus_index: int = _focusable_buttons().find(focus_owner) if restore_focus else -1
	if is_instance_valid(_loot_table):
		if _loot_table.get_parent() != self: _loot_table.reparent(self)
		_loot_table.hide()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var top: HBoxContainer = HBoxContainer.new()
	_body.add_child(top)
	var picking := controller_picker_slot >= 0 and controller_context_active()
	var names: Dictionary = {"tower":"TOWER WORKSHOP", "bag":"MODULES", "loot":"CHESTS", "camp":"LUCKY SPIN" if _camp_spin_open else "CAMP"}
	var captions := {"tower":"UPGRADE  /  FIT", "bag":"EQUIP  /  USE BOOSTS", "loot":"OPEN WITH FRAGMENTS", "camp":"OPTIONAL  /  10 CREDITS" if _camp_spin_open else "RUN UPGRADES"}
	if picking:
		names.bag = "FIT A MODULE" if _picker_original_id.is_empty() else "SWAP A MODULE"
		captions.bag = "TOWER %d    /    R%d C%d" % [run.towers[selected_cell].number,selected_cell/9+1,selected_cell%9+1]
	var heading := HBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation",8)
	top.add_child(heading)
	heading.add_child(_navigation_icon(current_panel,Vector2(34,38)))
	var heading_text := VBoxContainer.new()
	heading_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_text.add_theme_constant_override("separation",3)
	heading.add_child(heading_text)
	heading_text.add_child(_label(str(captions.get(current_panel,"LOADOUT")),11,MINT))
	var title: Label = _label(str(names.get(current_panel, "LOADOUT")), 17, TEXT)
	title.clip_text = true
	heading_text.add_child(title)
	var nested: bool = picking or _camp_spin_open or not _loadout_key.is_empty() or (current_panel == "loot" and is_instance_valid(_loot_table) and not _loot_table.reward.is_empty())
	var close_button: Button = _button(_hint("B") if controller_mode else ("‹" if nested else "×"),func():
		if not controller_back(): close_panel()
	, false, false, 34, "close")
	close_button.custom_minimum_size = Vector2(34, 34)
	close_button.tooltip_text = _hint("Back · B / Escape" if nested else "Close panel · B / Escape")
	top.add_child(close_button)
	_focus_target = close_button
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	_body.add_child(tabs)
	tabs.visible = current_panel != "loot" and not picking and not _camp_spin_open
	for tab in ["tower", "bag", "loot", "camp"]:
		var tab_kind: String = str(tab)
		var text_value: String = str({"tower":"Tower", "bag":"Modules", "loot":"Chests", "camp":"Camp"}[tab_kind])
		var tab_button: Button = _button(text_value, func(): open_panel(tab_kind, selected_cell), tab_kind == current_panel, false, 32, "tab:" + tab_kind)
		tab_button.add_theme_font_size_override("font_size", 13)
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.custom_minimum_size.y = 38
		_selection_style(tab_button,tab_kind == current_panel)
		tabs.add_child(tab_button)
		if tab_kind == current_panel and current_panel != "loot": _focus_target = tab_button
	var bag_view := current_panel == "bag" and controller_picker_slot < 0
	if bag_view and not _loadout_key.is_empty(): title.text = "LOADOUTS"
	var money: HBoxContainer = HBoxContainer.new()
	_body.add_child(money)
	if picking:
		_comparison = _label("Choose a module to preview its effect.",14,MINT)
		_comparison.name = "ModuleComparison"
		_comparison.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_comparison.custom_minimum_size.y = 46
		_comparison.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_comparison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		money.add_child(_comparison)
	elif bag_view:
		var count: int = run.items.filter(func(it): return it.type == "attachment").size()
		var inventory := _label("%d spare   ·   %d boost%s" % [count,run.items.size()-count,"" if run.items.size()-count == 1 else "s"],13,MINT)
		inventory.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		money.add_child(inventory)
		if not _portrait: money.add_child(_plan_button())
	else:
		var credits := _label("%d credits" % int(run.credits),15,GOLD)
		credits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		money.add_child(credits)
		if current_panel == "loot":
			money.add_child(_label("%d fragments" % int(run.fragments), 15, Color("cfbcff")))
		elif current_panel == "camp":
			money.add_child(_label("After the wave" if run.phase != "loot" else "Spend or save",13,MUTED))
	if _portrait and current_panel != "loot" and not picking and not _camp_spin_open:
		# Keep a whole module tile reachable below the board. The top HUD already
		# shows resources; combine navigation and close into one touch-sized row.
		heading.hide()
		tabs.reparent(top)
		top.move_child(tabs, 0)
		tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		money.hide()
	if not _message.is_empty():
		var note: Label = _label(_message, 13, MINT)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(note)
	if current_panel == "loot":
		_ensure_loot_table()
		_loot_table.fallback_focus = close_button
		_loot_table.reparent(_body)
		_loot_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_loot_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_loot_table.controller_mode = controller_mode
		_loot_table.show()
		_loot_table.refresh()
		_scroll = null
		if _portrait:
			for child in _body.get_children():
				if child != _loot_table: _apply_touch_sizes(child)
		var preferred: Control = _loot_table.preferred_focus()
		if is_instance_valid(preferred): _focus_target = preferred
	else:
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.follow_focus = true
		_style_scrollbar(_scroll.get_v_scroll_bar())
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_body.add_child(_scroll)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 12)
		_scroll.add_child(content)
		match current_panel:
			"tower": _tower_panel(content)
			"bag":
				if controller_context_active() and controller_picker_slot >= 0: _controller_picker_panel(content)
				else:
					if _portrait: content.add_child(_plan_button())
					if _loadout_key.is_empty(): _bag_panel(content)
					else: _plan_panel(content)
			"camp": _camp_panel(content)
		if _portrait: _apply_touch_sizes(_body)
		_scroll.set_deferred("scroll_vertical", old_scroll)
		if bag_view and run.towers.has(selected_cell) and _loadout_key.is_empty():
			_batch_footer()
	_apply_layout()
	# Containers recalculate their minimum after newly built content enters the
	# tree. Reapply the viewport bounds after that pass so a transient minimum
	# cannot leave the sheet stretched beyond the screen.
	_apply_layout.call_deferred()
	if not restore_focus and current_panel == "loot" and focus_id == "buy:chest":
		_focus_current.call_deferred()
	if restore_focus:
		var focus_found: bool = false
		if not focus_id.is_empty():
			for candidate in _focusable_buttons():
				if str(candidate.get_meta("focus_id", "")) == focus_id:
					_focus_target = candidate
					focus_found = true
					break
		if not focus_found and old_focus_index >= 0:
			var controls: Array[Control] = _focusable_buttons()
			if not controls.is_empty(): _focus_target = controls[mini(old_focus_index, controls.size() - 1)]
		_focus_current.call_deferred()
	elif current_panel == "tower" and run.towers.has(selected_cell):
		_focus_id("slot:" + str(mini(4, run.towers[selected_cell].attachments.size())))
	elif bag_view and not _loadout_key.is_empty():
		_focus_id("plan:slot:" + _loadout_key)
	elif bag_view and run.gear_presets.has("previous") and run.phase == "prep" and _selected_module_ids.is_empty() and _armed_id.is_empty() and not run.towers.values().any(func(tower): return not tower.attachments.is_empty()):
		_focus_id("plan:open")
	elif current_panel == "bag":
		for candidate in _focusable_buttons():
			if str(candidate.get_meta("focus_id", "")).begins_with("item:"):
				_focus_target = candidate
				break
	elif current_panel == "camp":
		_focus_id(_camp_initial_focus())
	if not _controller_focus_id.is_empty():
		for candidate in _focusable_buttons():
			if str(candidate.get_meta("focus_id","")) == _controller_focus_id:
				_focus_target = candidate
				_focus_current.call_deferred()
				break

func _focus_id(id: String) -> void:
	for candidate in _focusable_buttons():
		if str(candidate.get_meta("focus_id", "")) == id:
			_focus_target = candidate
			_focus_current.call_deferred()
			return

func navigate_focus(direction: Vector2i) -> bool:
	if not _opened: return false
	var controls := _focusable_buttons()
	if controls.is_empty(): return true
	var focused: Control = get_viewport().gui_get_focus_owner()
	if not controls.has(focused):
		_focus_current()
		return true
	# Godot's automatic spatial navigation skips clipped controls. Search all
	# controls in the scroll's content, then reveal the adjacent row explicitly.
	# Do not wrap at the ends: reversing direction must retrace the list.
	var candidates: Array[Control] = controls
	var inside: Array[Control] = []
	var above: Array[Control] = []
	var below: Array[Control] = []
	var within_scroll := is_instance_valid(_scroll) and _scroll.is_ancestor_of(focused)
	if is_instance_valid(_scroll):
		for candidate in controls:
			if _scroll.is_ancestor_of(candidate): inside.append(candidate)
			elif candidate.get_global_rect().get_center().y < _scroll.global_position.y: above.append(candidate)
			else: below.append(candidate)
		candidates = inside if within_scroll else above if above.has(focused) else below
	var next := _directional_neighbor(focused, candidates, direction)
	if next == null and direction.y != 0:
		if within_scroll:
			if direction.y < 0 and not above.is_empty(): next = above.back()
			elif direction.y > 0 and not below.is_empty(): next = below.front()
		elif not inside.is_empty():
			if direction.y > 0 and above.has(focused): next = inside.front()
			elif direction.y < 0 and below.has(focused): next = inside.back()
	if next == null: return true
	_focus_target = next
	_focus_current()
	return true

func _directional_neighbor(focused: Control, controls: Array[Control], direction: Vector2i) -> Control:
	var origin := focused.get_global_rect().get_center()
	var best: Control
	var best_forward := INF
	var best_cross := INF
	for candidate in controls:
		if candidate == focused: continue
		var delta := candidate.get_global_rect().get_center() - origin
		var forward := delta.x * direction.x if direction.x != 0 else delta.y * direction.y
		var cross := absf(delta.y) if direction.x != 0 else absf(delta.x)
		if forward < 2.0: continue
		if direction.x != 0 and cross > minf(focused.size.y, candidate.size.y) * 0.5: continue
		if forward < best_forward - 2.0 or (absf(forward - best_forward) <= 2.0 and cross < best_cross):
			best = candidate
			best_forward = forward
			best_cross = cross
	return best

func _focusable_buttons() -> Array[Control]:
	var controls: Array[Control] = []
	if not is_instance_valid(_shell): return controls
	for candidate in _shell.find_children("*", "Button", true, false):
		if candidate.is_visible_in_tree() and not candidate.disabled and candidate.focus_mode != Control.FOCUS_NONE:
			controls.append(candidate)
	return controls

func _apply_touch_sizes(node: Node) -> void:
	# Increase small controls without multiplying already generous module tiles.
	# This leaves enough scrolling space to expose a whole tile for touch drag.
	if node is Label or node is Button:
		var base_font: int = node.get_theme_font_size("font_size")
		node.add_theme_font_size_override("font_size", maxi(16, base_font))
	if node is TowerDropButton:
		node.custom_minimum_size = Vector2(maxf(54, node.custom_minimum_size.x), maxf(54, node.custom_minimum_size.y))
	elif node is Button:
		node.custom_minimum_size.y = maxf(44, node.custom_minimum_size.y)
		if str(node.get_meta("focus_id", "")) == "close": node.custom_minimum_size.x = 44
	for child in node.get_children():
		_apply_touch_sizes(child)

func _tower_panel(content: VBoxContainer) -> void:
	if not run.towers.has(selected_cell):
		_note(content, "Choose one of your planted towers on the board or the grid below.")
		_mini_grid(content)
		return
	content.add_theme_constant_override("separation",7)
	# The first focus request can run while the scroll area is still shrinking
	# around the new children. Restore the header once the real bounds are known.
	var scroll_id := _scroll.get_instance_id()
	get_tree().process_frame.connect(func():
		if not _opened or not is_instance_valid(_scroll) or _scroll.get_instance_id() != scroll_id: return
		var focused := get_viewport().gui_get_focus_owner()
		if not is_instance_valid(focused) or not _scroll.is_ancestor_of(focused): return
		var id := str(focused.get_meta("focus_id",""))
		if id != "upgrade:tower" and not id.begins_with("slot:"): return
		var bottom := focused.get_global_rect().end.y - _scroll.global_position.y + _scroll.scroll_vertical
		if bottom <= _scroll.size.y: _scroll.scroll_vertical = 0
	, CONNECT_ONE_SHOT)
	var cell := selected_cell
	var tower: Dictionary = run.towers[cell]
	var number: int = int(tower.number)
	var stats: Dictionary = run.tower_stats(cell)
	var attachments: Array = tower.attachments
	var active: bool = run.phase in ["solve","prep","battle"]
	var zone := GearPlan.coverage(run,cell,stats.range)
	var preview: Dictionary = StrategyFeedback.upgrade(run,cell)
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation",9)
	content.add_child(hero)
	var portrait := preload("res://scripts/tower_badge.gd").new()
	portrait.configure(FAMILY_COLORS[number],tower)
	hero.add_child(portrait)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation",1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(info)
	var header := HBoxContainer.new()
	info.add_child(header)
	var name_label := _label("Tower %d   ·   Lv %d" % [number,stats.level],17,FAMILY_COLORS[number])
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	header.add_child(_label("R%d C%d" % [cell/9+1,cell%9+1],13,MUTED))
	info.add_child(_label("%.2f shots/sec   ·   %.2f range" % [stats.attack_speed,stats.range],13,TEXT))
	if controller_mode:
		var guide := _label(_hint("LB / RB towers    Y upgrade" if active else "LB / RB towers"),13,MINT)
		guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(guide)
	if run.phase != "solve": _coverage_strip(content,zone)
	if active:
		var cost: int = run.upgrade_cost(cell)
		var upgrade := _button("Upgrade this tower   ·   %d credits\n%.1f → %.1f damage   ·   This board" % [cost,preview.before,preview.after],
			func():
				if cell != selected_cell or not is_same(tower,run.towers.get(cell)) or run.phase not in ["solve","prep","battle"]: return
				if controller_workshop_cell >= 0 and not validate_controller_context(): return
				_act("upgrade_tower",[cell])
		,true,run.credits < cost,52,"upgrade:tower")
		upgrade.tooltip_text = "Raise this tower by one level until the next board."
		if upgrade.disabled:
			upgrade.tooltip_text = "Need %d more credits." % (cost - int(run.credits))
			upgrade.add_theme_color_override("font_disabled_color",MUTED)
		content.add_child(upgrade)
	else:
		_note(content,"This wave is over. Tower levels reset on the next board.",GOLD)
	_section(content,"MODULES","%d / 5 fitted" % attachments.size())
	_socket_strip(content,cell)
	if attachments.size() < 5 and run.items.any(func(item): return item.type == "attachment"):
		_quick_fit(content,cell,zone)

	var priority: String = str(tower.get("target_priority","first"))
	var descriptions := {"first":"Closest to the exit","strongest":"Most health left","nearest":"Closest to this tower"}
	_section(content,"TARGET",str(descriptions[priority]))
	var target_row := HBoxContainer.new()
	target_row.add_theme_constant_override("separation",4)
	content.add_child(target_row)
	for mode: String in ["first","strongest","nearest"]:
		var target_mode: String = mode
		var choice := _button(mode.capitalize(),func(): _act("set_target_priority",[cell,target_mode]),false,false,44,"target:"+mode)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.tooltip_text = str(descriptions[mode])
		choice.set_meta("selected_priority",priority == mode)
		_selection_style(choice,priority == mode,6)
		target_row.add_child(choice)

	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = FAMILY_COLORS[number].darkened(0.55)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(divider)
	var family_cost: int = int(run.family_upgrade_cost(number))
	var family_count: int = preview.count
	_section(content, "ALL %ds   /   THIS RUN" % number, "LV %d → %d" % [int(run.family_levels[number]), int(run.family_levels[number]) + 1])
	var family_button := _button("Upgrade all %ds · %d %s\n%d credits   ·   +%.1f per volley" % [number, family_count, "tower" if family_count == 1 else "towers", family_cost, preview.total_gain], func(): _act("upgrade_family", [number]), false, int(run.credits) < family_cost or not (active or run.phase == "loot"), 54, "upgrade:family")
	family_button.tooltip_text = "The damage gain combines the %d planted %ds on this board. Future %ds also gain a level this run." % [family_count, number, number]
	family_button.mouse_entered.connect(func(): _preview_family(number, false, true))
	family_button.mouse_exited.connect(func(): _preview_family(number, false, false))
	family_button.focus_entered.connect(func(): _preview_family(number, true, true))
	family_button.focus_exited.connect(func(): _preview_family(number, true, false))
	content.add_child(family_button)
	_note(content,"Every %d you plant this run also starts one level higher." % number, FAMILY_COLORS[number])
	_mini_grid(content)

func _socket_strip(content: VBoxContainer, cell: int) -> void:
	var tower: Dictionary = run.towers[cell]
	var attachments: Array = tower.attachments
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",5)
	content.add_child(strip)
	# A stable readout below the sockets doubles as the controller tooltip.
	# Changing slot or crossing between mouse and pad never moves the next row.
	var spare: bool = run.items.any(func(item): return item.type == "attachment")
	var prompt := _hint("A   Choose a module") if controller_mode else "Choose a module or drag it here"
	var hint := prompt + "\nFitting a module is free." if spare else "No spare modules\nOpen a chest or move a fitted module."
	if attachments.size() == 5: hint = "All five slots are full\nChoose one to swap or remove."
	var detail := _label(hint,13,MUTED)
	detail.name = "SocketDetail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.y = 37
	content.add_child(detail)
	var show_hint := func(button: Control):
		var occupied: bool = is_instance_valid(button) and button.get_parent() == strip and button.has_meta("slot_summary")
		detail.text = str(button.get_meta("slot_summary")) if occupied else hint
		detail.add_theme_color_override("font_color",MINT if occupied else MUTED)
	for i in range(5):
		var slot: int = i
		var filled: bool = slot < attachments.size()
		var socket := TowerDropButton.new()
		socket.custom_minimum_size = Vector2(45,50)
		socket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		socket.set_meta("focus_id","slot:" + str(slot))
		socket.focus_mode = Control.FOCUS_ALL
		socket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var tint: Color = Loot.rarity_color(str(attachments[slot].get("rarity","common"))) if filled else MINT if not _armed_id.is_empty() else LINE
		for state in ["normal","hover","pressed","focus"]:
			var highlight: bool = state in ["hover","focus"]
			var fill := Color("122b35") if filled else Color("081923")
			if state == "hover": fill = Color("1d3d43")
			if state == "focus": fill = Color.TRANSPARENT
			socket.add_theme_stylebox_override(state,_style(fill,TEXT if highlight else tint,5,2 if highlight else 1,0))
		if filled:
			var module: Dictionary = attachments[slot]
			var visual: Control = _icon(str(module.kind),Color(str(module.color)),Vector2.ZERO)
			visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			socket.add_child(visual)
			var manage := _hint("A swap / remove") if controller_mode else "Swap / remove"
			socket.set_meta("slot_summary",Card.effect_name(module) + "  ·  " + manage + "\n" + Card._short_stat(module))
			socket.tooltip_text = Card.effect_name(module) + "\n" + Card._short_stat(module) + "\nSelect to swap or remove. Drag here to swap."
			socket.pressed.connect(func(): _open_socket_picker(cell,slot))
		else:
			socket.text = "+"
			socket.add_theme_font_size_override("font_size",22)
			socket.add_theme_color_override("font_color",MINT if not _armed_id.is_empty() else MUTED)
			socket.tooltip_text = "Choose a module for this tower. %d of 5 sockets free." % (5-attachments.size())
			socket.pressed.connect(func():
				if not _armed_id.is_empty(): _act("equip_item",[cell,_armed_id])
				else: _open_socket_picker(cell,slot)
			)
		socket.focus_entered.connect(func(): show_hint.call(socket))
		socket.mouse_entered.connect(func(): show_hint.call(socket))
		socket.mouse_exited.connect(func(): show_hint.call(get_viewport().gui_get_focus_owner()))
		socket.module_dropped.connect(func(id):
			if filled: _act("swap_attachment",[cell,slot,id])
			else: _act("equip_item",[cell,id])
		)
		strip.add_child(socket)

func _visible_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in run.items:
		var consumable: bool = str(item.get("type","")) == "consumable"
		var support: bool = str(item.get("kind","")) in ["frost","range","gravity"]
		if _bag_filter == "items" and not consumable: continue
		if _bag_filter == "attack" and (consumable or support): continue
		if _bag_filter == "support" and (consumable or not support): continue
		var kind: String = str(item.get("kind", ""))
		if _bag_filter == "slow" and kind not in ["frost", "gravity", "freeze"]: continue
		if _bag_filter == "range" and kind != "range": continue
		if _bag_filter == "damage" and kind not in ["power", "electric", "blast", "venom", "nova", "overcharge"]: continue
		if _bag_filter == "speed" and kind not in ["rapid", "overclock"]: continue
		result.append(item)
	result.sort_custom(func(a,b):
		var an: int = _recent_item_ids.find(str(a.get("id", "")))
		var bn: int = _recent_item_ids.find(str(b.get("id", "")))
		if an >= 0 or bn >= 0:
			if an < 0: return false
			if bn < 0: return true
			return an < bn
		if a.type != b.type: return a.type == "attachment"
		var ar: int = Loot.rarity_index(str(a.get("rarity","common")))
		var br: int = Loot.rarity_index(str(b.get("rarity","common")))
		if ar != br: return ar > br
		if str(a.kind) != str(b.kind): return str(a.kind) < str(b.kind)
		return float(a.get("power",1)) > float(b.get("power",1))
	)
	return result

func _set_bag_filter(value: String) -> void:
	_bag_filter = value
	if is_instance_valid(_scroll): _scroll.scroll_vertical = 0
	refresh()

func _selected_module() -> Dictionary:
	for item: Dictionary in run.items:
		if str(item.id) == _armed_id: return item
	return {}

func _prune_selected_modules() -> void:
	var available: Array[String] = []
	for item: Dictionary in run.items:
		if str(item.get("type", "")) == "attachment": available.append(str(item.id))
	for id in _selected_module_ids.duplicate():
		if not available.has(id): _selected_module_ids.erase(id)

func has_selected_modules() -> bool:
	return current_panel == "bag" and _loadout_key.is_empty() and controller_picker_slot < 0 and not _selected_module_ids.is_empty()

func install_selected_modules() -> void:
	if not has_selected_modules(): return
	var result: Dictionary = run.equip_items(selected_cell, _selected_module_ids.duplicate())
	_message = str(result.get("message", ""))
	if bool(result.get("ok", false)):
		_selected_module_ids.clear()
		_armed_id = ""
		item_armed.emit("")
	changed.emit(result)
	# The changed handler refreshes the dock; keep building this same tower.
	if bool(result.get("ok", false)):
		refresh(false)
		_focus_current.call_deferred()

func _batch_footer() -> void:
	var count: int = _selected_module_ids.size()
	var free: int = 5 - run.towers[selected_cell].attachments.size()
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 4)
	_body.add_child(footer)
	var destination := _label("Tower %d · R%d C%d" % [int(run.towers[selected_cell].number), selected_cell / 9 + 1, selected_cell % 9 + 1], 16 if _portrait else 14, TEXT)
	destination.name = "BatchTarget"
	footer.add_child(destination)
	if free <= 0:
		footer.add_child(_button("Full  ·  Manage fitted modules",open_controller_workshop.bind(selected_cell,0),true,false,44,"attach:manage"))
		return
	if _bag_filter == "items" and count == 0:
		footer.add_child(_label("Boosts work once. No slot needed.",16 if _portrait else 14,MINT))
		return
	footer.add_child(_label("%d selected · %d empty slots" % [count, free], 16 if _portrait else 14, MINT))
	var install := _button((_hint("Y") + " · " if controller_mode else "") + "Install selected", install_selected_modules, true, count == 0 or count > free, 44, "attach:selected")
	footer.add_child(install)

func _toggle_module(id: String) -> void:
	if _selected_module_ids.has(id):
		_selected_module_ids.erase(id)
	else:
		var free: int = 5 - run.towers[selected_cell].attachments.size()
		if _selected_module_ids.size() >= free:
			_message = "All five slots are full. Choose a fitted module to swap." if free == 0 else "Deselect a module to change your choices."
			refresh()
			return
		_selected_module_ids.append(id)
	_armed_id = ""
	_message = ""
	item_armed.emit("")
	refresh()

func _bag_panel(content: VBoxContainer) -> void:
	if run.towers.has(selected_cell):
		var tower: Dictionary = run.towers[selected_cell]
		var used: int = tower.attachments.size()
		_section(content, "TOWER %d · R%d C%d" % [int(tower.number), selected_cell / 9 + 1, selected_cell % 9 + 1], "%d / 5 fitted" % used)
		_socket_strip(content, selected_cell)
		var count: int = _selected_module_ids.size()
		if count > 0:
			content.add_child(_button("Clear selection", func(): _selected_module_ids.clear(); refresh(), false, false, 32, "gear:cancel"))
	else:
		var chosen: Dictionary = _selected_module()
		if not chosen.is_empty():
			_note(content, Card.effect_name(chosen) + " · select a tower to attach it.", MINT)
			content.add_child(_button("Cancel selection", func(): _armed_id = ""; item_armed.emit(""); refresh(), false, false, 32, "gear:cancel"))
		else:
			_note(content, "Select a tower first to fit several modules at once. You can also drag modules onto towers.")
	var rows := [[["all", "All"], ["attack", "Attack"], ["support", "Support"], ["items", "Boosts"]]]
	if run.items.size() > 7 or _bag_filter in ["slow","range","damage","speed"]:
		rows.append([["slow", "Slow"], ["range", "Range"], ["damage", "Damage"], ["speed", "Speed"]])
	for entries in rows:
		var filters := HBoxContainer.new()
		filters.add_theme_constant_override("separation", 3)
		content.add_child(filters)
		for entry in entries:
			var key: String = entry[0]
			var filter := _button(entry[1], func(): _set_bag_filter(key), _bag_filter == key, false, 32, "filter:" + key)
			filter.add_theme_font_size_override("font_size", 13)
			_selection_style(filter, _bag_filter == key)
			filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			filters.add_child(filter)
	var visible_items: Array[Dictionary] = _visible_items()
	if visible_items.is_empty():
		_note(content,"Nothing in this filter." if not run.items.is_empty() else "Find modules and one-use boosts in chests.")
		content.add_child(_button("Chests  ·  %d sealed" % run.chests.size(),open_panel.bind("loot",selected_cell),false,false,42,"gear:chests"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",9)
	content.add_child(grid)
	for item: Dictionary in visible_items:
		var data: Dictionary = item
		var card: Button = Card.new()
		card.configure(data, _selected_module_ids.has(str(data.id)) or str(data.id) == _armed_id, controller_mode, true, _recent_item_ids.has(str(data.id)))
		for text in card.find_children("*","Label",true,false):
			if text.text in ["A SELECT","A USE"]: text.text = _hint(text.text)
		card.pressed.connect(func():
			if str(data.get("type","")) == "consumable":
				_act("use_item",[data.id])
				return
			if run.towers.has(selected_cell):
				_toggle_module(str(data.id))
				return
			_armed_id = str(data.id)
			_message = ""
			item_armed.emit(_armed_id)
			if is_instance_valid(_scroll): _scroll.scroll_vertical = 0
			refresh(false)
		)
		grid.add_child(card)
	content.add_child(_button(("Hide" if _show_reserves else "Show") + " emergency seeds",func(): _show_reserves = not _show_reserves; refresh(),false,false,34,"bag:reserves"))
	if _show_reserves:
		_note(content,"Reserve seeds cost 6 credits each. Use them to add towers during battle. Wrong numbers add corruption.")
		var seed_grid := GridContainer.new()
		seed_grid.columns = 3
		seed_grid.add_theme_constant_override("h_separation",5)
		seed_grid.add_theme_constant_override("v_separation",5)
		content.add_child(seed_grid)
		for seed_number in range(1,10):
			var number: int = seed_number
			var buy := _button("%d · ×%d" % [number,int(run.inventory[number])],func(): _act("buy_seed",[number]),false,int(run.credits)<6,36,"seed:"+str(number))
			buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seed_grid.add_child(buy)

# A compact left-to-right distance strip, even when the route doubles back.
func _coverage_strip(content: VBoxContainer, zone: Dictionary) -> void:
	var lane := VBoxContainer.new()
	lane.add_theme_constant_override("separation",2)
	content.add_child(lane)
	var strip := Control.new()
	strip.name = "RouteCoverage"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size.y = 9
	strip.draw.connect(func():
		var w := strip.size.x
		strip.draw_rect(Rect2(0,0,w,9),LINE)
		for span: Vector2 in zone.bands:
			strip.draw_rect(Rect2(w*span.x,0,w*(span.y-span.x),9),MINT)
		for third in [1,2]:
			strip.draw_rect(Rect2(third*w/3.0-1,0,2,9),PANEL)
	)
	lane.add_child(strip)
	var labels := HBoxContainer.new()
	lane.add_child(labels)
	labels.add_child(_label("ENTRY",11,MUTED))
	var reach := _label("%.1f tiles in range" % zone.tiles if zone.tiles > 0.001 else "Out of range",13,MINT if zone.tiles > 0.001 else GOLD)
	reach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_child(reach)
	labels.add_child(_label("CORE",11,MUTED))

func _quick_fit(content: VBoxContainer, cell: int, zone: Dictionary) -> void:
	var choice := {}
	var tower: Dictionary = run.towers[cell]
	var stats: Dictionary = run.tower_stats(cell)
	var limits := {"frost":70.0/18.0,"gravity":0.8/0.14,"electric":6.0,"blast":3.0/0.35,"nova":2.5/0.20}
	var best := -INF
	for item: Dictionary in run.items:
		if item.type != "attachment": continue
		if float(stats.effects.get(item.kind,0)) >= float(limits.get(item.kind,INF)): continue
		var score := float(item.power)
		if item.kind == "range":
			if stats.range >= 4.75: continue
			var new_range := minf(4.75,float(stats.range) + .28 * float(item.power))
			var extra := StrategyFeedback.route_in_range(run.route,run.cell_position(cell),new_range) - float(zone.tiles)
			if extra <= .001 and run.phase != "solve": continue
			if run.phase != "solve": score += extra + (10.0 if zone.tiles <= .001 else 0.0)
		elif zone.tiles <= .001 and run.phase != "solve": continue
		elif run.phase != "solve" and item.kind in [["frost","gravity"],["electric","blast","nova"],["power","rapid"]][zone.role]:
			score += 0.4
		if score > best:
			choice = item
			best = score
	if choice.is_empty(): return
	var item_id := str(choice.id)
	var change := ModulePreview.compare(run,cell,-1,choice)
	var quick := _button("Quick Fit   ·   " + Card.effect_name(choice) + "\n" + change[0],func():
		if selected_cell != cell or not is_same(tower,run.towers.get(cell)): return
		if controller_workshop_cell >= 0 and not validate_controller_context(): return
		_act("equip_item",[cell,item_id])
		_focus_id("slot:%d" % mini(4,run.towers[cell].attachments.size()))
	,false,false,53,"gear:quick")
	quick.tooltip_text = str(choice.name) + " · " + str(choice.rarity).capitalize() + "\n" + Loot.description(choice)
	quick.add_theme_font_size_override("font_size",13)
	_selection_style(quick,true)
	content.add_child(quick)

func remember_loadout() -> void:
	var fitted := GearPlan.snapshot(run)
	if fitted.is_empty(): run.gear_presets.erase("previous")
	else: run.gear_presets["previous"] = fitted

func _plan_button() -> Button:
	if not _loadout_key.is_empty():
		return _button("Back to modules",_hide_plan,false,false,35,"plan:close")
	var button := _button("Loadouts",func(): _show_plan("previous" if run.gear_presets.has("previous") else "B" if run.gear_presets.has("B") and not run.gear_presets.has("A") else "A"),false,false,35,"plan:open")
	button.tooltip_text = "Preview and reuse your saved module placements in this run."
	_selection_style(button,run.gear_presets.has("previous"))
	return button

func _hide_plan() -> void:
	_loadout_key = ""
	_confirm_replace = false
	_message = ""
	refresh(false)
	_focus_id("plan:open")

func _show_plan(key: String, page: int = 0) -> void:
	_loadout_key = key
	_loadout_page = page
	_confirm_replace = false
	_message = ""
	refresh(false)
	if is_instance_valid(_scroll): _scroll.set_deferred("scroll_vertical",0)
	_focus_id("plan:slot:" + key)

func _write_plan(key: String) -> void:
	if key != _loadout_key or key not in ["A","B"]: return
	var fitted := GearPlan.snapshot(run)
	if fitted.is_empty(): return
	if run.gear_presets.has(key) and not _confirm_replace:
		_confirm_replace = true
		refresh(false)
		_focus_id("plan:cancel")
		return
	run.gear_presets[key] = fitted
	_confirm_replace = false
	_message = "Saved %d tower%s in loadout %s." % [fitted.size(),"" if fitted.size() == 1 else "s",key]
	changed.emit({"ok":true,"message":_message})
	_focus_id("plan:slot:" + key)

func _fit_plan(key: String, plan: Dictionary) -> void:
	if key != _loadout_key: return
	var result := GearPlan.install(run,key,plan)
	_message = result.message
	if result.ok:
		_selected_module_ids.clear()
		_armed_id = ""
		item_armed.emit("")
	changed.emit(result)
	_focus_id("plan:close" if result.ok else "plan:slot:" + key)

func _plan_panel(content: VBoxContainer) -> void:
	var key := _loadout_key
	var tabs := HBoxContainer.new()
	content.add_child(tabs)
	for id: String in ["previous","A","B"]:
		if id == "previous" and not run.gear_presets.has(id): continue
		var tab := _button("Previous" if id == "previous" else "Slot " + id, _show_plan.bind(id),false,false,40,"plan:slot:" + id)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_selection_style(tab, id == key)
		tabs.add_child(tab)
	if _confirm_replace:
		_note(content,"Replace loadout %s with the modules fitted on this board?" % key,GOLD)
		content.add_child(_button("Keep saved loadout",_show_plan.bind(key),false,false,42,"plan:cancel"))
		content.add_child(_button("Replace " + key,_write_plan.bind(key),false,false,42,"plan:replace"))
		return
	var plan := GearPlan.preview(run,key)
	var count: int = plan.available
	var can_equip: bool = run.phase in ["solve","prep","battle"] and count > 0
	if can_equip:
		_note(content,"Matches tower numbers first, then the same stretch of road. Fitted modules stay put.")
		content.add_child(_button("Fit %d of %d modules" % [count,plan.total],_fit_plan.bind(key,plan),true,false,44,"plan:fit"))
		var names := {}
		for item: Dictionary in run.items: names[int(item.id)] = Card.effect_name(item)
		var pages := ceili(plan.fits.size() / 3.0)
		_loadout_page = clampi(_loadout_page,0,pages-1)
		for fit: Dictionary in plan.fits.slice(3 * _loadout_page, 3 * _loadout_page + 3):
			var number := str(fit.digit) if fit.digit == fit.source else "%d → %d" % [fit.source,fit.digit]
			_section(content,"TOWER %s  ·  R%d C%d" % [number,fit.cell/9+1,fit.cell%9+1],"%s  %.1f tiles" % [GearPlan.ROLES[fit.role],fit.coverage])
			_note(content,"  ·  ".join(fit.ids.map(func(id): return names[id])),FAMILY_COLORS[fit.digit])
		# Keep a focusable control below every preview page. The final row
		# is reachable by D-pad even for long lists in a short viewport.
		if pages > 1:
			content.add_child(_button("Next towers   ·   %d / %d" % [_loadout_page + 1,pages],_show_plan.bind(key,(_loadout_page + 1) % pages),false,false,38,"plan:more"))
		elif key == "previous":
			content.add_child(_button("Back to modules",_hide_plan,false,false,38,"plan:done"))
	elif plan.total > 0:
		_note(content,"%d modules saved. Refitting needs loose modules and compatible towers with free sockets." % plan.total)
	else:
		_note(content,"Save your fitted modules for this run. You can preview where they fit before applying.")
	if key != "previous":
		var fitted := GearPlan.snapshot(run)
		content.add_child(_button("Save current board to " + key,_write_plan.bind(key),false,fitted.is_empty(),42,"plan:save"))
		if fitted.is_empty(): _note(content,"Fit a module on a tower to save its setup.",GOLD)


func _camp_reset() -> void:
	_camp_spin_open = false
	_show_odds = false
	_slot_result = {}
	_slot_animated = false

func _camp_initial_focus() -> String:
	if _camp_spin_open:
		if _slot_result.is_empty(): return "slot:odds"
		var reward: Dictionary = _slot_result.reward
		return "slot:reward" if reward.item != null or reward.chest != null else "slot:again"
	if run.phase == "loot":
		for kind in ["power", "salvage", "vitality"]:
			if run.credits >= run.passive_cost(kind): return "passive:" + kind
	return "slot:open"

func _camp_show_spin() -> void:
	if not _opened or current_panel != "camp" or run == null: return
	_camp_reset()
	_camp_spin_open = true
	_message = ""
	if is_instance_valid(_scroll): _scroll.scroll_vertical = 0
	# Enter on a free action. Another confirm can inspect odds but cannot spend.
	refresh(false)
	_focus_id("slot:odds")

func _camp_back() -> bool:
	if not _opened or current_panel != "camp" or not _camp_spin_open: return false
	if _show_odds:
		_camp_toggle_odds()
	else:
		_camp_reset()
		refresh(false)
		_focus_id("slot:open")
	return true

func _camp_toggle_odds() -> void:
	_show_odds = not _show_odds
	if is_instance_valid(_scroll): _scroll.scroll_vertical = 0
	refresh(false)
	_focus_id("slot:odds")

func _camp_panel(content: VBoxContainer) -> void:
	content.add_theme_constant_override("separation",8)
	if _camp_spin_open:
		_camp_spin_page(content)
		return
	_section(content,"RUN UPGRADES" if _portrait else "GUARANTEED","Until run ends")
	if run.phase != "loot":
		_note(content,"Spend credits after the wave.",GOLD)
	elif run.credits < mini(run.passive_cost("vitality"),mini(run.passive_cost("power"),run.passive_cost("salvage"))):
		_note(content,"Save credits for a run upgrade.",MUTED)
	for kind in ["power","salvage","vitality"]:
		_camp_choice(content,kind)
	_section(content,"OPTIONAL","Random reward")
	_camp_choice(content,"spin")

func _camp_choice(content: VBoxContainer, kind: String) -> void:
	var spin := kind == "spin"
	var level := int(run.passives.get(kind,0))
	var value := Loot.SLOT_COST if spin else int(run.passive_cost(kind))
	var enabled: bool = spin or (run.phase == "loot" and run.credits >= value)
	var titles := {"power":"Root reactor","salvage":"Salvage","vitality":"Living core","spin":"Lucky Spin"}
	var effects := {
		"power":"All towers · +%d%% → +%d%% base damage" % [level*9,(level+1)*9],
		"salvage":"Better chests and more chances for extra fragments.",
		"vitality":"Max core health %d → %d. Heal 4 now." % [run.max_health,run.max_health+4],
		"spin":"Check odds · %d credits per spin" % value,
	}
	var activate := _camp_show_spin if spin else _act.bind("buy_passive",[kind])
	var choice := _button("",activate,false,not enabled,74 if not _portrait else 86,"slot:open" if spin else "passive:"+kind)
	choice.tooltip_text = str(titles[kind]) + " · " + str(effects[kind])
	if not enabled:
		choice.tooltip_text += "\nAvailable after the wave." if run.phase != "loot" else "\nNeed %d more credits." % [value-run.credits]
	content.add_child(choice)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",8)
	choice.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 7
	row.offset_right = -8
	row.offset_top = 4
	row.offset_bottom = -5
	var art := CampArt.new()
	art.subject = kind
	art.custom_minimum_size = Vector2(44,44)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",2)
	row.add_child(words)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",4)
	words.add_child(line)
	var title := _label(titles[kind] if spin else "%s   Lv %d" % [titles[kind],level],14,TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(_label("View  ›" if spin else "%d credits" % value,12,MINT if spin else GOLD if enabled else MUTED))
	var effect := _label(effects[kind],13,Color("b9d0d7") if enabled else MUTED)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(effect)

func _camp_spin_page(content: VBoxContainer) -> void:
	_section(content,"PRIZE ODDS" if _show_odds else ("YOUR REWARD" if not _slot_result.is_empty() else "POSSIBLE PRIZES"),"Credits")
	if _show_odds:
		_camp_odds(content)
		return
	var result := not _slot_result.is_empty()
	var rewards: Dictionary = _slot_result.get("reward",{})
	var panel := _panel(Color("755d3c"))
	content.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",7)
	panel.add_child(stack)
	var reels := HBoxContainer.new()
	reels.add_theme_constant_override("separation",6)
	stack.add_child(reels)
	var symbols: Array = _slot_result.get("reels",["gear","credit","chest-common"])
	for i in range(3):
		var reel := _panel(Color("3a474b"))
		reel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reels.add_child(reel)
		var symbol := str(symbols[i])
		var tint := Loot.rarity_color(symbol.trim_prefix("chest-")) if symbol.begins_with("chest-") else GOLD
		if symbol == "gear":
			symbol = str(rewards.item.kind) if result else "rapid"
			tint = Color(Loot.KIND_COLORS.get(symbol,"74e0c3"))
		var art := _icon(symbol,tint,Vector2(41,43))
		reel.add_child(art)
		if result and not _slot_animated and not reduced_motion:
			art.modulate.a = 0.16
			art.create_tween().tween_property(art,"modulate:a",1.0,0.13).set_delay(0.08*i)
	if result:
		_slot_animated = true
		_camp_receipt(stack,content,rewards)
	else:
		_note(stack,"Win credits, a module or a sealed chest. You may get fewer credits back.",TEXT)
		if run.phase != "loot":
			_note(content,"Available after the wave.",GOLD)
		elif run.credits < Loot.SLOT_COST:
			var need := Loot.SLOT_COST - int(run.credits)
			_note(content,"Need %d more credit%s." % [need,"" if need == 1 else "s"],GOLD)
		content.add_child(_button("View odds",_camp_toggle_odds,false,false,42,"slot:odds"))
		var can_spin: bool = run.phase == "loot" and run.credits >= Loot.SLOT_COST
		content.add_child(_button("Spin for %d credits" % Loot.SLOT_COST,_spin,true,not can_spin,46,"slot:spin"))
	content.add_child(_button("Back to Camp",_camp_back,false,false,42,"slot:back"))

func _camp_receipt(stack: VBoxContainer, content: VBoxContainer, reward: Dictionary) -> void:
	var amount := int(_slot_result.credits)
	var net := int(_slot_result.net_credits)
	var receipt := "Spent %d   ·   Won %d   ·   Net %s%d" % [_slot_result.cost,amount,"+" if net > 0 else "",net]
	var status := _label(receipt,14,GOLD if net < 0 else MINT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(status)
	if reward.item != null:
		_note(stack,"%s added to Modules." % Card.effect_name(reward.item),TEXT)
		content.add_child(_button("View new module",_show_new_gear.bind([reward.item]),true,false,44,"slot:reward"))
	elif reward.chest != null:
		_note(stack,"%s chest added to Chests. Open with %d fragments." % [str(reward.chest.rarity).capitalize(),reward.chest.cost],TEXT)
		content.add_child(_button("View new chest",_camp_view_chest.bind(int(reward.chest.id)),true,false,44,"slot:reward"))
	else:
		_note(stack,"Credits added to your balance.",TEXT)
	content.add_child(_button("Spin options",_camp_show_spin,false,false,42,"slot:again"))

func _camp_view_chest(id: int) -> void:
	open_panel("loot",selected_cell)
	_loot_table.focus_chest(id)

func _camp_odds(content: VBoxContainer) -> void:
	content.add_child(_button("Back to Lucky Spin",_camp_toggle_odds,false,false,42,"slot:odds"))
	var odds := VBoxContainer.new()
	odds.add_theme_constant_override("separation",6)
	content.add_child(odds)
	var chest_units := 0
	var credits_units := 0
	for outcome in Loot.SLOT_TABLE:
		credits_units += int(outcome.units)*int(outcome.credits)
		if outcome.chest != "":
			chest_units += int(outcome.units)
			continue
		_camp_chance(odds,outcome.label,int(outcome.units))
	_camp_chance(odds,"10 credits + sealed chest",chest_units)
	_note(content,"Average payout %.1f credits per %d spent, plus any modules or chests." % [credits_units/1000.0,Loot.SLOT_COST],GOLD)
	_note(content,"Chests still need fragments. Odds per spin include 2% common, 1.5% uncommon, 1% rare, 0.4% epic and 0.1% legendary.")
	content.add_child(_button("Back to Lucky Spin",_camp_toggle_odds,false,false,42,"slot:odds_done"))

func _camp_chance(parent: VBoxContainer, prize: String, units: int) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var chance := _label("%d%%" % [units/10],14,MINT)
	chance.custom_minimum_size.x = 42
	row.add_child(chance)
	var label := _label(prize,14,TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)

func _mini_grid(content: VBoxContainer, heading: bool = true) -> void:
	var selected_family: int = int(run.towers[selected_cell].number) if run.towers.has(selected_cell) else 0
	if heading: _section(content, "MATCHING TOWERS" if selected_family > 0 else "YOUR TOWERS", "Gold: selected" if selected_family > 0 else _hint("A inspects") if controller_mode else "Tap to inspect")
	var center: CenterContainer = CenterContainer.new()
	content.add_child(center)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	center.add_child(grid)
	for i in range(81):
		var cell: int = i
		var occupied: bool = run.towers.has(cell)
		var number: int = int(run.board[cell]) if run.board.size() > cell else 0
		var button: Button = TowerDropButton.new()
		button.module_dropped.connect(func(item_id): _act("equip_item", [cell, item_id]))
		button.text = str(number) if number > 0 else "·"
		button.set_meta("focus_id", "cell:" + str(cell))
		button.custom_minimum_size = Vector2(27, 27)
		button.add_theme_font_size_override("font_size", 13)
		button.focus_mode = Control.FOCUS_ALL if occupied else Control.FOCUS_NONE
		button.disabled = not occupied
		button.tooltip_text = "Row %d, column %d%s" % [cell / 9 + 1, cell % 9 + 1, " · select tower" if occupied else ""]
		var color: Color = FAMILY_COLORS[number] if occupied else MUTED.darkened(0.3)
		var affected: bool = occupied and number == selected_family
		var selected: bool = occupied and cell == selected_cell
		var bg: Color = color.darkened(0.53 if affected else 0.83) if occupied else Color("0b1a24")
		var border: Color = GOLD if selected else color if affected else LINE
		if occupied:
			button.tooltip_text += " · Tower %d%s" % [number, " · included in this upgrade" if affected else ""]
		elif number > 0:
			button.tooltip_text += " · printed clue, not a tower"
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, _style(bg.lightened(0.08) if state == "hover" else bg, TEXT if state == "focus" else border, 3, 3 if selected else 2 if affected else 1, 0))
		button.add_theme_color_override("font_color", color)
		button.add_theme_color_override("font_disabled_color", Color("4d6670"))
		button.pressed.connect(func():
			if selected_cell != cell: _selected_module_ids.clear()
			selected_cell = cell
			cell_requested.emit(cell)
			if current_panel != "bag": current_panel = "tower"
			refresh()
		)
		grid.add_child(button)

func _open_chest(id) -> void:
	_ensure_loot_table()
	_loot_table.open_chest(id)

func _spin() -> void:
	if not _opened or current_panel != "camp" or not _camp_spin_open or _show_odds or not _slot_result.is_empty(): return
	if run.phase != "loot" or run.credits < Loot.SLOT_COST: return
	var result: Dictionary = run.spin_slots()
	_message = ""
	if bool(result.get("ok", false)):
		_slot_result = result.duplicate(true)
		_slot_animated = false
		_controller_focus_id = _camp_initial_focus()
	else: _message = str(result.get("message", ""))
	changed.emit(result)

func _act(method: String, args: Array = []) -> void:
	var result: Dictionary = run.callv(method, args)
	_message = str(result.get("message", ""))
	if method in ["equip_item", "swap_attachment"] and bool(result.get("ok", false)):
		_armed_id = ""
		_prune_selected_modules()
	changed.emit(result)

func _section(parent: VBoxContainer, title: String, detail: String = "") -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	parent.add_child(row)
	var mark := ColorRect.new()
	mark.color = MINT.darkened(0.28)
	mark.custom_minimum_size = Vector2(3,11)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var name_label: Label = _label(title, 11, MINT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(_label(detail, 11, MUTED))

func _note(parent: VBoxContainer, text_value: String, color: Color = MUTED) -> void:
	var label: Label = _label(text_value, 13, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(text_value: String, action: Callable, primary: bool = false, disabled_value: bool = false, height: int = 42, focus_id: String = "") -> Button:
	var button: Button = Button.new()
	button.text = text_value
	button.set_meta("focus_id", focus_id if not focus_id.is_empty() else "button:" + text_value)
	button.custom_minimum_size.y = height
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.disabled = disabled_value
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", INK if primary else TEXT)
	button.add_theme_color_override("font_hover_color", INK if primary else TEXT)
	button.add_theme_color_override("font_pressed_color", INK if primary else TEXT)
	button.add_theme_color_override("font_focus_color", INK if primary else TEXT)
	button.add_theme_color_override("font_disabled_color", Color("667b84"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var bg: Color = GOLD if primary else Color("152b36")
		var border: Color = Color("9c724b") if primary else Color("304955")
		if state == "hover":
			bg = bg.lightened(0.08)
			border = GOLD if primary else MINT.darkened(0.28)
		if state == "pressed": bg = bg.darkened(0.12)
		if state == "disabled":
			bg = Color("101e27")
			border = Color("21343e")
		var skin := _style(bg,border,6,1,6)
		skin.corner_detail = 1
		skin.border_width_bottom = 1 if state == "pressed" else 3
		button.add_theme_stylebox_override(state,skin)
	var focus := _style(Color.TRANSPARENT,MINT,6,2,6)
	focus.corner_detail = 1
	button.add_theme_stylebox_override("focus",focus)
	button.pressed.connect(action)
	return button

func _style(bg: Color, border: Color, radius: int, width: int, margin: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(width)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style

func _panel(border: Color) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var skin := _style(Color("101f29"),border,7,1,10)
	skin.corner_detail = 1
	skin.border_width_bottom = 3
	panel.add_theme_stylebox_override("panel",skin)
	return panel

func _icon(kind: String, color: Color, minimum: Vector2) -> Control:
	var icon: Control = Icon.new()
	icon.kind = kind
	icon.tint = color
	icon.custom_minimum_size = minimum
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL if minimum.x == 0 else Control.SIZE_SHRINK_CENTER
	return icon

func _stat(parent: HBoxContainer, title: String, value: String) -> void:
	var panel: PanelContainer = _panel(LINE)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	panel.add_child(box)
	box.add_child(_label(title, 9, MUTED))
	box.add_child(_label(value, 19, TEXT))

func _navigation_icon(kind: String, minimum: Vector2) -> Control:
	if kind == "tower": return _icon("power",GOLD,minimum)
	var icon := QuickIcon.new()
	icon.icon_kind = {"bag":"gear","loot":"chest","camp":"camp"}.get(kind,"gear")
	icon.custom_minimum_size = minimum
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _selection_style(control: Button, selected: bool, left_margin: int = 6) -> void:
	for state in ["normal","hover","pressed"]:
		var bg := Color("173a39") if selected else Color("101f2a")
		if state == "hover": bg = bg.lightened(0.06)
		if state == "pressed": bg = bg.darkened(0.08)
		var skin := _style(bg,MINT.darkened(0.22) if selected else LINE,4,1,5)
		skin.corner_detail = 1
		skin.border_width_bottom = 3 if selected else 1
		skin.content_margin_left = left_margin
		skin.content_margin_right = 4
		control.add_theme_stylebox_override(state,skin)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		control.add_theme_color_override(state,MINT if selected else MUTED)

func _style_scrollbar(bar: VScrollBar) -> void:
	var track := _style(Color("0a151e"),Color.TRANSPARENT,2,0,0)
	track.content_margin_left = 4
	track.content_margin_right = 4
	bar.add_theme_stylebox_override("scroll",track)
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		var handle := _style(Color("476569") if state == "grabber" else MINT.darkened(0.18),Color.TRANSPARENT,2,0,0)
		handle.content_margin_left = 4
		handle.content_margin_right = 4
		bar.add_theme_stylebox_override(state,handle)
