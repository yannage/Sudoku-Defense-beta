extends "res://scripts/garden_biomes.gd"
## One static batch for the islands, one for drifting spores and leaves.
var _islands: MultiMesh
var _dust: MultiMesh
var _environment: Environment
var _rim: DirectionalLight3D

func attach(parent: Node3D, environment: Environment, rim: DirectionalLight3D) -> void:
	_environment = environment
	_rim = rim
	_islands = _batch(parent,"SatelliteGardens",false)
	_dust = _batch(parent,"GardenMotes",true)
	_dust.instance_count = DUST_COUNT

func _batch(parent: Node3D, title: String, luminous: bool) -> MultiMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.97
	material.metallic_specular = 0.1
	if luminous: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return batch

func sync(round_no: int, clock: float, still: bool, wide: bool) -> void:
	var changed := refresh(round_no)
	if changed:
		_environment.background_color = SKY[chapter]
		_rim.light_color = RIM[chapter]
		_islands.instance_count = pieces.size()
		for i: int in range(pieces.size()):
			var piece := pieces[i]
			_islands.set_instance_transform(i,Transform3D(Basis.from_scale(piece.size),piece.pos))
			_islands.set_instance_color(i,piece.color)
		for i: int in range(DUST_COUNT):
			_dust.set_instance_color(i,MOTES[chapter].darkened(0.26+0.08*(i%3)))
	var visible := pieces.size() if wide else ledge_count
	if _islands.visible_instance_count != visible: _islands.visible_instance_count = visible
	still = still or not wide
	if still and _dust.visible_instance_count == 0: return
	_dust.visible_instance_count = 0 if still else DUST_COUNT
	if not still:
		for i: int in range(DUST_COUNT):
			_dust.set_instance_transform(i,mote(i,clock))
