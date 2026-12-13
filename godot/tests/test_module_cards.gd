extends SceneTree
## Test actual text shaping in the workshop's two-column grid. Every tile is
## one drag target. New, selected and focused states must coexist.
const Card = preload("res://scripts/item_card.gd")
const Loot = preload("res://scripts/loot.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func exercise() -> void:
	root.size = Vector2i(1280,800)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2046
	for width in [127, 133, 198, 260]:
		var cards: Array[Card] = []
		for kind: String in Loot.NAMES:
			var boost := not Loot.ATTACHMENTS.has(kind)
			var item := Loot.make_item(rng, "uncommon" if boost else "legendary", 50, cards.size() + 1, kind)
			var card := Card.new()
			card.configure(item, false, true, true, true)
			root.add_child(card)
			card.size = Vector2(width,card.custom_minimum_size.y)
			for label in card.find_children("*","Label",true,false):
				if label.text == "A SELECT": label.text = "Start SELECT"
				if width >= 198: label.add_theme_font_size_override("font_size",16)
			cards.append(card)
		for i in 3: await process_frame
		for card in cards:
			var kind: String = card.item.kind
			var boost: bool = card.item.type == "consumable"
			var rect := Rect2(Vector2.ZERO,card.size)
			var labels: Array[String] = []
			check(Card.effect_name(card.item) == Loot.EFFECT_NAMES[kind], "Shared effect name for "+kind)
			check(card.tooltip_text.begins_with(Loot.EFFECT_NAMES[kind]+"\n"), "Tooltip uses the same name for "+kind)
			check(card.get_meta("focus_id") == "item:" + str(card.item.id), "Stable ID for "+kind)
			check(card.size.y <= 174 and card.size.x <= width, "Tile fits the grid for "+kind)
			for child in card.get_children():
				check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Decoration does not intercept drag for "+kind)
				check(rect.encloses(child.get_rect()), "Decoration fits the card for "+kind)
				if not child is Label: continue
				labels.append(child.text)
				var font: Font = child.get_theme_font("font")
				var natural: float = font.get_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,-1,child.get_theme_font_size("font_size")).x
				check(child.get_visible_line_count() == child.get_line_count(), "%d px, %s of %s lines fit for %s" % [width,child.get_visible_line_count(),child.get_line_count(),child.text])
				if child.autowrap_mode == TextServer.AUTOWRAP_OFF:
					check(natural <= child.size.x, "No horizontal clipping for "+child.text)
			check(labels.has(Card.effect_name(card.item)) and labels.has("NEW"), "New and effect visible for "+kind)
			if boost:
				check(labels.has("One-use boost") and labels.has("A USE"), "Boost is consumable for "+kind)
				check(card._get_drag_data(Vector2.ZERO) == null, "Boost cannot be fitted for "+kind)
			else:
				check(labels.has("Legendary module") and labels.has("Start SELECT"), "Module supports remapping for "+kind)
				card.configure(card.item, true, true, true, true)
				check(card.find_children("*","Label",true,false).any(func(t): return t.text == "SELECTED"), "Selected still readable for "+kind)
				var focused: StyleBoxFlat = card.get_theme_stylebox("focus")
				var idle: StyleBoxFlat = card.get_theme_stylebox("normal")
				check(focused.border_color != idle.border_color, "Focus stays distinct from selection for "+kind)
			card.queue_free()
	print("MODULE_CARDS_%s %d checks / %d failures" % ["PASS" if not failures else "FAIL",checks,failures])
	quit(1 if failures else 0)
