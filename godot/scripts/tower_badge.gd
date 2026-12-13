extends "res://scripts/quick_icon.gd"
## Compact portrait of the selected tower. Its stack mirrors the module order
## on the board, so the same colors can be followed from the slots to the map.

var family_tint: Color
var rings: Array[Color] = []

func configure(family: Color, tower: Dictionary) -> void:
	family_tint = family.lerp(Color("ff747e"),0.45) if tower.get("illegal",false) else family
	for module: Dictionary in tower.attachments:
		rings.append(Color(module.get("color",family_tint.to_html(false))))
	custom_minimum_size = Vector2(48,52)
	queue_redraw()

func _draw() -> void:
	var u := minf(size.x/48.0,size.y/52.0)
	if u <= 0.0: return
	draw_set_transform((size - Vector2(48,52)*u)*0.5,0,Vector2.ONE*u)
	_poly([Vector2(2,41),Vector2(24,32),Vector2(46,41),Vector2(24,51)],Color("06121b"))
	_voxel(Vector2(24,36),20,9,4,Color("3b6566"))
	_voxel(Vector2(24,33),16,7,4,Color("718e86"))
	_voxel(Vector2(24,26),11,5,8,family_tint.darkened(0.32))
	_poly([Vector2(16,31),Vector2(21,33),Vector2(21,35),Vector2(16,33)],family_tint.lightened(0.25))
	var y := 25.0
	for tone in rings:
		_voxel(Vector2(24,y),13,5.5,3,Color("2d4956"))
		_voxel(Vector2(24,y-1),13,5.5,1.5,tone)
		y -= 3.0
	_voxel(Vector2(24,y-4),12,5,6,Color("759795"))
	_voxel(Vector2(24,y-5),8,3.5,2,family_tint)
	_poly([Vector2(17,y),Vector2(21,y+2),Vector2(10,y+7),Vector2(6,y+5)],Color("536f79"))
	_poly([Vector2(10,y+7),Vector2(21,y+2),Vector2(21,y+6),Vector2(10,y+11)],Color("334f5c"))
	_voxel(Vector2(8,y+6),4,2,4,family_tint.lightened(0.15))
