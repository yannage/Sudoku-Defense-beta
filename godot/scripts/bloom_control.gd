extends Button
## Compact, board-oriented selector. Keeps the number tray clear during Solve
## and uses the same box position as the roots on the board.
const ACTIVE := Color("bbef71")
const IDLE := Color("90aeb8")
const NAMES := ["Top left", "Top middle", "Top right", "Middle left", "Center", "Middle right", "Bottom left", "Bottom middle", "Bottom right"]
const BloomSkin = preload("res://scripts/ui_skin.gd")
var active_box := -1
var available: Array[int] = []
var title := ""
var detail := ""
var action := ""
var spent := false

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	BloomSkin.button(self)
	for pair in [["normal","193632","547b53"],["hover","25493b","bbef71"],["pressed","102b24","bbef71"],["disabled","12272e","29414a"]]:
		add_theme_stylebox_override(pair[0], BloomSkin.panel(Color(pair[1]),Color(pair[2]),6,6,false))
	clip_contents = true

func present(run, can_move: bool, key: String) -> void:
	active_box = run.bloom_box
	spent = run.bloom_used
	available.assign(run.bloom_boxes() if not spent else [])
	disabled = not can_move or available.size() <= 1
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	action = "" if disabled else key + "  Move"
	if spent:
		title = "Bloom fired"
		detail = "%d caught in the roots" % int(run.bloom_hits)
	elif active_box < 0:
		title = "Bloom needs a tower"
		detail = "Plant near the route"
	else:
		title = "Bloom  ·  " + str(NAMES[active_box])
		detail = "Roots slow and strike once"
	tooltip_text = title + "\n" + detail
	if not spent and active_box >= 0:
		tooltip_text += "\nTriggers automatically when a runner or heavy enters the green zone."
		if not disabled: tooltip_text += "\nClick or press " + key + " to cycle planted boxes."
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var tint := ACTIVE if not spent and active_box >= 0 else IDLE
	var compact := size.x < 315
	var icon_left := 10.0
	var unit := 9.0 if compact else 11.0
	var origin := Vector2(icon_left, floorf((size.y - 3 * unit) * 0.5))
	for index in range(9):
		var cell := Rect2(origin+Vector2(index%3,index/3)*unit,Vector2.ONE*(unit-2))
		var hue := tint if index == active_box else (Color("57836e") if available.has(index) else Color("30494c"))
		draw_rect(cell,hue)
	var left := icon_left+3*unit+8
	var right := size.x - 12
	var key_width := font.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var show_key := not action.is_empty() and size.x >= 280
	var room := right-left-(key_width+10 if show_key else 0.0)
	var sz := 17 if room >= 203 else 15
	if room < 175: sz = 13
	draw_string(font,Vector2(left,size.y*0.5-2),title,HORIZONTAL_ALIGNMENT_LEFT,room,sz,tint)
	var note := detail if room >= 182 or spent else "Auto slow + hit"
	draw_string(font,Vector2(left,size.y*0.5+16),note,HORIZONTAL_ALIGNMENT_LEFT,room,13,Color("e6f3ea"))
	if show_key:
		draw_string(font,Vector2(right-key_width,size.y*0.5+5),action,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ACTIVE)
