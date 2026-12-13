class_name DefenseDock
extends Control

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
var _loadout_key := ""
var _loadout_page := 0
var _confirm_replace := false

func _hint(text: String) -> String:
	return str(controller_hint.call(text)) if controller_hint.is_valid() else text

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
	_armed_id = ""

func open_controller_workshop(cell: int, focus_slot: int = -1) -> void:
	if not run._gear_phase() or not run.towers.has(cell): return
	pointer_socket_picker = false
	_set_workshop_target(cell)
	var used: int = run.towers[cell].attachments.size()
	var slot: int = focus_slot if focus_slot >= 0 and focus_slot < 5 else used
	_controller_focus_id = "slot:%d" % slot if slot < 5 else "close"
	open_panel("tower",cell,true)

func _open_socket_picker(cell: int, slot: int) -> void:
	if not run._gear_phase() or not run.towers.has(cell): return
	if not controller_context_active():
		_set_workshop_target(cell)
		pointer_socket_picker = true
	open_controller_picker(slot)

func open_controller_picker(slot: int) -> void:
	if not validate_controller_context(): return
	var used: int = run.towers[controller_workshop_cell].attachments.size()
	if slot < used or slot >= 5: return
	controller_picker_slot = slot
	_controller_picker_count = used
	var available := _controller_modules()
	_controller_focus_id = "item:" + str(available[0].id) if not available.is_empty() else "upgrade:back"
	open_panel("bag",controller_workshop_cell,true)

func controller_back() -> bool:
	if not _loadout_key.is_empty():
		if _confirm_replace: _show_plan(_loadout_key)
		else: _hide_plan()
		return true
	if not validate_controller_context(): return false
	if pointer_socket_picker: open_panel("tower",controller_workshop_cell)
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

func _choose_controller_module(item_id: String) -> void:
	if not validate_controller_context() or controller_picker_slot < 0: return
	var cell := controller_workshop_cell
	if run.towers[cell].attachments.size() != _controller_picker_count or _controller_picker_count >= 5:
		open_controller_workshop(cell)
		return
	var result: Dictionary = run.equip_item(cell,item_id)
	if result.ok:
		result.message = "%s fitted to tower %d (R%d C%d)." % [Card.effect_name(result.item),run.towers[cell].number,cell / 9 + 1,cell % 9 + 1]
	_message = str(result.get("message",""))
	changed.emit(result)
	if bool(result.get("ok",false)):
		if pointer_socket_picker: open_panel("tower",cell)
		else: controller_module_equipped.emit(cell)

func _controller_picker_panel(content: VBoxContainer) -> void:
	_note(content,"Fit a module to tower %d / R%d C%d" % [int(run.towers[controller_workshop_cell].number),controller_workshop_cell/9+1,controller_workshop_cell%9+1],MINT)
	if controller_mode and not pointer_socket_picker:
		_note(content,_hint("A fits a module. B returns to this tower. LB / RB choose another tower."))
	var back := _button("Back to tower",controller_back,false,false,42,"upgrade:back")
	content.add_child(back)
	var available := _controller_modules()
	if available.is_empty():
		_note(content,"No modules available. Open earned chests to find more. Single-use boosts cannot fill a socket.",GOLD)
		return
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
			if text.text == "A SELECT": text.text = _hint("A EQUIP")
			elif text.text == "DRAG / TAP": text.text = "EQUIP"
		card.pressed.connect(func(): _choose_controller_module(id))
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
	if not preserve_controller_context: cancel_controller_context()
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
	if selected_cell != cell: _selected_module_ids.clear()
	selected_cell = cell
	if _opened: refresh()

func clear_armed() -> void:
	_armed_id = ""
	_selected_module_ids.clear()
	if _opened: refresh()

func refresh(preserve_focus: bool = true) -> void:
	if not _opened or run == null: return
	_prune_selected_modules()
	if controller_workshop_cell >= 0 and not controller_context_active(): cancel_controller_context()
	_shell.set_meta("controller_module_picker",controller_picker_slot >= 0)
	_clear_family_preview()
	var old_scroll: int = _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	var restore_focus: bool = preserve_focus and is_instance_valid(focus_owner) and _shell.is_ancestor_of(focus_owner)
	var focus_id: String = str(focus_owner.get_meta("focus_id", "")) if restore_focus else ""
	var old_focus_index: int = _focusable_buttons().find(focus_owner) if restore_focus else -1
	if is_instance_valid(_loot_table):
		if _loot_table.get_parent() != self: _loot_table.reparent(self)
		_loot_table.hide()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var top: HBoxContainer = HBoxContainer.new()
	_body.add_child(top)
	var names: Dictionary = {"tower":"TOWER WORKSHOP", "bag":"GEAR", "loot":"CHESTS", "camp":"BASE CAMP"}
	var captions: Dictionary = {"tower":"BUILD YOUR FIREPOWER", "bag":"FIND YOUR NEXT UPGRADE", "loot":"SALVAGE RECOVERED", "camp":"BETWEEN SIEGES"}
	var heading := HBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation",8)
	top.add_child(heading)
	heading.add_child(_navigation_icon(current_panel,Vector2(34,38)))
	var heading_text := VBoxContainer.new()
	heading_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_text.add_theme_constant_override("separation",3)
	heading.add_child(heading_text)
	heading_text.add_child(_label(str(captions.get(current_panel,"LOADOUT")),9,MINT))
	var title: Label = _label(str(names.get(current_panel, "LOADOUT")), 17, TEXT)
	title.clip_text = true
	heading_text.add_child(title)
	var close_button: Button = _button(_hint("B") if controller_mode else "X", close_panel, false, false, 34, "close")
	close_button.custom_minimum_size = Vector2(34, 34)
	close_button.tooltip_text = _hint("Close panel · B / Escape")
	top.add_child(close_button)
	_focus_target = close_button
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	_body.add_child(tabs)
	tabs.visible = current_panel != "loot"
	for tab in ["tower", "bag", "loot", "camp"]:
		var tab_kind: String = str(tab)
		var text_value: String = str({"tower":"Tower", "bag":"Gear", "loot":"Chests", "camp":"Camp"}[tab_kind])
		var tab_button: Button = _button(text_value, func(): open_panel(tab_kind, selected_cell), tab_kind == current_panel, false, 32, "tab:" + tab_kind)
		tab_button.add_theme_font_size_override("font_size", 11)
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.custom_minimum_size.y = 38
		_selection_style(tab_button,tab_kind == current_panel,26)
		var tab_icon: Control = _navigation_icon(tab_kind,Vector2(20,20))
		tab_button.add_child(tab_icon)
		tab_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		tab_icon.position = Vector2(4,-10)
		tab_icon.size = Vector2(20,20)
		tabs.add_child(tab_button)
		if tab_kind == current_panel and current_panel != "loot": _focus_target = tab_button
	var bag_view := current_panel == "bag" and controller_picker_slot < 0
	if bag_view and not _loadout_key.is_empty(): title.text = "LOADOUTS"
	var money: HBoxContainer = HBoxContainer.new()
	_body.add_child(money)
	var credits: Label = _label("%d CREDITS" % int(run.credits), 13, GOLD)
	credits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money.add_child(credits)
	if bag_view and not _portrait:
		# The main HUD still shows both currencies.
		money.add_child(_plan_button())
	else:
		money.add_child(_label("%d FRAGMENTS" % int(run.fragments), 12, Color("b6a4ed")))
	if _portrait and current_panel != "loot":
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
		_focus_id("slot:spin")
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
		_note(content, "Select a tower on the board or the mini grid to inspect it.")
		_mini_grid(content)
		return
	var tower: Dictionary = run.towers[selected_cell]
	var number: int = int(tower.number)
	var stats: Dictionary = run.tower_stats(selected_cell)
	var hero := _panel(FAMILY_COLORS[number].darkened(0.6))
	content.add_child(hero)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation",10)
	hero.add_child(title_row)
	var icon: Control = _icon("power", FAMILY_COLORS[number], Vector2(48,56))
	title_row.add_child(icon)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation",4)
	title_row.add_child(title_box)
	title_box.add_child(_label("TOWER %d" % number,22,TEXT))
	title_box.add_child(_label("LEVEL %d  /  R%d · C%d" % [int(stats.get("level",1)),selected_cell/9+1,selected_cell%9+1],11,FAMILY_COLORS[number]))
	var stats_row: HBoxContainer = HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 6)
	content.add_child(stats_row)
	_stat(stats_row, "DAMAGE", "%.0f" % float(stats.get("damage", 0)))
	_stat(stats_row, "FIRE / SEC", "%.1f" % (1.0 / maxf(0.05, float(stats.get("interval", 1)))))
	_stat(stats_row, "RANGE", "%.1f" % float(stats.get("range", 0)))
	var attachments: Array = tower.get("attachments", [])
	var zone := GearPlan.coverage(run, selected_cell, stats.range)
	if run.phase != "solve": _coverage_strip(content, zone)
	_section(content, "MODULE SOCKETS", "%d / 5 fitted" % attachments.size())
	_socket_strip(content, selected_cell)
	if attachments.size() == 5: _note(content, "Full. Select a fitted module to return it to Gear.")
	elif not run.items.any(func(item): return item.type == "attachment"):
		_note(content, "No spare modules. Open a chest or remove one from another tower.", GOLD)
	else:
		_quick_fit(content, selected_cell, zone)
		_note(content, "Choose + for all modules. Select a fitted one to remove it.")
	_section(content, "TARGET PRIORITY", "IN RANGE")
	var priority: String = str(tower.get("target_priority","first"))
	var target_row := HBoxContainer.new()
	target_row.add_theme_constant_override("separation",4)
	content.add_child(target_row)
	var descriptions := {"first":"First: nearest the exit.","strongest":"Strongest: highest current health.","nearest":"Nearest: closest to this tower."}
	for mode: String in ["first","strongest","nearest"]:
		var target_mode: String = mode
		var target_cell: int = selected_cell
		var choice := _button(mode.capitalize(),func(): _act("set_target_priority",[target_cell,target_mode]),false,false,44,"target:"+mode)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.tooltip_text = str(descriptions[mode])
		choice.set_meta("selected_priority",priority == mode)
		_selection_style(choice,priority == mode,6)
		target_row.add_child(choice)
	_note(content,"First = nearest exit\nStrongest = highest current HP\nNearest = closest to this tower")
	var cost: int = int(run.upgrade_cost(selected_cell))
	var cell: int = selected_cell
	var upgrade_preview: Dictionary = StrategyFeedback.upgrade(run,cell)
	_note(content,"Damage per hit: %.1f -> %.1f\nThis tower upgrade lasts for this board." % [float(upgrade_preview.before),float(upgrade_preview.after)],MINT)
	content.add_child(_button("Upgrade this tower   ·   %d" % cost, func(): _act("upgrade_tower", [cell]), true, int(run.credits) < cost, 42, "upgrade:tower"))
	var family_cost: int = int(run.family_upgrade_cost(number))
	var family_count: int = _family_tower_count(number)
	_section(content, "NUMBER %d UPGRADE" % number, "LEVEL %d → %d" % [int(run.family_levels[number]), int(run.family_levels[number]) + 1])
	var family_button: Button = _button("Upgrade all %ds · %d %s\n%d credits" % [number, family_count, "tower" if family_count == 1 else "towers", family_cost], func(): _act("upgrade_family", [number]), false, int(run.credits) < family_cost, 58, "upgrade:family")
	family_button.tooltip_text = "Upgrades your %d towers numbered %d and every %d tower you plant later in this run. Fixed clues are not towers." % [family_count, number, number]
	family_button.mouse_entered.connect(func(): _preview_family(number, false, true))
	family_button.mouse_exited.connect(func(): _preview_family(number, false, false))
	family_button.focus_entered.connect(func(): _preview_family(number, true, true))
	family_button.focus_exited.connect(func(): _preview_family(number, true, false))
	content.add_child(family_button)
	_note(content,"+%.1f combined damage per volley across %d current towers. Range and fire rate stay the same." % [float(upgrade_preview.total_gain),int(upgrade_preview.count)],MINT)
	_note(content, "Highlighted: your %d towers. Future %ds get this upgrade too." % [number, number], FAMILY_COLORS[number])
	_mini_grid(content)

func _socket_strip(content: VBoxContainer, cell: int) -> void:
	var tower: Dictionary = run.towers[cell]
	var attachments: Array = tower.get("attachments", [])
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",5)
	content.add_child(strip)
	for i in range(5):
		var slot: int = i
		var filled: bool = slot < attachments.size()
		var socket := TowerDropButton.new()
		socket.custom_minimum_size = Vector2(45,64)
		socket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		socket.set_meta("focus_id","slot:" + str(slot))
		socket.focus_mode = Control.FOCUS_ALL
		socket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var tint: Color = Loot.rarity_color(str(attachments[slot].get("rarity","common"))) if filled else MINT if not _armed_id.is_empty() else LINE
		for state in ["normal","hover","pressed","focus"]:
			socket.add_theme_stylebox_override(state,_style(Color("122b35") if filled else Color("081923"),TEXT if state == "focus" else tint,6,2 if state == "focus" else 1,0))
		if filled:
			var module: Dictionary = attachments[slot]
			var visual: Control = _icon(str(module.kind),Color(str(module.color)),Vector2.ZERO)
			visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			socket.add_child(visual)
			socket.tooltip_text = Card.effect_name(module) + "\n" + Card._short_stat(module) + "\nSelect to remove · drag another module here to swap"
			socket.pressed.connect(func():
				if controller_context_active(): _controller_focus_id = "slot:%d" % (run.towers[cell].attachments.size()-1)
				_act("unequip_item",[cell,slot])
			)
		else:
			socket.text = "+"
			socket.add_theme_font_size_override("font_size",22)
			socket.add_theme_color_override("font_color",MINT if not _armed_id.is_empty() else MUTED)
			socket.tooltip_text = "Choose a module for this tower. %d of 5 sockets free." % (5-attachments.size())
			socket.pressed.connect(func():
				if not _armed_id.is_empty(): _act("equip_item",[cell,_armed_id])
				else: _open_socket_picker(cell,slot)
			)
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
	footer.add_child(_label("%d selected · %d empty slots" % [count, free], 16 if _portrait else 14, MINT))
	var install := _button((_hint("Y") + " · " if controller_mode else "") + "Install selected", install_selected_modules, true, count == 0 or count > free, 44, "attach:selected")
	footer.add_child(install)

func _toggle_module(id: String) -> void:
	if _selected_module_ids.has(id):
		_selected_module_ids.erase(id)
	else:
		var free: int = 5 - run.towers[selected_cell].attachments.size()
		if _selected_module_ids.size() >= free:
			_message = "This tower has %d empty slots. Deselect a module to change your choices." % free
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
		_note(content, "Select several modules, then install them together on this tower.")
		var count: int = _selected_module_ids.size()
		if used >= 5: _note(content, "All five slots are full. Select a fitted module above to remove it.", GOLD)
		if count > 0:
			_note(content, "%d selected across all filters" % count, MINT)
			content.add_child(_button("Clear selection", func(): _selected_module_ids.clear(); refresh(), false, false, 32, "gear:cancel"))
	else:
		var chosen: Dictionary = _selected_module()
		if not chosen.is_empty():
			_note(content, Card.effect_name(chosen) + " · select a tower to attach it.", MINT)
			content.add_child(_button("Cancel selection", func(): _armed_id = ""; item_armed.emit(""); refresh(), false, false, 32, "gear:cancel"))
		else:
			_note(content, "Select a tower first to fit several modules at once. You can also drag modules onto towers.")
	if run.mode != "freeplay": _note(content, "Gear returns after each wave. Loadouts can refit your next board.")
	for entries in [
		[["all", "All"], ["attack", "Attack"], ["support", "Support"], ["items", "Boosts"]],
		[["slow", "Slow"], ["range", "Range"], ["damage", "Damage"], ["speed", "Speed"]]
	]:
		var filters := HBoxContainer.new()
		filters.add_theme_constant_override("separation", 3)
		content.add_child(filters)
		for entry in entries:
			var key: String = entry[0]
			var filter := _button(entry[1], func(): _set_bag_filter(key), _bag_filter == key, false, 32, "filter:" + key)
			filter.add_theme_font_size_override("font_size", 11)
			_selection_style(filter, _bag_filter == key)
			filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			filters.add_child(filter)
	var visible_items: Array[Dictionary] = _visible_items()
	_section(content,"YOUR GEAR" if _bag_filter != "items" else "SINGLE-USE BOOSTS", "%d items" % visible_items.size())
	if visible_items.is_empty(): _note(content,"No gear in this category. Try another filter or open a chest.")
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
	lane.add_theme_constant_override("separation",4)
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
	var best := -INF
	for item: Dictionary in run.items:
		if item.type != "attachment": continue
		var score := float(item.power)
		if item.kind == "range":
			var new_range := minf(4.75,float(run.tower_stats(cell).range) + .28 * float(item.power))
			var extra := StrategyFeedback.route_in_range(run.route,run.cell_position(cell),new_range) - float(zone.tiles)
			if extra <= .001: continue
			score += extra + (10.0 if zone.tiles <= .001 else 0.0)
		elif zone.tiles <= .001 and run.phase != "solve": continue
		elif item.kind in [["frost","gravity"],["electric","blast","nova"],["power","rapid"]][zone.role]:
			score += 0.4
		if score > best:
			choice = item
			best = score
	if choice.is_empty(): return
	var item_id := str(choice.id)
	var quick := _button("Fit " + Card.effect_name(choice) + "\n" + _effect_preview(choice,cell),func():
		if selected_cell != cell or not run.towers.has(cell): return
		if controller_workshop_cell >= 0 and not validate_controller_context(): return
		_act("equip_item",[cell,item_id])
		_focus_id("slot:%d" % run.towers[cell].attachments.size() if run.towers[cell].attachments.size() < 5 else "close")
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
		return _button("Back to gear",_hide_plan,false,false,35,"plan:close")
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
		_note(content,"Matches tower numbers first, then the same stretch of road. Fitted gear stays put.")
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
			content.add_child(_button("Back to gear",_hide_plan,false,false,38,"plan:done"))
	elif plan.total > 0:
		_note(content,"%d modules saved. Refitting needs loose modules and compatible towers with free sockets." % plan.total)
	else:
		_note(content,"Save your fitted modules for this run. You can preview where they fit before applying.")
	if key != "previous":
		var fitted := GearPlan.snapshot(run)
		content.add_child(_button("Save current board to " + key,_write_plan.bind(key),false,fitted.is_empty(),42,"plan:save"))
		if fitted.is_empty(): _note(content,"Fit a module on a tower to save its setup.",GOLD)

func _effect_preview(item: Dictionary, cell: int) -> String:
	var stats: Dictionary = run.tower_stats(cell)
	var power: float = float(item.get("power",1))
	var effects: Dictionary = stats.effects
	match str(item.kind):
		"power":
			var before: float = float(stats.damage)
			var after: float = before * (1.0 + .25 * (float(effects.get("power",0))+power)) / (1.0 + .25 * float(effects.get("power",0)))
			return "Bolt damage: %.1f → %.1f" % [before,after]
		"rapid":
			var before: float = float(stats.attack_speed)
			var after: float = before * (1.0 + .20 * (float(effects.get("rapid",0))+power)) / (1.0 + .20 * float(effects.get("rapid",0)))
			return "Shots / sec: %.1f → %.1f" % [before,after]
		"range":
			var radius: float = float(stats.range)
			var after := minf(4.75, radius + .28 * power)
			if run.phase != "solve":
				var center: Vector2 = run.cell_position(cell)
				return "Route: %.1f → %.1f tiles" % [StrategyFeedback.route_in_range(run.route,center,radius), StrategyFeedback.route_in_range(run.route,center,after)]
			return "Range: %.2f → %.2f cells" % [radius,after]
	return Card._short_stat(item)


func _camp_panel(content: VBoxContainer) -> void:
	_section(content, "SALVAGE SLOTS", "10 credits / spin")
	var slot_box: PanelContainer = _panel(Color("574835"))
	content.add_child(slot_box)
	var slot_content: VBoxContainer = VBoxContainer.new()
	slot_content.add_theme_constant_override("separation", 9)
	slot_box.add_child(slot_content)
	var reels: HBoxContainer = HBoxContainer.new()
	reels.add_theme_constant_override("separation", 6)
	slot_content.add_child(reels)
	var symbols: Array = _slot_result.get("reels", ["gear", "credit", "chest-common"])
	for i in range(3):
		var reel: PanelContainer = _panel(Color("3a474b"))
		reel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reels.add_child(reel)
		var symbol: String = str(symbols[i]) if i < symbols.size() else "gear"
		var rarity: String = symbol.trim_prefix("chest-") if symbol.begins_with("chest-") else "common"
		var color: Color = Loot.rarity_color(rarity) if symbol.begins_with("chest") else GOLD
		var icon: Control = _icon(symbol, color, Vector2(40, 58))
		reel.add_child(icon)
		if not _slot_result.is_empty() and not _slot_animated:
			icon.modulate.a = 0.15
			var tween: Tween = create_tween()
			tween.tween_interval(0.18 + float(i) * 0.15)
			tween.tween_property(icon, "modulate:a", 1.0, 0.28)
	if not _slot_result.is_empty():
		_slot_animated = true
		_note(slot_content, str(_slot_result.get("message", _slot_result.get("label", "Reward added to Gear."))), MINT)
	var can_spin: bool = int(run.credits) >= Loot.SLOT_COST and str(run.phase) == "loot"
	slot_content.add_child(_button("Spin · 10 credits", _spin, true, not can_spin, 44, "slot:spin"))
	if str(run.phase) != "loot":
		_note(slot_content, "Slots open after the wave. Finish this battle to spin.", GOLD)
	elif int(run.credits) < Loot.SLOT_COST:
		_note(slot_content, "Need %d more credits to spin." % (Loot.SLOT_COST - int(run.credits)), GOLD)
	else:
		_note(slot_content, "Ready to spin · %d credits available" % int(run.credits), MINT)
	_note(content, "Every spin gives a reward. If you get fewer than 10 credits back, you also get a common module.", GOLD)
	content.add_child(_button("Hide odds" if _show_odds else "View odds", func(): _show_odds = not _show_odds; refresh(), false, false, 32, "slot:odds"))
	if _show_odds:
		_note(content, "25%: common module\n20%: 5 credits + common module\n25%: 10 credits\n20%: 20 credits\n5%: 30 credits\n5%: sealed chest + 10 credits\n\nAverage return: 9.5 credits per 10-credit spin, plus gear or chests. Chest rewards still need fragments to open.")
	if str(run.phase) != "loot": _note(content, "Camp purchases and slots open after each wave.", GOLD)

	_note(content, "These upgrades last for the rest of this run.")
	_section(content, "RUN UPGRADES", "Lasts for this run")
	var definitions: Array[Dictionary] = [
		{"id":"power", "name":"Root reactor", "detail":"+9% base bolt damage per level, for every tower", "icon":"power"},
		{"id":"salvage", "name":"Salvage drone", "detail":"Better chest rarity and a chance for extra fragments", "icon":"rapid"},
		{"id":"vitality", "name":"Living core", "detail":"+4 maximum core health; repairs 4 health now", "icon":"repair"}
	]
	for entry in definitions:
		var kind: String = str(entry.id)
		var cost: int = int(run.passive_cost(kind))
		var level: int = int(run.passives.get(kind, 0))
		var row: PanelContainer = _panel(LINE)
		content.add_child(row)
		var box: VBoxContainer = VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		row.add_child(box)
		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation",8)
		box.add_child(title_row)
		title_row.add_child(_icon(str(entry.icon),MINT if kind != "vitality" else GOLD,Vector2(38,42)))
		var titles := VBoxContainer.new()
		titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(titles)
		titles.add_child(_label("LEVEL %02d" % level,10,MINT))
		var title := _label(str(entry.name),16,TEXT)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		titles.add_child(title)
		_note(box, str(entry.detail))
		box.add_child(_button("Improve   ·   %d" % cost, func(): _act("buy_passive", [kind]), false, int(run.credits) < cost or str(run.phase) != "loot", 34, "passive:" + kind))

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
	var result: Dictionary = run.spin_slots()
	_message = ""
	if bool(result.get("ok", false)):
		_slot_result = result.duplicate(true)
		_slot_animated = false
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
