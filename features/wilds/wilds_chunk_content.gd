class_name WildsChunkContent
extends Node3D
## O que nasce em cima de um pedaço do mundo gerado: plantas, pedras e pináculos (um
## MultiMeshInstance3D por espécie e por peça do modelo) e, só perto do jogador, a colisão dos
## troncos e pedras. Fica no canto do pedaço (chunk.origin()); as plantas vêm em coordenadas dele.
## A fruta vem no modelo da planta, por isso chunk.fruit não é desenhado aqui.

## Alcance de cada grupo: chão (relva, flor, seixo) some cedo e sem sombra; arbusto e pináculo
## no meio; árvore vai longe.
enum Reach { GROUND, SHRUB, TREE }

const MODEL_BY_KIND: Dictionary[WildsFlora.Kind, String] = {
	WildsFlora.Kind.GRASS: "res://art/nature/Grass_Common_Short.gltf",
	WildsFlora.Kind.GRASS_WISPY: "res://art/nature/Grass_Wispy_Short.gltf",
	WildsFlora.Kind.FLOWER_SMALL: "res://art/nature/Flower_3_Group.gltf",
	WildsFlora.Kind.FLOWER_TALL: "res://art/nature/Flower_4_Group.gltf",
	WildsFlora.Kind.BUSH: "res://art/nature/Bush_Common.gltf",
	WildsFlora.Kind.FLOWER_BUSH: "res://art/nature/Bush_Common_Flowers.gltf",
	WildsFlora.Kind.BERRY_BUSH: "res://art/wilds/berry_bush.gltf",
	WildsFlora.Kind.BROADLEAF_ROUND: "res://art/nature/CommonTree_1.gltf",
	WildsFlora.Kind.BROADLEAF_TALL: "res://art/nature/CommonTree_2.gltf",
	WildsFlora.Kind.BROADLEAF_SLIM: "res://art/nature/CommonTree_3.gltf",
	WildsFlora.Kind.APPLE_TREE: "res://art/wilds/apple_tree.gltf",
	WildsFlora.Kind.ORANGE_TREE: "res://art/wilds/orange_tree.gltf",
	WildsFlora.Kind.OLD_TREE_WIDE: "res://art/town/trees/old_tree_4.gltf",
	WildsFlora.Kind.OLD_TREE_TALL: "res://art/town/trees/old_tree_2.gltf",
	WildsFlora.Kind.BLOOM_TREE: "res://art/town/trees/tree_bloom_1.gltf",
	WildsFlora.Kind.PINE_FULL: "res://art/nature/Pine_1.gltf",
	WildsFlora.Kind.PINE_SLIM: "res://art/nature/Pine_3.gltf",
	WildsFlora.Kind.PALM: "res://art/town/palm_9.gltf",
	WildsFlora.Kind.ROCK: "res://art/nature/Rock_Medium_1.gltf",
	WildsFlora.Kind.PEBBLE: "res://art/nature/Pebble_Round_1.gltf",
	WildsFlora.Kind.SPIRE_TALL: "res://art/wilds/spire_tall.gltf",
	WildsFlora.Kind.SPIRE_TWIN: "res://art/wilds/spire_twin.gltf",
	WildsFlora.Kind.SPIRE_STUB: "res://art/wilds/spire_stub.gltf",
}
## Grupo de cada espécie que não é árvore.
const REACH_BY_KIND: Dictionary[WildsFlora.Kind, Reach] = {
	WildsFlora.Kind.GRASS: Reach.GROUND,
	WildsFlora.Kind.GRASS_WISPY: Reach.GROUND,
	WildsFlora.Kind.FLOWER_SMALL: Reach.GROUND,
	WildsFlora.Kind.FLOWER_TALL: Reach.GROUND,
	WildsFlora.Kind.PEBBLE: Reach.GROUND,
	WildsFlora.Kind.BUSH: Reach.SHRUB,
	WildsFlora.Kind.FLOWER_BUSH: Reach.SHRUB,
	WildsFlora.Kind.BERRY_BUSH: Reach.SHRUB,
	WildsFlora.Kind.ROCK: Reach.SHRUB,
	WildsFlora.Kind.SPIRE_STUB: Reach.SHRUB,
}
## Distância (m) da câmera ao centro do grupo em que ele some.
const RANGE_BY_REACH: Dictionary[Reach, float] = {
	Reach.GROUND: 46.0,
	Reach.SHRUB: 170.0,
	Reach.TREE: 520.0,
}
const SHADOW_BY_REACH: Dictionary[Reach, GeometryInstance3D.ShadowCastingSetting] = {
	Reach.GROUND: GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	Reach.SHRUB: GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
	Reach.TREE: GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
}
## Células por lado do pedaço: o chão é cortado em grupos de 16 m para sumir perto da câmera
## (o alcance conta do centro do grupo, não da planta mais próxima).
const CELLS_BY_REACH: Dictionary[Reach, int] = {
	Reach.GROUND: 4,
	Reach.SHRUB: 1,
	Reach.TREE: 1,
}
## Folga do fim do alcance em que o grupo ainda aparece (evita piscar na borda).
const RANGE_MARGIN: float = 6.0
const OBSTACLE_HEIGHT: float = 4.0
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
## Índices x e z da origem da planta dentro dos 12 números da transformação.
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11

## Peças (Mesh) de cada espécie, tiradas do glTF uma vez só.
static var _meshes_by_kind: Dictionary[int, Array] = {}

var _chunk: WildsChunk
var _body: StaticBody3D


static func build(chunk: WildsChunk) -> WildsChunkContent:
	var content: WildsChunkContent = WildsChunkContent.new()

	content.name = "Content"
	content._chunk = chunk

	for kind: int in chunk.flora:
		content._add_kind(kind, chunk.flora[kind])

	return content


## Peças do modelo de uma espécie (casca, folhas, fruta...), na ordem do glTF.
static func meshes_of(kind: WildsFlora.Kind) -> Array:
	var model: PackedScene
	var instance: Node
	var meshes: Array = []

	if _meshes_by_kind.has(kind):
		return _meshes_by_kind[kind]

	model = load(MODEL_BY_KIND[kind])
	instance = model.instantiate()

	for mesh_instance: MeshInstance3D in instance.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mesh_instance.mesh)

	instance.free()
	_meshes_by_kind[kind] = meshes

	return meshes


static func reach_of(kind: WildsFlora.Kind) -> Reach:
	return REACH_BY_KIND.get(kind, Reach.TREE)


## Liga a colisão dos troncos, pedras e pináculos (anel perto do jogador) ou desliga.
func set_solid(is_solid: bool) -> void:
	if is_solid == (_body != null):
		return

	if not is_solid:
		_body.queue_free()
		_body = null

		return

	_body = StaticBody3D.new()
	_body.name = "Obstacles"

	for obstacle in _chunk.obstacles:
		_add_obstacle(obstacle)

	add_child(_body)


func is_solid() -> bool:
	return _body != null


func _add_kind(kind: WildsFlora.Kind, transforms: PackedFloat32Array) -> void:
	var reach: Reach = reach_of(kind)
	var groups: Dictionary[int, PackedFloat32Array] = _split_into_cells(
		transforms, CELLS_BY_REACH[reach]
	)

	for cell: int in groups:
		_add_group(kind, reach, groups[cell])


## Separa as plantas pela célula do pedaço em que caem (cells por lado).
func _split_into_cells(
	transforms: PackedFloat32Array, cells: int
) -> Dictionary[int, PackedFloat32Array]:
	var groups: Dictionary[int, PackedFloat32Array] = {}
	var cell_size: float = WildsChunk.SIZE / cells
	@warning_ignore("integer_division")
	var plant_count: int = transforms.size() / FLOATS

	if cells == 1:
		groups[0] = transforms

		return groups

	for plant_index in plant_count:
		var start: int = plant_index * FLOATS
		var column: int = clampi(floori(transforms[start + ORIGIN_X] / cell_size), 0, cells - 1)
		var row: int = clampi(floori(transforms[start + ORIGIN_Z] / cell_size), 0, cells - 1)
		var cell: int = row * cells + column
		var group: PackedFloat32Array = groups.get(cell, PackedFloat32Array())

		group.append_array(transforms.slice(start, start + FLOATS))
		groups[cell] = group

	return groups


func _add_group(kind: WildsFlora.Kind, reach: Reach, transforms: PackedFloat32Array) -> void:
	for mesh: Mesh in meshes_of(kind):
		_add_multimesh(mesh, reach, transforms)


func _add_multimesh(mesh: Mesh, reach: Reach, transforms: PackedFloat32Array) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()

	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	@warning_ignore("integer_division")
	multimesh.instance_count = transforms.size() / FLOATS
	multimesh.buffer = transforms
	instance.multimesh = multimesh
	instance.cast_shadow = SHADOW_BY_REACH[reach]
	instance.visibility_range_end = RANGE_BY_REACH[reach]
	instance.visibility_range_end_margin = RANGE_MARGIN
	add_child(instance)


## obstacle: x e z no pedaço, raio em y.
func _add_obstacle(obstacle: Vector3) -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	var cylinder: CylinderShape3D = CylinderShape3D.new()
	var world: Vector3 = _chunk.origin() + Vector3(obstacle.x, 0.0, obstacle.z)
	var ground: float = _chunk.height_at(world.x, world.z)

	cylinder.radius = obstacle.y
	cylinder.height = OBSTACLE_HEIGHT
	collision.shape = cylinder
	collision.position = Vector3(obstacle.x, ground + OBSTACLE_HEIGHT * 0.5 - 0.5, obstacle.z)
	_body.add_child(collision)
