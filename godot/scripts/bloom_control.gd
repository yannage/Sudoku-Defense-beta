extends Button
## Location and effect share the same button as the miniature lit grid.
const ACTIVE := Color("bbef71")
const IDLE := Color("90aeb8")
const NAMES := ["Top left","Top middle","Top right","Middle left","Center","Middle right","Bottom left","Bottom middle","Bottom right"]
const BloomSkin = preload("res://scripts/ui_skin.gd")
var active_box := -1
var available: Array[int] = []
var title := ""
var detail := ""
var action := ""
var spent := false
var shape := 0

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	BloomSkin.button(self)
	for pair in [["normal","193632","547b53"],["hover","25493b","bbef71"],["pressed","102b24","bbef71"],["disabled","12272e","29414a"]]:
		add_theme_stylebox_override(pair[0], BloomSkin.panel(Color(pair[1]),Color(pair[2]),6,6,false))
	clip_contents = true

func present(run, can_move: bool, key: String) -> void:
	active_box = run.bloom_box
	shape = run.bloom_shape
	spent = run.bloom_used
	available.assign(run.bloom_boxes() if not spent else [])
	disabled = not can_move or available.size() <= 1
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	action = "" if disabled else key + "  Move"
	if spent:
		title = run.bloom_label()+" Bloom fired"
		detail = "%d caught in the roots" % int(run.bloom_hits)
	elif active_box < 0:
		title = "Bloom needs a tower"
		detail = "Plant near the route"
	else:
		title = "Bloom  ·  "+(str(NAMES[active_box]) if shape == 0 else run.bloom_label()+" "+str(active_box+1))
		detail = ["Box  /  Trap a group","Thorns  /  Heavy hit","Roots  /  Deep slow"][shape]
	tooltip_text = title + "\n" + detail
	if not spent and active_box >= 0:
		tooltip_text += "\nFires once when a runner, tank or boss enters."
		if not disabled: tooltip_text += "\nClick or press " + key + " to move it."
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var tint := ACTIVE if not spent and active_box >= 0 else IDLE
	var compact := size.x < 285
	var side := 27 if compact else 36
	var origin := Vector2(10,floorf((size.y-side)*.5))
	for index in range(9):
		var piece := Rect2(origin+Vector2(index%3,index/3)*side/3,Vector2.ONE*(side/3-2))
		if shape == 1: piece = Rect2(origin+Vector2(0,index*side/9),Vector2(side,side/9-1))
		if shape == 2: piece = Rect2(origin+Vector2(index*side/9,0),Vector2(side/9-1,side))
		var hue := tint if index == active_box else (Color("57836e") if available.has(index) else Color("30494c"))
		draw_rect(piece,hue)
	var left := origin.x+side+9
	var right := size.x-10
	var key_width := font.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	var room := right-left
	var line := title
	if not spent and active_box >= 0 and shape == 0 and room < 180: line = "Bloom  ·  Box "+str(active_box+1)
	var px := 17 if room >= 195 else 14
	draw_string(font,Vector2(left,size.y*.5-2),line,HORIZONTAL_ALIGNMENT_LEFT,room,px,tint)
	var note := detail
	if room-key_width < 145 and not spent and active_box >= 0: note = ["Trap","Heavy hit","Deep slow"][shape]
	draw_string(font,Vector2(left,size.y*.5+16),note,HORIZONTAL_ALIGNMENT_LEFT,room-key_width,13,Color("e6f3ea"))
	if not action.is_empty():
		draw_string(font,Vector2(right-key_width,size.y*.5+16),action,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ACTIVE)
