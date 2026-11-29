class_name WildsChunkContent
extends Node3D
## O que nasce em cima de um pedaço do mundo gerado: plantas, pedras e pináculos (um
## MultiMeshInstance3D por espécie e por peça do modelo); só perto do jogador, a colisão dos
## troncos e pedras (set_solid); e a sombra das plantas altas só nos anéis em que a sombra do sol
## chega (set_shadowed; longe ela custa caro, cada grupo entra em todas as cascatas).
## Fica no canto do pedaço (chunk.origin()); as plantas vêm em coordenadas dele. O chão miúdo já
## vem repartido em células de 16 m (WildsFlora), cada uma um grupo que some sozinho perto da
## câmera. A fruta vem no modelo da planta, por isso chunk.fruit não é desenhado aqui.

## Alcance de cada grupo: chão (relva, flor, seixo) some cedo e sem sombra; arbusto e pináculo
## no meio; árvore vai longe.
enum Reach { GROUND, SHRUB, TREE }

const MODEL_BY_KIND: Dictionary[WildsFlora.Kind, String] = {
	WildsFlora.Kind.GRASS: "res://art/wilds/grass_patch.gltf",
	WildsFlora.Kind.GRASS_WISPY: "res://art/nature/Grass_Wispy_Short.gltf",
	WildsFlora.Kind.GRASS_SHORT: "res://art/nature/Grass_Common_Short.gltf",
	WildsFlora.Kind.FLOWER_SMALL: "res://art/nature/Flower_3_Group.gltf",
	WildsFlora.Kind.FLOWER_TALL: "res://art/nature/Flower_4_Group.gltf",
	WildsFlora.Kind.BUSH: "res://art/nature/Bush_Common.gltf",
	WildsFlora.Kind.FLOWER_BUSH: "res://art/nature/Bush_Common_Flowers.gltf",
	WildsFlora.Kind.BERRY_BUSH: "res://art/wilds/berry_bush.gltf",
	WildsFlora.Kind.BROADLEAF_ROUND: "res://art/nature/CommonTree_1.gltf",
	WildsFlora.Kind.BROADLEAF_TALL: "res://art/nature/CommonTree_2.gltf",
	WildsFlora.Kind.BROADLEAF_SLIM: "res://art/nature/CommonTree_3.gltf",
	WildsFlora.Kind.BROADLEAF_FULL: "res://art/nature/CommonTree_4.gltf",
	WildsFlora.Kind.BROADLEAF_WIDE: "res://art/nature/CommonTree_5.gltf",
	WildsFlora.Kind.APPLE_TREE: "res://art/wilds/apple_tree.gltf",
	WildsFlora.Kind.ORANGE_TREE: "res://art/wilds/orange_tree.gltf",
	WildsFlora.Kind.OLD_TREE_WIDE: "res://art/town/trees/old_tree_4.gltf",
	WildsFlora.Kind.OLD_TREE_TALL: "res://art/town/trees/old_tree_2.gltf",
	WildsFlora.Kind.BLOOM_TREE: "res://art/town/trees/tree_bloom_1.gltf",
	WildsFlora.Kind.PINE_FULL: "res://art/nature/Pine_1.gltf",
	WildsFlora.Kind.PINE_MEDIUM: "res://art/nature/Pine_2.gltf",
	WildsFlora.Kind.PINE_SLIM: "res://art/nature/Pine_3.gltf",
	WildsFlora.Kind.PALM: "res://art/town/palm_9.gltf",
	WildsFlora.Kind.ROCK: "res://art/nature/Rock_Medium_1.gltf",
	WildsFlora.Kind.PEBBLE: "res://art/nature/Pebble_Round_1.gltf",
	WildsFlora.Kind.SPIRE_TALL: "res://art/wilds/spire_tall.gltf",
	WildsFlora.Kind.SPIRE_TWIN: "res://art/wilds/spire_twin.gltf",
	WildsFlora.Kind.SPIRE_STUB: "res://art/wilds/spire_stub.gltf",
}
## Espécie que troca o material do modelo: a moita do kit vem com folha vermelha de outono; no
## mato aberto ela é verde (a vermelha fica para a moita florida e as frutinhas).
const MATERIAL_BY_KIND: Dictionary[WildsFlora.Kind, Material] = {
	WildsFlora.Kind.BUSH: preload("res://art/materials/wilds_bush_leaves.tres"),
}
## Grupo de cada espécie que não é árvore.
const REACH_BY_KIND: Dictionary[WildsFlora.Kind, Reach] = {
	WildsFlora.Kind.GRASS: Reach.GROUND,
	WildsFlora.Kind.GRASS_WISPY: Reach.GROUND,
	WildsFlora.Kind.GRASS_SHORT: Reach.GROUND,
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
	Reach.GROUND: 90.0,
	Reach.SHRUB: 220.0,
	Reach.TREE: 320.0,
}
## Faixa (m) antes do alcance final em que o grupo desvanece suavemente (sem pop seco).
const FADE_MARGIN_BY_REACH: Dictionary[Reach, float] = {
	Reach.GROUND: 18.0,
	Reach.SHRUB: 32.0,
	Reach.TREE: 40.0,
}
## Viés de LOD de malha por grupo para manter bom desempenho com alcances maiores.
const LOD_BIAS_BY_REACH: Dictionary[Reach, float] = {
	Reach.GROUND: 0.65,
	Reach.SHRUB: 0.8,
	Reach.TREE: 0.9,
}
## Grupos que fazem sombra (o chão nunca faz), enquanto o pedaço está com sombra ligada.
const CASTS_SHADOW_BY_REACH: Dictionary[Reach, bool] = {
	Reach.GROUND: false,
	Reach.SHRUB: true,
	Reach.TREE: true,
}
## Espécies que o fogo consome (somem onde o chão queima); árvore, pedra e pináculo ficam.
const BURNS_BY_KIND: Dictionary[WildsFlora.Kind, bool] = {
	WildsFlora.Kind.GRASS: true,
	WildsFlora.Kind.GRASS_WISPY: true,
	WildsFlora.Kind.GRASS_SHORT: true,
	WildsFlora.Kind.FLOWER_SMALL: true,
	WildsFlora.Kind.FLOWER_TALL: true,
	WildsFlora.Kind.PEBBLE: true,
	WildsFlora.Kind.BUSH: true,
	WildsFlora.Kind.FLOWER_BUSH: true,
	WildsFlora.Kind.BERRY_BUSH: true,
}
const OBSTACLE_HEIGHT: float = 4.0
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS

## Peças (Mesh) de cada espécie, tiradas do glTF uma vez só.
static var _meshes_by_kind: Dictionary[int, Array] = {}

var _chunk: WildsChunk
var _body: StaticBody3D
var _shadow_casters: Array[MultiMeshInstance3D] = []
var _burns_by_group: Dictionary[MultiMeshInstance3D, bool] = {}
var _is_shadowed: bool = true


static func build(chunk: WildsChunk) -> WildsChunkContent:
	var content: WildsChunkContent = WildsChunkContent.new()

	content.name = "Content"
	content._chunk = chunk

	for key: int in chunk.flora:
		content._add_group(WildsFlora.kind_of(key), chunk.flora[key])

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


## Anel perto do jogador: liga a colisão dos troncos, pedras e pináculos, ou desliga.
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


## Sombra das plantas altas (arbusto, pedra, árvore): ligada nos anéis até onde a sombra do sol
## alcança. Começa ligada.
func set_shadowed(is_shadowed: bool) -> void:
	var shadow: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if is_shadowed
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	if is_shadowed == _is_shadowed:
		return

	_is_shadowed = is_shadowed

	for caster in _shadow_casters:
		caster.cast_shadow = shadow


func is_shadowed() -> bool:
	return _is_shadowed


func is_solid() -> bool:
	return _body != null


## Cada grupo desenhado de plantas e se a espécie dele queima.
func flora_groups() -> Dictionary[MultiMeshInstance3D, bool]:
	return _burns_by_group


func _add_group(kind: WildsFlora.Kind, transforms: PackedFloat32Array) -> void:
	var reach: Reach = reach_of(kind)
	var material: Material = MATERIAL_BY_KIND.get(kind)

	for mesh: Mesh in meshes_of(kind):
		var group: MultiMeshInstance3D = _add_multimesh(mesh, reach, transforms, material)

		_burns_by_group[group] = BURNS_BY_KIND.get(kind, false)


func _add_multimesh(
	mesh: Mesh, reach: Reach, transforms: PackedFloat32Array, material: Material
) -> MultiMeshInstance3D:
	var multimesh: MultiMesh = MultiMesh.new()
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()

	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	@warning_ignore("integer_division")
	multimesh.instance_count = transforms.size() / FLOATS
	multimesh.buffer = transforms
	instance.multimesh = multimesh
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if CASTS_SHADOW_BY_REACH[reach]
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	instance.visibility_range_end = RANGE_BY_REACH[reach]
	instance.visibility_range_end_margin = FADE_MARGIN_BY_REACH[reach]
	instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	instance.lod_bias = LOD_BIAS_BY_REACH[reach]
	instance.material_override = material
	add_child(instance)

	if CASTS_SHADOW_BY_REACH[reach]:
		_shadow_casters.append(instance)

	return instance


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
