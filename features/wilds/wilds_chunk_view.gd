class_name WildsChunkView
extends Node3D
## Um pedaço do mundo gerado na cena: malha do chão, água de rio e lago, plantas e pedras
## (WildsChunkContent) e, só perto do jogador,
## a colisão (HeightMapShape3D de 1 m por célula, feita na hora em que o pedaço fica sólido).
## Os dados vêm prontos de um WildsChunk; aqui só se sobe para a placa de vídeo.

const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")
const WATER_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water.tres")
const WORLD_LAYER: int = 1
const COLLISION_SAMPLES: int = int(WildsChunk.SIZE) + 1
## A água some além disto (metros): de longe o rio é só um vale.
const WATER_VISIBILITY: float = 420.0

var chunk: WildsChunk

var _body: StaticBody3D
var _content: WildsChunkContent


static func build(chunk_data: WildsChunk) -> WildsChunkView:
	var view: WildsChunkView = WildsChunkView.new()

	view.chunk = chunk_data
	view.position = chunk_data.origin()
	view.name = "Chunk_%d_%d" % [chunk_data.coords.x, chunk_data.coords.y]
	view.add_child(view._ground_mesh())

	if not chunk_data.water_indices.is_empty():
		view.add_child(view._water_mesh())

	view._content = WildsChunkContent.build(chunk_data)
	view.add_child(view._content)

	return view


## Liga ou desliga a colisão do chão e dos troncos e pedras deste pedaço.
func set_solid(is_solid: bool) -> void:
	if is_solid == (_body != null):
		return

	_content.set_solid(is_solid)

	if is_solid:
		_body = _ground_body()
		add_child(_body)

		return

	_body.queue_free()
	_body = null


func is_solid() -> bool:
	return _body != null


func _ground_mesh() -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = chunk.vertices
	arrays[Mesh.ARRAY_NORMAL] = chunk.normals
	arrays[Mesh.ARRAY_COLOR] = chunk.colors
	arrays[Mesh.ARRAY_INDEX] = chunk.indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, GROUND_MATERIAL)
	instance.mesh = mesh
	instance.name = "Ground"

	return instance


func _water_mesh() -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	var normals: PackedVector3Array = PackedVector3Array()
	var tangents: PackedFloat32Array = PackedFloat32Array()

	normals.resize(chunk.water_vertices.size())
	normals.fill(Vector3.UP)
	tangents.resize(chunk.water_vertices.size() * 4)
	tangents.fill(0.0)

	for vertex in chunk.water_vertices.size():
		tangents[vertex * 4] = 1.0
		tangents[vertex * 4 + 3] = 1.0

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = chunk.water_vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = chunk.water_indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, WATER_MATERIAL)
	instance.mesh = mesh
	instance.name = "Water"
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = WATER_VISIBILITY

	return instance


func _ground_body() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var shape: HeightMapShape3D = HeightMapShape3D.new()
	var corner: Vector3 = chunk.origin()
	var heights: PackedFloat32Array = PackedFloat32Array()

	heights.resize(COLLISION_SAMPLES * COLLISION_SAMPLES)

	for sample in heights.size():
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(sample % COLLISION_SAMPLES, sample / COLLISION_SAMPLES)

		heights[sample] = chunk.height_at(corner.x + cell.x, corner.z + cell.y)

	shape.map_width = COLLISION_SAMPLES
	shape.map_depth = COLLISION_SAMPLES
	shape.map_data = heights
	shape_node.shape = shape
	shape_node.position = Vector3(WildsChunk.SIZE / 2.0, 0.0, WildsChunk.SIZE / 2.0)
	body.name = "Body"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.set_meta(GroundSurface.META_NAME, GroundSurface.Kind.GRASS)
	body.add_child(shape_node)

	return body
