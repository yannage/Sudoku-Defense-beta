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
		"swap":
			for i in 2:
				var tone := Color("85f5ca") if i == 0 else Color("ffbb72")
				var y := 11 + i*13
				for x in [11,17,23,29]:
					_voxel(Vector2(x,y),4,2.8,4,tone)
				for step in [-1,1]:
					_voxel(Vector2(24 if i == 0 else 16,y+step*4),4,2.8,4,tone)
