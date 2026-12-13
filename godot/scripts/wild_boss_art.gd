extends RefCounted
## A single set of hand-built voxel models for both renderers. Geometry is
## authored in tile units and stays below the shared boss health bar.
const Boss = preload("res://scripts/wild_boss.gd")
const GOLD := Color("ffcf68")
const CREAM := Color("fff1b9")
const INK := Color("261c40")
const BARK := Color("66365a")
const MINT := Color("86e5a8")
static var _cache := {}

static func _block(parts: Array, p: Vector3, size: Vector3, tint: Color, lit := false) -> void:
	parts.append([p,size,tint,lit])

static func _eyes(parts: Array, y: float, z: float, width: float, tint: Color) -> void:
	_block(parts,Vector3(0,y,z),Vector3(width+0.17,0.16,0.055),INK)
	for side in [-1,1]:
		_block(parts,Vector3(side*width*0.5,y,z+0.035),Vector3(0.081,0.10,0.04),tint,true)

static func _burrower(parts: Array) -> void:
	_block(parts,Vector3(0,0.21,-0.06),Vector3(0.53,0.37,0.57),BARK)
	_block(parts,Vector3(0,0.41,-0.05),Vector3(0.42,0.18,0.57),Color("c15e43"))
	_block(parts,Vector3(0,0.54,-0.06),Vector3(0.13,0.14,0.46),Color("f69243"))
	_block(parts,Vector3(0,0.65,-0.08),Vector3(0.12,0.10,0.23),GOLD,true)
	_eyes(parts,0.34,0.23,0.23,GOLD)
	# Double spade claws and a stepped digging snout.
	for side in [-1,1]:
		_block(parts,Vector3(0.31*side,0.23,0.12),Vector3(0.19,0.28,0.38),Color("e67c4b"))
		for x in [0.27,0.39]:
			_block(parts,Vector3(x*side,0.16,0.36),Vector3(0.094,0.20,0.17),CREAM)
	_block(parts,Vector3(0,0.16,0.28),Vector3(0.27,0.22,0.19),Color("f2a253"))
	_block(parts,Vector3(0,0.15,0.43),Vector3(0.16,0.14,0.16),CREAM)

static func _mushroom(parts: Array, baby: bool) -> void:
	_block(parts,Vector3(0,0.25,0),Vector3(0.41,0.41,0.38),Color("f8caab"))
	_eyes(parts,0.25,0.18,0.17,CREAM)
	_block(parts,Vector3(0,0.44,0),Vector3(0.70,0.11,0.56),Color("ab405e"))
	_block(parts,Vector3(0,0.54,0),Vector3(0.84,0.17,0.64),Color("ed5571"))
	_block(parts,Vector3(0,0.68,0),Vector3(0.60,0.15,0.52),Color("ff7792"))
	_block(parts,Vector3(0,0.79,-0.04),Vector3(0.33,0.10,0.32),Color("ff9a9e"))
	for side in [-1,1]:
		_block(parts,Vector3(0.21*side,0.74,0.09*side),Vector3(0.12,0.07,0.12),CREAM,true)
		_block(parts,Vector3(0.17*side,0.53,0.33),Vector3(0.14,0.10,0.035),CREAM,true)
		if not baby:
			_block(parts,Vector3(0.31*side,0.12,-0.09),Vector3(0.19,0.21,0.22),Color("f89196"))
			_block(parts,Vector3(0.31*side,0.24,-0.09),Vector3(0.10,0.10,0.10),CREAM,true)

static func _snail(parts: Array) -> void:
	# Face and antennae sit in front of a square spiral on each shell face.
	_block(parts,Vector3(0,0.11,0),Vector3(0.44,0.17,0.82),Color("559795"))
	_block(parts,Vector3(0,0.26,0.26),Vector3(0.43,0.30,0.29),MINT)
	_block(parts,Vector3(0,0.44,-0.10),Vector3(0.46,0.54,0.51),Color("31517a"))
	_block(parts,Vector3(0,0.74,-0.10),Vector3(0.39,0.11,0.31),Color("89bace"))
	for side in [-1,1]:
		_block(parts,Vector3(0.13*side,0.49,0.31),Vector3(0.069,0.22,0.076),MINT)
		_block(parts,Vector3(0.13*side,0.62,0.31),Vector3(0.14,0.14,0.14),INK)
		_block(parts,Vector3(0.13*side,0.63,0.387),Vector3(0.076,0.074,0.035),CREAM,true)
		_block(parts,Vector3(0.25*side,0.44,-0.10),Vector3(0.09,0.46,0.56),Color("7aabc9"))
		_block(parts,Vector3(0.30*side,0.44,-0.10),Vector3(0.046,0.31,0.34),Color("3a5f81"))
		_block(parts,Vector3(0.33*side,0.44,-0.04),Vector3(0.04,0.12,0.25),Color("a3e2ed"),true)
		_block(parts,Vector3(0.335*side,0.55,0.05),Vector3(0.04,0.19,0.075),Color("a3e2ed"),true)

static func _plant(parts: Array, royal: bool) -> void:
	_block(parts,Vector3(0,0.28,0),Vector3(0.50,0.44,0.48),Color("5f3486" if royal else "237b70"))
	_block(parts,Vector3(0,0.49,0),Vector3(0.57,0.14,0.53),Color("bc72da" if royal else "64b478"))
	_eyes(parts,0.31,0.24,0.22,GOLD if royal else Color("f6abff"))
	for side in [-1,1]:
		for z in [-0.16,0.18]:
			_block(parts,Vector3(0.32*side,0.18,z),Vector3(0.19,0.21,0.15),Color("48695f"))
			_block(parts,Vector3(0.425*side,0.31,z),Vector3(0.13,0.36,0.15),Color("65b485"))
			_block(parts,Vector3(0.425*side,0.54,z),Vector3(0.10,0.13,0.11),GOLD if royal else Color("ea9cfa"),true)
		if royal:
			_block(parts,Vector3(0.215*side,0.70,0),Vector3(0.10,0.22,0.24),GOLD,true)
		else:
			_block(parts,Vector3(0.13*side,0.605,0),Vector3(0.15,0.15,0.28),Color("c463db"))
			_block(parts,Vector3(0,0.75,0),Vector3(0.12,0.20,0.13),Color("ffc2d7"),true)
	if royal:
		_block(parts,Vector3(0,0.61,0),Vector3(0.56,0.13,0.40),Color("ef9a39"))
		_block(parts,Vector3(0,0.74,0),Vector3(0.13,0.29,0.24),GOLD,true)
		_block(parts,Vector3(0,0.61,0.22),Vector3(0.12,0.12,0.09),Color("ff6d95"),true)

static func _key(enemy: Dictionary) -> String:
	if enemy.get("spore",false): return "baby"
	var wild: Dictionary = enemy.wild
	return str(wild.id)+"."+str(wild.ability)+"."+str(wild.mode)

static func _parts(enemy: Dictionary, key: String) -> Array:
	if _cache.has(key): return _cache[key]
	var parts := []
	_cache[key] = parts
	if key == "baby":
		_mushroom(parts,true)
		for p in parts:
			p[0] *= 0.47
			p[1] *= 0.47
		return parts
	var wild: Dictionary = enemy.wild
	if enemy.get("underground",false):
		for index in range(5):
			_block(parts,Vector3((index%3-1)*0.16,0.05,-index*0.105),Vector3(0.19,0.20-index*0.028,0.21),Color("d69148" if index%2 == 0 else "8b5641"))
		_block(parts,Vector3(0,0.17,-0.16),Vector3(0.10,0.12,0.14),GOLD,true)
		return parts
	match wild.id:
		"burrower": _burrower(parts)
		"spore": _mushroom(parts,false)
		"snail": _snail(parts)
		"strangler","king": _plant(parts,wild.id == "king")
	if wild.ability == "armor":
		# Sliding shutters leave the face exposed during the warning.
		var closed: bool = wild.mode == "cast"
		for side in [-1,1]:
			var x: float = (0.179 if closed else 0.376)*side
			_block(parts,Vector3(x,0.40,0.46),Vector3(0.345 if closed else 0.12,0.58,0.11),Color("446ca0"))
			_block(parts,Vector3(x,0.66,0.53),Vector3(0.35 if closed else 0.14,0.10,0.072),Boss.TINT.armor,true)
			_block(parts,Vector3(x,0.28,0.53),Vector3(0.18 if closed else 0.09,0.10,0.071),GOLD,true)
	if wild.mode == "warn":
		for side in [-1,1]:
			for z in [-0.4,0.4]:
				_block(parts,Vector3(0.46*side,0.15,z),Vector3(0.10,0.30,0.10),Boss.TINT[wild.ability],true)
	if wild.ability == "spores":
		for side in [-1,1]:
			_block(parts,Vector3(0.48*side,0.60,0.18),Vector3(0.16,0.16,0.16),CREAM,true)
	return parts

static func _markers(run, enemy: Dictionary) -> Array:
	var blocks := []
	if not enemy.has("wild"): return blocks
	var wild: Dictionary = enemy.wild
	if wild.ability == "dig":
		var exit: Vector2 = run.position_on_route(float(wild.landing))
		var center := Vector3(exit.x-4.0,0.145,exit.y-4.0)
		for side in [-1,1]:
			for z in [-1,1]:
				_block(blocks,center+Vector3(0.23*side,0,0.31*z),Vector3(0.25,0.08,0.09),Boss.TINT.dig,true)
				_block(blocks,center+Vector3(0.31*side,0,0.23*z),Vector3(0.09,0.08,0.25),Boss.TINT.dig,true)
		_block(blocks,center,Vector3(0.16,0.12,0.16),CREAM,true)
	if wild.ability == "vine":
		for cell in wild.cells:
			var position: Vector2 = run.cell_position(int(cell))
			var center := Vector3(position.x-4.0,0.16,position.y-4.0)
			for side in [-1,1]:
				_block(blocks,center+Vector3(0.34*side,0,0),Vector3(0.08,0.10,0.72),Boss.TINT.vine,true)
				_block(blocks,center+Vector3(0,0,0.34*side),Vector3(0.72,0.10,0.08),Boss.TINT.vine,true)
				if wild.mode == "cast":
					_block(blocks,center+Vector3(0.28*side,0.21,0),Vector3(0.10,0.60,0.29),Color("9650ad"))
					_block(blocks,center+Vector3(0,0.45,0.22*side),Vector3(0.65,0.11,0.13),Boss.TINT.vine,true)
	return blocks

static func _pulse(board, enemy: Dictionary) -> float:
	if board.reduced_motion or not enemy.has("wild") or enemy.wild.mode != "warn": return 1.0
	return 1.0+0.085*sin(float(enemy.wild.time)*14.0)

static func _facing(board, enemy: Dictionary, fallback: float) -> float:
	if not enemy.has("wild") or enemy.wild.ability != "armor": return fallback
	var direction := Boss.heading(board.run,enemy)
	return atan2(direction.x,direction.y)

static func sync(board, entry: Dictionary, enemy: Dictionary) -> void:
	var key := _key(enemy)
	var body: Node3D = entry.body
	var node: Node3D = entry.node
	node.rotation.y = _facing(board,enemy,node.rotation.y)
	body.scale = Vector3.ONE * _pulse(board,enemy)
	# Rebuild only when the pose changes. Markers stay on their world tiles
	# while the boss moves, and disappear with it on death or a restart.
	if entry.get("pose") == key: return
	entry.pose = key
	if not entry.has("signals"):
		entry.signals = Node3D.new()
		entry.signals.top_level = true
		node.add_child(entry.signals)
	for parent in [body,entry.signals]:
		for child in parent.get_children():
			child.visible = false
			child.queue_free()
	for block in _parts(enemy,key): board._box(body,block[0],block[1],block[2],block[3])
	for block in _markers(board.run,enemy): board._box(entry.signals,block[0],block[1],block[2],block[3])

static func draw(board, enemy: Dictionary, position: Vector3, angle: float) -> void:
	var size := _pulse(board,enemy)
	var heading := _facing(board,enemy,angle)
	for block in _parts(enemy,_key(enemy)):
		board._enemy_box(position,block[0],block[1],block[2],size,heading)
	for block in _markers(board.run,enemy): board._cube(block[0],block[1],block[2])
