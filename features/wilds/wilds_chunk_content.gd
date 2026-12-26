class_name WildsChunkContent
extends Node3D
## O que nasce em cima de um pedaço do mundo gerado: plantas, pedras e pináculos (um
## MultiMeshInstance3D por espécie e por peça do modelo); só perto do jogador, a colisão dos
## troncos e pedras (set_solid); e a sombra das plantas altas só nos anéis em que a sombra do sol
## chega (set_shadowed; longe ela custa caro, cada grupo entra em todas as cascatas).
## Fica no canto do pedaço (chunk.origin()); as plantas vêm em coordenadas dele. O chão miúdo já
## vem repartido em células de 16 m (WildsFlora), cada uma um grupo que some sozinho perto da
## câmera. A fruta vem no modelo da planta, por isso chunk.fruit não é desenhado aqui.
## Quem mexe numa planta (o chão de cratera afunda e queima, o golpe quebra) passa por place():
## a transformação fica numa cópia do buffer de cada grupo, que sobe para o MultiMesh uma vez por
## quadro (ler o buffer de volta da placa de vídeo, ou mexer instância por instância, engasga).
## chunk.flora guarda as plantas como estão de verdade (sem as quebradas): é a base de quem
## devolve uma planta ao normal. restore() (Destruction.restore_world) refaz as quebradas também.

## Os desenhos de longe (far_draws) vão mudar: planta mexida, copa ou sombra trocada. Sai antes da
## mudança, para quem os juntou com os dos vizinhos (WildsFarGroves) devolvê-los a tempo.
signal far_draws_changed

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
	WildsFlora.Kind.TIER_TREE_WIDE: "res://art/town/trees/tier_tree_1.gltf",
	WildsFlora.Kind.TIER_TREE_BENT: "res://art/town/trees/tier_tree_2.gltf",
	WildsFlora.Kind.PINE_FULL: "res://art/nature/Pine_1.gltf",
	WildsFlora.Kind.PINE_MEDIUM: "res://art/nature/Pine_2.gltf",
	WildsFlora.Kind.PINE_SLIM: "res://art/nature/Pine_3.gltf",
	WildsFlora.Kind.PALM: "res://art/town/palm_9.gltf",
	WildsFlora.Kind.ROCK: "res://art/wilds/boulder.gltf",
	WildsFlora.Kind.PEBBLE: "res://art/nature/Pebble_Round_1.gltf",
	WildsFlora.Kind.SPIRE_TALL: "res://art/wilds/spire_tall.gltf",
	WildsFlora.Kind.SPIRE_TWIN: "res://art/wilds/spire_twin.gltf",
	WildsFlora.Kind.SPIRE_STUB: "res://art/wilds/spire_stub.gltf",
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
## Distância (m) da câmera no meio do sumiço de cada planta (WildsPlantFade).
const RANGE_BY_REACH: Dictionary[Reach, float] = {
	Reach.GROUND: 90.0,
	Reach.SHRUB: 220.0,
	Reach.TREE: 320.0,
}
## Metros para cada lado dessa distância em que ela some aos poucos (sem pop seco).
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
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
## Da planta que saiu.
const NOTHING: Transform3D = Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

## Peças (Mesh) de cada espécie, tiradas do glTF uma vez só.
static var _meshes_by_kind: Dictionary[int, Array] = {}

## Os tocos e troncos que o estrago deixou.
var remnants: WildsRemnants = WildsRemnants.new()
## Montado aos poucos (build com is_whole falso): o que falta chamar, uma espécie cada.
var unraised: Array[Callable] = []

var _chunk: WildsChunk
var _body: WildsObstacles
var _shadow_casters: Array[MultiMeshInstance3D] = []
## Grupos que só existem no mapa de sombra (ver WildsThinCrown): sem sombra, somem.
var _shadow_only: Array[MultiMeshInstance3D] = []
var _burns_by_group: Dictionary[MultiMeshInstance3D, bool] = {}
var _is_shadowed: bool = true
var _crown: WildsThinCrown.Use = WildsThinCrown.Use.WHOLE
## Malha inteira de cada grupo de árvore e arbusto, que de longe dá lugar à de copa rala.
var _whole_mesh_by_group: Dictionary[MultiMeshInstance3D, Mesh] = {}
## Chave de chunk.flora de cada grupo e os grupos (peças do modelo) de cada chave.
var _key_by_group: Dictionary[MultiMeshInstance3D, int] = {}
var _groups_by_key: Dictionary[int, Array] = {}
## Transformações de cada grupo como estão agora (o que o MultiMesh vai receber).
var _live_by_group: Dictionary[MultiMeshInstance3D, PackedFloat32Array] = {}
var _dirty_groups: Dictionary[MultiMeshInstance3D, bool] = {}
var _falling: WildsFallingPieces = WildsFallingPieces.new()
## O que o estrago mudou, como era antes dele (chave -> transformações; os obstáculos que saíram).
var _whole_by_key: Dictionary[int, PackedFloat32Array] = {}
var _removed_obstacles: Array[Vector3] = []


static func build(
	chunk: WildsChunk, crown: WildsThinCrown.Use = WildsThinCrown.Use.WHOLE, is_whole: bool = true
) -> WildsChunkContent:
	var content: WildsChunkContent = WildsChunkContent.new()

	content.name = "Content"
	content._chunk = chunk
	content._crown = crown
	content.remnants.name = "Remnants"
	content.add_child(content.remnants)

	for key: int in chunk.flora:
		content.unraised.append(content._add_group.bind(key, chunk.flora[key]))

	while is_whole and not content.unraised.is_empty():
		content.unraised.pop_front().call()

	return content


## Peças do modelo de uma espécie (casca, folhas, fruta...), na ordem do glTF, com shader pictórico
## aplicado apenas às superfícies de folha.
static func meshes_of(kind: WildsFlora.Kind) -> Array:
	var model: PackedScene
	var instance: Node
	var meshes: Array

	if _meshes_by_kind.has(kind):
		return _meshes_by_kind[kind]

	model = load(MODEL_BY_KIND[kind])
	instance = model.instantiate()
	meshes = WildsFoliage.meshes_with_foliage(instance)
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

	_body = WildsObstacles.of(_chunk)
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

	far_draws_changed.emit()
	_is_shadowed = is_shadowed

	for caster in _shadow_casters:
		caster.cast_shadow = shadow
		_show_crown(caster)

	for caster in _shadow_only:
		caster.visible = is_shadowed


## Troca as copas pelas que bastam à distância do pedaço, e o detalhe dos troncos.
func set_crown(use: WildsThinCrown.Use) -> void:
	if use != _crown:
		far_draws_changed.emit()
		_crown = use

		for group in _whole_mesh_by_group:
			_show_crown(group)


func is_solid() -> bool:
	return _body != null


## Longe, sem sombra e com as plantas quietas: os grupos de árvore, arbusto e pedra que se desenham
## e as plantas de cada um. Senão, nada.
func far_draws() -> Dictionary[MultiMeshInstance3D, PackedFloat32Array]:
	var draws: Dictionary[MultiMeshInstance3D, PackedFloat32Array] = {}
	var is_quiet: bool = not is_falling() and not _dirty_groups.keys().any(_is_tall)

	if _crown != WildsThinCrown.Use.FAR or _is_shadowed or not is_quiet:
		return draws

	for group in _whole_mesh_by_group:
		draws[group] = _live_by_group[group]

	return draws


## Cada grupo desenhado de plantas e se a espécie dele queima.
func flora_groups() -> Dictionary[MultiMeshInstance3D, bool]:
	return _burns_by_group


func chunk() -> WildsChunk:
	return _chunk


func key_of(group: MultiMeshInstance3D) -> int:
	return _key_by_group[group]


## Grupos (um por peça do modelo) das plantas da chave de chunk.flora.
func groups_of(key: int) -> Array:
	return _groups_by_key.get(key, [])


## Planta index do grupo como está desenhada agora (coordenadas do pedaço).
func placed_transform(group: MultiMeshInstance3D, index: int) -> Transform3D:
	return WildsChunk.read_transform(_live_by_group[group], index * FLOATS)


## Planta index da chave como ela está de verdade (chunk.flora; a quebrada já vem quebrada).
func base_transform(key: int, index: int) -> Transform3D:
	return WildsChunk.read_transform(_chunk.flora[key], index * FLOATS)


## Desenha a planta index do grupo em placed (sobe para a placa de vídeo no fim do quadro).
func place(group: MultiMeshInstance3D, index: int, placed: Transform3D) -> void:
	WildsChunk.write_transform(_live_by_group[group], index * FLOATS, placed)
	_falling.place(group, index, placed)
	_mark_dirty(group)


## Troca o desenho de group de was (vazio: seja qual for) para now (iguais: nada sobe); false se
## não é was ou cai árvore.
func swap(group: MultiMeshInstance3D, was: PackedFloat32Array, now: PackedFloat32Array) -> bool:
	var is_was: bool = was.is_empty() or _live_by_group[group] == was
	var is_drawn: bool = not _falling.has(group) and is_was

	if is_drawn and now != was:
		_live_by_group[group] = now.duplicate()
		_mark_dirty(group)

	return is_drawn


## A árvore plant (chave, índice), já gravada deitada, aparece em pé e cai como path diz.
func drop(plant: Vector2i, path: Vector4) -> void:
	for group: MultiMeshInstance3D in groups_of(plant.x):
		_falling.drop(group, WildsFlora.kind_of(plant.x), plant.y, path, _live_by_group[group])
		_mark_dirty(group)


## Todas as que caíam já deitaram.
func finish_falls() -> void:
	_falling.finish(_mark_dirty)


func is_falling() -> bool:
	return not _falling.is_empty()


## Tira o tronco ou a pedra em que se esbarra da planta com o pé em spot (x, z do pedaço).
func remove_obstacle_at(spot: Vector2) -> void:
	var index: int = _chunk.obstacle_feet.find(spot)

	if index < 0:
		return

	_removed_obstacles.append(_chunk.obstacles[index])
	_chunk.obstacles.remove_at(index)
	_chunk.obstacle_feet.remove_at(index)

	if _body:
		_body.remove(index)


## Muda a planta de verdade (quebrada, amassada): chunk.flora e todas as peças dela, desenhadas no
## chão que subiu shift metros (negativo, desceu).
func set_base(key: int, index: int, placed: Transform3D, shift: float = 0.0) -> void:
	var drawn: Transform3D = placed.translated(Vector3.UP * shift)
	var base: PackedFloat32Array = _chunk.flora[key]

	_remember_whole(key)
	WildsChunk.write_transform(base, index * FLOATS, placed)
	_chunk.flora[key] = base

	for group: MultiMeshInstance3D in groups_of(key):
		place(group, index, drawn)
		_falling.land(group, index)


## Muda de verdade e de uma vez as plantas que um golpe leva e, com lays, também as que ele deita.
func take_out(swept: WildsSweptGroup, lays: bool) -> void:
	_remember_whole(swept.key)
	_chunk.flora[swept.key] = swept.changed_from(_chunk.flora[swept.key], lays)

	for piece: MultiMeshInstance3D in groups_of(swept.key):
		_live_by_group[piece] = swept.changed_from(_live_by_group[piece], lays)
		_falling.follow(piece, swept, _live_by_group[piece], lays)
		_mark_dirty(piece)

	for post in swept.gone_posts + (swept.laid_posts if lays else PackedVector2Array()):
		remove_obstacle_at(post)


## Tudo o que o estrago mudou volta a ser como nasceu: plantas, troncos que barram, nenhum resto.
func restore() -> void:
	finish_falls()

	for key in _whole_by_key:
		_chunk.flora[key] = _whole_by_key[key]
		_redraw(key)

	for obstacle in _removed_obstacles:
		_chunk.obstacles.append(obstacle)
		_chunk.obstacle_feet.append(Vector2(obstacle.x, obstacle.z))

		if _body:
			_body.add(_chunk, obstacle)

	remnants.clear()
	_whole_by_key.clear()
	_removed_obstacles.clear()
	remove_from_group(Destruction.RESTORABLE_GROUP)


func _remember_whole(key: int) -> void:
	if _whole_by_key.has(key):
		return

	_whole_by_key[key] = _chunk.flora[key].duplicate()
	add_to_group(Destruction.RESTORABLE_GROUP)


func _mark_dirty(group: MultiMeshInstance3D) -> void:
	if _dirty_groups.is_empty():
		_upload_dirty_groups.call_deferred()

	# O chão miúdo (relva queimada, varrida) não mexe nos desenhos de longe.
	if _is_tall(group) and not _dirty_groups.has(group):
		far_draws_changed.emit()

	_dirty_groups[group] = true


func _is_tall(group: MultiMeshInstance3D) -> bool:
	return _whole_mesh_by_group.has(group)


func _redraw(key: int) -> void:
	for group: MultiMeshInstance3D in groups_of(key):
		_live_by_group[group] = _chunk.flora[key].duplicate()
		_mark_dirty(group)


func _add_group(key: int, transforms: PackedFloat32Array) -> void:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var reach: Reach = reach_of(kind)
	var meshes: Array = meshes_of(kind)

	_groups_by_key[key] = []

	for mesh: Mesh in meshes:
		var is_crown: bool = reach != Reach.GROUND
		var first: Mesh = mesh if is_crown else WildsPlantFade.worn_at(mesh, kind, _crown)
		var group: MultiMeshInstance3D = _add_multimesh(first, kind, transforms)

		_register_group(group, key, transforms)

		if is_crown:
			_whole_mesh_by_group[group] = mesh
			_add_shadow(group, mesh, transforms)
			_show_crown(group)


func _register_group(group: MultiMeshInstance3D, key: int, transforms: PackedFloat32Array) -> void:
	_burns_by_group[group] = BURNS_BY_KIND.get(WildsFlora.kind_of(key), false)
	_key_by_group[group] = key
	_groups_by_key[key].append(group)
	_live_by_group[group] = transforms.duplicate()


## A copa de mesh que dá para ralear faz sombra pela malha rala, que só o mapa de sombra vê.
func _add_shadow(group: MultiMeshInstance3D, mesh: Mesh, transforms: PackedFloat32Array) -> void:
	var key: int = _key_by_group[group]
	var shadow_mesh: Mesh = WildsThinCrown.of(mesh, WildsThinCrown.Use.SHADOW)
	var caster: MultiMeshInstance3D

	if shadow_mesh == mesh:
		_shadow_casters.append(group)
		return

	caster = _add_multimesh(shadow_mesh, WildsFlora.kind_of(key), transforms)
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_only.append(caster)
	_register_group(caster, key, transforms)


## A malha e o detalhe do grupo neste anel. Com árvore caindo, a malha só troca quando ela termina.
func _show_crown(group: MultiMeshInstance3D) -> void:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(_key_by_group[group])
	var whole: Mesh = _whole_mesh_by_group[group]
	var casts: bool = group.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var thin: Mesh = WildsThinCrown.of(whole, _crown)
	var worn: Mesh = WildsPlantFade.worn_at(thin, kind, _crown, casts)

	group.lod_bias = LOD_BIAS_BY_REACH[reach_of(kind)] * WildsThinCrown.detail_of(whole, _crown)

	if _falling.has(group):
		_falling.stand_as(group, worn)
	elif group.multimesh.mesh != worn:
		group.multimesh.mesh = worn


func _upload_dirty_groups() -> void:
	for group in _dirty_groups:
		if _falling.has(group):
			_falling.upload(group)
		else:
			group.multimesh.buffer = _live_by_group[group]

	_dirty_groups.clear()


func _add_multimesh(
	mesh: Mesh, kind: WildsFlora.Kind, transforms: PackedFloat32Array
) -> MultiMeshInstance3D:
	var reach: Reach = reach_of(kind)
	var multimesh: MultiMesh = MultiMesh.new()
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()

	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	@warning_ignore("integer_division")
	multimesh.instance_count = transforms.size() / FLOATS

	if CASTS_SHADOW_BY_REACH[reach]:
		WildsThinCrown.allow_swaps(multimesh)
	else:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	multimesh.buffer = transforms
	instance.multimesh = multimesh
	instance.visibility_range_end = WildsPlantFade.group_end_of(kind)
	instance.lod_bias = LOD_BIAS_BY_REACH[reach]
	add_child(instance)

	return instance
