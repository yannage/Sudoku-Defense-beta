extends "res://scripts/quick_icon.gd"
## Run upgrades share the existing voxel palette and isometric cube proportions.
var subject := "power"

func _draw() -> void:
	var unit := minf(size.x,size.y)/40.0
	if unit <= 0.0: return
	draw_set_transform((size-Vector2(40,40)*unit)/2.0,0,Vector2.ONE*unit)
	_voxel(Vector2(20,30),17,7,3,Color("163542"))
	match subject:
		"power":
			_voxel(Vector2(20,25),13,6,4,Color("4d7483"))
			for offset in [-1,1,0]:
				var top := 16 if offset != 0 else 8
				var x: int = 20+offset*8
				_voxel(Vector2(x,top),5.2,2.6,25-top,Color("179484"))
				_voxel(Vector2(x,top-3),5.2,2.6,4,Color("79efc6"))
				_voxel(Vector2(x,top-4),2.5,1.2,2,Color("c0ffdf"))
		"salvage":
			for side in [-1,1]:
				var x: int = 20+side*12
				_voxel(Vector2(x,12),4.8,2.4,5,Color("5e7c92"))
				_voxel(Vector2(x,8),7.5,2.5,2,Color("b397ee"))
				_voxel(Vector2(x,7),2.5,1.2,2,Color("ffcf77"))
			_voxel(Vector2(20,13),11,5.5,11,Color("7d6ebe"))
			_voxel(Vector2(20,10),7,3.5,5,Color("ab94ec"))
			_voxel(Vector2(16,21),3,1.5,3,Color("94fcec"))
			_voxel(Vector2(26,29),3,1.5,3,Color("ffcb74"))
			_voxel(Vector2(20,32),2,1,2,Color("ba9cee"))
		"vitality":
			for tier in range(4):
				for column in range(4-tier):
					var center := Vector2(20+(column-(3-tier)*0.5)*7,16+tier*5.5)
					_voxel(center,4.8,2.5,4,Color("ed7390"))
			for x in [13,27]:
				_voxel(Vector2(x,10),6.5,3,5,Color("f98b99"))
			_voxel(Vector2(11,8),2.4,1.2,2,Color("ffd0cc"))
		"slots":
			_slot_cabinet()

# A shallow three-quarter angle keeps the handle clear of all three reels.
func _slot_cabinet() -> void:
	_block(Rect2(4,10,25,22),Color("218a81"))
	_block(Rect2(3,8,27,4),Color("ffb755"))
	_block(Rect2(8,5,17,3),Color("2bb59e"))
	for x in [7,13,19,25]:
		draw_rect(Rect2(x,9,2,2),Color("fff8bf"))
	draw_rect(Rect2(6,13,21,12),Color("10273a"))
	for i in 3:
		var x := 7+7*i
		draw_rect(Rect2(x,14,5,10),Color("dfb971"))
		draw_rect(Rect2(x,15,5,8),Color("fff5d3"))
		_voxel(Vector2(x+2.5,18),2,1.3,2,Color("f66b76"))
	_block(Rect2(2,29,27,5),Color("ef9f48"))
	draw_rect(Rect2(8,30,15,3),Color("583f39"))
	draw_rect(Rect2(10,32,11,1),Color("ffcc6e"))
	_block(Rect2(31,22,5,4),Color("b68046"))
	draw_rect(Rect2(34,12,2,11),Color("ffd681"))
	_voxel(Vector2(35,9),4,2,5,Color("ff676f"))
	_voxel(Vector2(34,8),1.6,0.9,1,Color("ffc9aa"))

func _block(face: Rect2, tint: Color) -> void:
	var offset := Vector2(4,-3)
	var a := face.position
	var b := Vector2(face.end.x,a.y)
	var c := face.end
	_poly([a,a+offset,b+offset,b],tint.lightened(0.35))
	_poly([b,b+offset,c+offset,c],tint.darkened(0.42))
	draw_rect(face,tint)
