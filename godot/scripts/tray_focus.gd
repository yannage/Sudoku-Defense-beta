extends Node2D
## Camera-aligned details shared by both renderers. The tower and its stepped
## podium live in the scene. This layer only draws legible, non-interactive ink.

const MINT := Color("87ffcf")
const INK := Color("071922")
const IVORY := Color("fffcf2")
const LIFT := 0.32
const PLINTH := [
	[0.100, 0.200, 0.94, Color("169577")],
	[0.235, 0.070, 0.94, Color("84ffd1")],
	[0.295, 0.050, 0.80, Color("287665")],
]

var enabled := false
var cell := -1
var preview_range := 0.0
var lift := 0.0
var _pill := StyleBoxFlat.new()

func _init() -> void:
	hide()
	_pill.bg_color = Color("081f29f5")
	_pill.border_color = MINT
	_pill.set_corner_radius_all(24)
	_pill.set_border_width_all(2)
	_pill.shadow_color = Color("04121aa8")
	_pill.shadow_size = 5
	_pill.shadow_offset = Vector2(0,2)

func configure(active: bool, radius: float) -> void:
	enabled = active
	preview_range = radius
	advance(0.0)

func advance(dt: float) -> void:
	if not enabled and cell < 0: return
	var board = get_parent()
	var next := -1
	if enabled and board.run != null and board.run.phase != "solve" and board.run.towers.has(board.selected_cell):
		next = board.selected_cell
	if next != cell:
		cell = next
		visible = cell >= 0
		lift = LIFT * 0.45 if visible else 0.0
	if not visible: return
	lift = LIFT if board.reduced_motion else move_toward(lift,LIFT,dt * 1.7)
	queue_redraw()

# Adjacent towers can overlap vertically. Count both the raised head and its
# foot as a target, so another tower's head cannot steal a direct base tap.
func pick(point: Vector2) -> int:
	var board = get_parent()
	var best := -1
	var distance := 26.0
	for key: int in board.run.towers:
		var foot: Vector2 = board.cell_screen_position(key)
		var head: Vector2 = board.tower_screen_position(key)
		var d := minf(point.distance_to(foot),point.distance_to(head))
		# The whole shaft of a tall stack should remain selectable when zoomed in.
		if foot.distance_squared_to(head) > 1.0:
			var stem := Geometry2D.get_closest_point_to_segment(point,foot,head)
			d = minf(d,point.distance_to(stem)+6.0)
		if d < distance:
			best = key
			distance = d
	return best

func tower_scale(index: int) -> float:
	return 1.14 if index == cell else 0.88

func _draw() -> void:
	var board = get_parent()
	if cell < 0 or not board.run.towers.has(cell): return
	var stats: Dictionary = board.run.tower_stats(cell)
	var digit := str(board.run.towers[cell].number)
	var origin: Vector3 = board._cell_pos(cell)
	var base: Vector2 = board.project_point(origin)
	var col: Vector2 = board.project_point(origin+Vector3.RIGHT) - base
	var row: Vector2 = board.project_point(origin+Vector3.BACK) - base
	var scale_px := Vector2(col.x,row.x).length()
	var unit := clampf(scale_px/51.0,0.78,1.4)
	var bounds: Rect2 = get_viewport_rect()
	if board._board_rect.has_area(): bounds = bounds.intersection(board._board_rect)
	var radius := float(stats.range)
	_ring(base,col,row,radius,MINT,unit,bounds)
	if preview_range > 0.0 and not is_equal_approx(preview_range,radius):
		_ring(base,col,row,preview_range,Color("ffcb72"),unit,bounds,true)
	var center: Vector2 = board.project_point(origin+Vector3.UP*lift*0.42)
	var extent := (col.abs()+row.abs())*0.48 + Vector2(6,0)*unit
	for x in [-1,1]:
		for y in [-1,1]:
			var corner := center + extent*Vector2(x,y)
			var stroke := PackedVector2Array([corner-Vector2(x*11,0)*unit, corner, corner-Vector2(0,y*9)*unit])
			draw_polyline(stroke,INK,6.5*unit,true)
			draw_polyline(stroke,IVORY,3.8*unit,true)
	_text(digit,board.project_point(origin+Vector3.UP*(lift+0.025)),roundi(23*unit),5)
	var tip: Vector2 = board.tower_screen_position(cell) - Vector2(0,scale_px*0.45)
	_badge(tip,base,digit+"  ·  Lv "+str(stats.level),bounds,unit)

func _ring(base: Vector2, col: Vector2, row: Vector2, radius: float, tint: Color, unit: float, bounds: Rect2, dashed := false) -> void:
	# Both cameras are orthographic, so the axes already encode the full orbit.
	var count := maxi(24,roundi(radius*(col.length()+row.length())*PI/((11.0 if dashed else 7.0)*unit)))
	for i in count:
		var a := TAU * float(i) / count
		var p := base + (col*cos(a)+row*sin(a))*radius
		if not bounds.has_point(p): continue
		if dashed:
			var tangent := (row*cos(a)-col*sin(a)).normalized()*2.8*unit
			draw_line(p-tangent,p+tangent,tint,2.0*unit,true)
		else:
			draw_circle(p,1.24*unit,Color(tint,0.88),true,-1,true)

func _badge(tip: Vector2, base: Vector2, caption: String, bounds: Rect2, unit: float) -> void:
	var board = get_parent()
	var size := Vector2(114,35)*unit
	var pos := tip - Vector2(size.x*0.5,size.y+16*unit)
	# Flip the callout at the far edge instead of clipping it against the HUD.
	var sign_y := 1.0
	if pos.y < bounds.position.y+5.0:
		sign_y = -1.0
		tip = base+Vector2(0,32*unit)
		pos.y = tip.y+16*unit
	var sway := 0.0 if board.reduced_motion else sin(board._clock*3.8)*1.5
	tip.y += sway
	# Nudge the pill left or right before covering a neighbour. Keep its tip
	# centered on the tower throughout, including while the camera rotates.
	var centers := PackedVector2Array()
	for other: int in board.run.towers:
		if other != cell:
			centers.append(board.tower_screen_position(other))
			centers.append(board.cell_screen_position(other))
	var best_score := INF
	var best_x := pos.x
	for offset: float in [0.0,-0.34,0.34]:
		var x := clampf(pos.x+offset*size.x,bounds.position.x,bounds.end.x-size.x)
		var rect := Rect2(Vector2(x,pos.y),size).grow(5*unit)
		var score := absf(offset)
		for point: Vector2 in centers:
			if rect.has_point(point): score += 1.0
		if score < best_score:
			best_score = score
			best_x = x
		if score == 0.0: break
	pos.x = best_x
	draw_style_box(_pill,Rect2(pos,size))
	_text(caption,pos+size*0.5,roundi(19*unit),1)
	var arrow := PackedVector2Array([tip+Vector2(-10,-12*sign_y)*unit,tip,tip+Vector2(10,-12*sign_y)*unit])
	draw_polyline(arrow,INK,4.0*unit,true)
	draw_colored_polygon(arrow,IVORY)

func _text(value: String, center: Vector2, size: int, outline: int) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var baseline := (center + Vector2(-width,(font.get_ascent(size)-font.get_descent(size)))*0.5).round()
	draw_string_outline(font,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,outline,INK)
	draw_string(font,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,IVORY)
