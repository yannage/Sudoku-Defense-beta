class_name DefenseItemCard
extends Button

const Icon = preload("res://scripts/voxel_icon.gd")
const Loot = preload("res://scripts/loot.gd")
const DragIcon = preload("res://scripts/gear_drag_icon.gd")
var item: Dictionary = {}
var armed: bool = false

const EFFECT_NAMES: Dictionary = {"rapid":"Rapid fire", "electric":"Chain lightning", "frost":"Frost bolts", "blast":"Explosive bolts", "venom":"Poison bolts", "range":"Long range", "power":"Heavy bolts", "gravity":"Gravity pull", "nova":"Nova pulse", "overclock":"Fire-rate boost", "overcharge":"Damage boost", "freeze":"Slow field", "repair":"Core repair"}
var tile_mode: bool = false

# Boosts are spent once. Give them a corked bottle silhouette instead of
# the reusable module's three-pin base, even when both effects are blue.
class BoostIcon extends Icon:
	func _draw() -> void:
		var unit := minf(size.x, size.y) / 48.0
		if unit <= 0: return
		draw_set_transform(size * 0.5, 0, Vector2.ONE * unit)
		var glass := Color("9bced6")
		_cube(Vector2(0, 15), 11, 3, glass.darkened(.46))
		_cube(Vector2(0, 12), 13, 14, tint)
		_cube(Vector2(0, -2), 13, 3, glass)
		_cube(Vector2(0, -5), 6, 7, glass.darkened(.18))
		_cube(Vector2(0, -12), 7, 3, Color("f9c27d"))
		_cube(Vector2(0, -15), 5, 4, Color("ab7443"))
		draw_rect(Rect2(-11, -1, 2, 8), Color(1,1,1,.65))
		if kind == "repair":
			draw_rect(Rect2(4, 5, 7, 3), Color.WHITE)
			draw_rect(Rect2(6, 3, 3, 7), Color.WHITE)
		else:
			for p: Vector2 in [Vector2(8,3), Vector2(4,10), Vector2(-4,8)]:
				_cube(p, 1.7, 2, tint.lightened(.64))


func configure(data: Dictionary, is_armed: bool = false, controller_mode: bool = false, as_tile: bool = false, is_new: bool = false) -> void:
	item = data
	armed = is_armed
	tile_mode = as_tile
	set_meta("focus_id", "item:" + str(data.get("id", "")))
	custom_minimum_size = Vector2(0, 170 if as_tile else 104)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var boost: bool = str(item.get("type","")) == "consumable"
	var category := "Single-use boost" if boost else "Reusable tower module"
	tooltip_text = str(item.get("name", "")) + "\n" + category + " · " + str(item.get("rarity", "common")).capitalize() + "\n" + Loot.description(item)
	var rarity: String = str(item.get("rarity", "common"))
	var color: Color = Loot.rarity_color(rarity)
	var accent := Color("ffc184") if boost else Color("74e0c3")
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("193f40") if armed else Color("102431")
		if state == "hover": style.bg_color = style.bg_color.lightened(.08)
		if state == "pressed": style.bg_color = Color("0b1c27")
		if state == "focus": style.bg_color = Color.TRANSPARENT
		style.border_color = accent if armed else Color(color, 0.42)
		if state == "hover": style.border_color = accent.lightened(.3)
		if state == "focus": style.border_color = Color("f1fffa")
		style.set_border_width_all(3 if state == "focus" else (2 if armed else 1))
		style.border_width_bottom = 2 if state == "pressed" else 4
		style.set_corner_radius_all(5)
		style.shadow_color = Color(0,0,0,0.30)
		style.shadow_size = 1 if state in ["pressed","focus"] else 4
		style.shadow_offset = Vector2(0,1 if state == "pressed" else 3)
		add_theme_stylebox_override(state, style)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var visual: Control = BoostIcon.new() if boost else Icon.new()
	visual.kind = str(item.get("kind", "gear"))
	visual.tint = Color(str(Loot.KIND_COLORS.get(visual.kind, "6ce3c5")))
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.custom_minimum_size = Vector2(47,47)
	add_child(visual)
	var action_hint: String = "A USE" if controller_mode else "USE"
	if not boost:
		action_hint = "SELECTED" if armed else ("A SELECT" if controller_mode else "DRAG / TAP")
	if as_tile:
		visual.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		visual.position = Vector2((size.x - 47) * .5, 4)
		visual.size = Vector2(47,47)
		# Keep rows aligned between cards even when the stat wraps. The dock
		# replaces the last label with the actual remapped button name.
		_tile_line(effect_name(item), 15, Color("f1fbf7"), 51, 23)
		var detail := _tile_line(_short_stat(item), 13, Color("c8dfeb"), 74, 46)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_theme_constant_override("line_spacing",0)
		var tag := "One-use boost" if boost else rarity.capitalize() + " module"
		_tile_line(tag, 12, color, 120, 23)
		_tile_line(action_hint, 13, Color("082129") if armed else accent, 143, 23)
		if is_new:
			var badge := _text("NEW",11,Color("102431"))
			badge.name = "NewBadge"
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			badge.position = Vector2(6,7)
			badge.size = Vector2(37,18)
			var background := StyleBoxFlat.new()
			background.set_content_margin_all(0)
			background.bg_color = Color("ffda8d")
			background.set_corner_radius_all(3)
			badge.add_theme_stylebox_override("normal", background)
			add_child(badge)
	else:
		visual.position = Vector2(8,22)
		visual.size = Vector2(60,60)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 76
		box.offset_right = -9
		box.offset_top = 8
		box.offset_bottom = -10
		box.add_child(_text(effect_name(item),17,Color("eef8f4")))
		var detail := _text(_short_stat(item),13,Color("c8dfeb"))
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(detail)
		box.add_child(_text(("NEW · " if is_new else "") + rarity.to_upper() + "  ·  " + action_hint, 12, color))
	queue_redraw()

func _tile_line(value: String, font_size: int, color: Color, top: int, height: int) -> Label:
	var label := _text(value,font_size,color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + height
	label.offset_left = 5
	label.offset_right = -5
	return label

func _text(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func effect_name(data: Dictionary) -> String:
	return str(EFFECT_NAMES.get(str(data.get("kind", "")), "Module"))

func _get_drag_data(_at_position: Vector2) -> Variant:
	if str(item.get("type", "")) != "attachment": return null
	# Keep the cursor hotspot and destination tower uncovered. The root has no
	# panel or text; its small child token is offset from the actual drop point.
	var preview := Control.new()
	preview.name = "CompactGearDrag"
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.focus_mode = Control.FOCUS_NONE
	var icon: Control = DragIcon.new()
	icon.configure(item)
	var pointer: Vector2 = get_global_mouse_position()
	var bounds: Vector2 = get_viewport_rect().size
	icon.position = Vector2(-72 if pointer.x > bounds.x-76 else 16,14 if pointer.y < 68 else -62)
	preview.add_child(icon)
	set_drag_preview(preview)
	return {"type":"attachment", "item_id":str(item.get("id", "")), "kind":str(item.get("kind", "")), "color":str(item.get("color", "6ce3c5"))}

func _draw() -> void:
	if item.is_empty(): return
	var color: Color = Loot.rarity_color(str(item.get("rarity", "common")))
	var accent := Color("ffc184") if item.get("type") == "consumable" else Color("74e0c3")
	if not tile_mode:
		draw_rect(Rect2(3,7,3,size.y-14),color)
		return
	# Color and shape both communicate the selection. Keyboard focus always
	# uses the same bright outline, independent of rarity or selected state.
	var center := Vector2(roundf(size.x*.5),27)
	draw_circle(center,26,Color(color,.065))
	for i in Loot.rarity_index(str(item.get("rarity","common"))) + 1:
		draw_rect(Rect2(size.x - 12, 10 + 6*i, 5, 4), color)
	draw_rect(Rect2(4,143,size.x - 8,23), accent if armed else Color(accent,.10))
	if armed:
		var p := Vector2(size.x-15,48)
		draw_polyline(PackedVector2Array([p+Vector2(-6,-1),p+Vector2(-2,3),p+Vector2(5,-5)]),accent,3)

static func _short_stat(data: Dictionary) -> String:
	var p: float = float(data.get("power", 1.0))
	match str(data.get("kind", "")):
		"rapid": return "+%d%% fire rate" % roundi(p * 20)
		"electric": return "Chain to %d more targets" % mini(7, 1 + floori(p))
		"frost": return "%d%% slow · 2 sec" % roundi(minf(70, p * 18))
		"blast": return "%d%% bolt damage as splash" % roundi(minf(300, p * 35))
		"venom": return "%d%% bolt damage/s for 3s" % roundi(p * 30)
		"range": return "+%.2f cells of range" % (p * 0.28)
		"power": return "+%d%% bolt damage" % roundi(p * 25)
		"gravity": return "Pull back %.2f cells" % minf(0.8, p * 0.14)
		"nova": return "%d%% bolt damage as pulse" % roundi(minf(250, p * 20))
		"overclock": return "All towers: 2× fire rate · 20 sec"
		"overcharge": return "All towers: +60% damage · 20 sec"
		"freeze": return "All enemies: 60% slow · 12 sec"
		"repair": return "Restore up to 10 core health"
	return "Uses 1 module slot"
