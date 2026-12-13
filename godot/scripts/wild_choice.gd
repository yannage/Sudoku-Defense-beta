extends Button
## Prepare actions sit beside Bloom. Tapping a switch never starts combat.
const Medal = preload("res://scripts/wild_medal.gd")
const WildSkin = preload("res://scripts/ui_skin.gd")
var rush := false
var armed := false
var shape := 0
var chord := ""

func _init(is_rush := false) -> void:
	rush = is_rush
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	WildSkin.button(self)
	_surface()

func _surface() -> void:
	var base := Color("44301c") if armed else Color("192932") if rush else Color("143432")
	var border := Color("ffc75f") if armed else Color("557580") if rush else Color("518f7a")
	for key in ["normal","hover","pressed","disabled"]:
		var fill := base.lightened(.10) if key == "hover" else base.darkened(.17) if key == "pressed" else base
		add_theme_stylebox_override(key,WildSkin.panel(fill,border.lightened(.27) if key == "hover" else border,6,6,false))

func present(run, can_choose: bool, key: String) -> void:
	chord = key
	shape = run.bloom_shape
	if armed != (rush and run.overgrowth):
		armed = not armed
		_surface()
	disabled = not can_choose
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	if rush:
		tooltip_text = "Overgrowth   ·   %s\nOne rush. Each leak deals +1 damage. Non-boss enemies move 20%% faster.\nGold for no damage, silver for 1–3, bronze for 4 or more.\nToggle before launch with %s." % ["ON" if armed else "OFF",key]
	else:
		tooltip_text = "Change Bloom shape   ·   %s\nBox roots a group. Row hits harder. Column slows longer.\nAim at a tower first to center the shape near it." % key
	queue_redraw()

func _draw() -> void:
	var tiny := size.x < 175
	var font := get_theme_default_font()
	var accent := Color("ffd274") if rush else Color("8fe2bc")
	if disabled: accent = Color("88a2a7")
	var left := 10.0
	if not tiny:
		if rush:
			Medal.flower(self,Vector2(12, floorf(size.y*0.5)-13),3 if armed else 0,2)
		else:
			var origin := Vector2(12,floorf(size.y*0.5)-13)
			for y in 3:
				for x in 3:
					var lit := shape == 0 or (y == 1 if shape == 1 else x == 1)
					draw_rect(Rect2(origin + Vector2(x,y)*9,Vector2(7,7)),accent if lit else Color("365451"))
		left = 46
	var heading: String = ("Overgrowth " + ("ON" if armed else "OFF")) if rush else "Change shape"
	var detail: String = ("One rush" if tiny else "Rush • +1 per leak") if rush else ("Cycle" if tiny else "Box / Row / Col")
	var line := chord + "   " + detail
	var width := size.x-left-6.0
	var px := 16 if font.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x <= width else 14
	var sub := 14 if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x <= width else 12
	if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,sub).x > width: line = chord + ("   One rush" if rush else "   Cycle")
	draw_string(font,Vector2(left,size.y*0.5-2),heading,HORIZONTAL_ALIGNMENT_LEFT,width,px,accent)
	draw_string(font,Vector2(left,size.y*0.5+16),line,HORIZONTAL_ALIGNMENT_LEFT,width,sub,Color("d5e5e6") if not disabled else Color("859fa5"))
