extends Control
## The flower on the HUD is the best Overgrowth medal earned in this run.
const METALS := [Color("7d9fa9"),Color("f09956"),Color("b8e6ff"),Color("ffda63")]
var tier := 0
var caption := ""

func setup(rank: int, wording: String) -> Control:
	tier = clampi(rank,0,3)
	caption = wording
	custom_minimum_size = Vector2(42,44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self

static func flower(target: Control, origin: Vector2, rank: int, pixel: float) -> void:
	var face: Color = METALS[clampi(rank,0,3)]
	var edge := face.darkened(0.49)
	var shine := face.lightened(0.53)
	var green := Color("64cb8c")
	var colors := [Color.TRANSPARENT, edge, face, shine, Color("744929"), Color("fff7b2"), green.darkened(.48), green]
	var pattern := [
		"00003330000","00003220000","03303220330","03222222220",
		"01224542210","00124542100","03224542220","03222222220",
		"01102220110","77001110077","67700700776","06677777660","00066666000"]
	for y in pattern.size():
		for x in pattern[y].length():
			var i: int = pattern[y].unicode_at(x) - 48
			if i: target.draw_rect(Rect2(origin+Vector2(x,y)*pixel,Vector2.ONE*pixel),colors[i])

func _draw() -> void:
	flower(self,Vector2(1, floorf((size.y-39)/2)),tier,3.0)
	var font := get_theme_default_font()
	var px := 17 if size.x >= 250 else 14
	draw_string(font,Vector2(46,size.y*0.5+px*0.36),caption,HORIZONTAL_ALIGNMENT_LEFT,size.x-46,px,METALS[tier])
