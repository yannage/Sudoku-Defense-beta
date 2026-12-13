extends Node2D
## Web/mobile path. Cache the projected gardens in a separate canvas item
## while the board is stationary. No spatial nodes, shaders, or extra viewport.
const Biomes = preload("res://scripts/garden_biomes.gd")
var garden = Biomes.new()
var _projection: Array = []
var _wide := true

func _init() -> void:
	show_behind_parent = true

func sync(board) -> void:
	var changed := garden.refresh(board.run.round_no)
	var projection := [board._origin,board._scale,board._axis_x,board._axis_z,board._axis_y,board._board_rect,get_viewport_rect().size]
	if changed or projection != _projection:
		_projection = projection
		_wide = Biomes.room_for_islands(board._board_rect,board._scale,15.0)
		queue_redraw()

func _draw() -> void:
	if garden.chapter < 0: return
	var board = get_parent()
	draw_rect(get_viewport_rect(),Biomes.SKY[garden.chapter])
	# Canvas fits a slightly larger board than native. Tuck the outer
	# islands inside the HUD-free rectangle during the camera transition.
	var inset := clampf(8.28 - board._board_rect.size.x/(2.0*board._scale),0.0,0.78)
	var count: int = garden.pieces.size() if _wide else garden.ledge_count
	for i in range(count):
		var piece: Dictionary = garden.pieces[i]
		var pos: Vector3 = piece.pos
		if i >= garden.ledge_count: pos.x -= signf(pos.x)*inset
		board._cube(pos,piece.size,piece.color)
	board._faces.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.depth)<float(b.depth))
	for face: Dictionary in board._faces:
		draw_colored_polygon(face.points,face.color)
	board._faces.clear()

func draw_motes(board) -> void:
	if not _wide or board.reduced_motion or board.run.phase == "solve": return
	for i in range(Biomes.DUST_COUNT):
		var transform3: Transform3D = garden.mote(i,board._clock)
		var center: Vector2 = board.project_point(transform3.origin)
		var extent: Vector2 = Vector2.ONE * transform3.basis.x.length() * float(board._scale)
		if extent.x > 0.6:
			board.draw_rect(Rect2(center-extent*0.5,extent),Biomes.MOTES[garden.chapter].darkened(0.26+0.08*(i%3)))
