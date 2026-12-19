extends GutTest
## A sombra dos bichos numa malha só (features/hub/single_shadow.gd): o mapa de sombra desenhava
## cada superfície de cor de cada bicho, em cada cascata.

const COW: PackedScene = preload("res://art/town/farm/animals/cow.gltf")
const MODELS: Array[PackedScene] = [
	COW,
	preload("res://art/town/farm/animals/pig.gltf"),
	preload("res://art/town/farm/animals/horse.gltf"),
	preload("res://art/town/farm/animals/zebra.gltf"),
]
const SHADOWS_ONLY: int = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func test_an_animal_casts_its_shadow_with_one_draw() -> void:
	for scene in MODELS:
		var model: Node3D = add_child_autofree(scene.instantiate())
		var before: int = _shadow_surfaces(model)

		SingleShadow.cast_from(model)

		assert_gt(before, 4, "o modelo tem uma superfície por cor")
		assert_eq(_shadow_surfaces(model), 1, scene.resource_path)


## A sombra é a do corpo inteiro: todos os vértices e triângulos, na ordem das superfícies, presos
## aos mesmos ossos com os mesmos pesos.
func test_the_shadow_mesh_is_the_whole_body() -> void:
	var body: MeshInstance3D = _body_of(add_child_autofree(COW.instantiate()))
	var joined: Array = SingleShadow.joined_mesh_of(body.mesh).surface_get_arrays(0)
	var first: int = 0

	for surface in body.mesh.get_surface_count():
		var arrays: Array = body.mesh.surface_get_arrays(surface)
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		var bones: int = arrays[Mesh.ARRAY_BONES].size() / count

		assert_eq(joined[Mesh.ARRAY_VERTEX].slice(first, first + count), arrays[Mesh.ARRAY_VERTEX])
		assert_eq(
			joined[Mesh.ARRAY_BONES].slice(first * bones, (first + count) * bones),
			arrays[Mesh.ARRAY_BONES]
		)
		assert_eq(
			joined[Mesh.ARRAY_WEIGHTS].slice(first * bones, (first + count) * bones),
			arrays[Mesh.ARRAY_WEIGHTS]
		)
		first += count

	assert_eq(joined[Mesh.ARRAY_VERTEX].size(), first)
	assert_eq(joined[Mesh.ARRAY_INDEX].size(), _index_count(body.mesh))
	assert_eq(joined[Mesh.ARRAY_INDEX][-1] < first, true)


## De longe cada superfície trocava sozinha por um nível mais leve; a malha juntada troca nos
## mesmos tamanhos de aresta e leva, em cada um, os triângulos que as superfícies soltas levariam.
func test_the_shadow_mesh_keeps_the_levels_of_detail_of_every_surface() -> void:
	for scene in MODELS:
		var body: MeshInstance3D = _body_of(add_child_autofree(scene.instantiate()))
		var joined: Dictionary = MeshLods.of(SingleShadow.joined_mesh_of(body.mesh), 0)
		var apart: Array = range(body.mesh.get_surface_count()).map(
			func(surface: int) -> Dictionary: return MeshLods.of(body.mesh, surface)
		)
		var edges: Dictionary = {}

		for levels: Dictionary in apart:
			edges.merge(levels)

		assert_gt(edges.size(), 3, scene.resource_path)
		assert_eq(joined.size(), edges.size())

		for edge: float in edges:
			assert_eq(joined[edge].size(), _index_count_at(body.mesh, apart, edge))


func test_the_shadow_follows_the_same_skeleton_and_nothing_else_changes() -> void:
	var model: Node3D = add_child_autofree(COW.instantiate())
	var body: MeshInstance3D = _body_of(model)
	var caster: MeshInstance3D

	SingleShadow.cast_from(model)
	caster = body.get_parent().get_node(str(body.name) + SingleShadow.SHADOW_NAME_SUFFIX)

	assert_eq(caster.cast_shadow, SHADOWS_ONLY, "só o mapa de sombra a desenha")
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_true(body.visible, "o bicho continua desenhado com as cores dele")
	assert_eq(caster.skin, body.skin)
	assert_eq(caster.get_node(caster.skeleton), body.get_node(body.skeleton))
	assert_eq(caster.transform, body.transform)


func test_every_animal_of_a_species_shares_the_shadow_mesh() -> void:
	var first: Node3D = add_child_autofree(COW.instantiate())
	var second: Node3D = add_child_autofree(COW.instantiate())

	SingleShadow.prepare(COW)
	SingleShadow.cast_from(first)
	SingleShadow.cast_from(second)

	assert_eq(_caster_of(first).mesh, _caster_of(second).mesh)
	assert_eq(_caster_of(first).mesh, SingleShadow.joined_mesh_of(_body_of(first).mesh))


func test_farm_animals_cast_one_shadow() -> void:
	var animal: CreatureBody = add_child_autofree(CreatureBody.new())

	animal.build(Creature.Species.COW, false)

	assert_eq(_shadow_surfaces(animal._model), 1)


## Superfícies que o mapa de sombra desenha.
func _shadow_surfaces(model: Node) -> int:
	var count: int = 0

	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			count += node.mesh.get_surface_count()

	return count


func _body_of(model: Node) -> MeshInstance3D:
	var bodies: Array = model.find_children("*", "MeshInstance3D", true, false).filter(
		func(node: MeshInstance3D) -> bool: return node.cast_shadow != SHADOWS_ONLY
	)

	return bodies[0]


func _caster_of(model: Node) -> MeshInstance3D:
	var casters: Array = model.find_children("*", "MeshInstance3D", true, false).filter(
		func(node: MeshInstance3D) -> bool: return node.cast_shadow == SHADOWS_ONLY
	)

	return casters[0]


func _index_count(mesh: Mesh) -> int:
	var count: int = 0

	for surface in mesh.get_surface_count():
		count += mesh.surface_get_array_index_len(surface)

	return count


## Índices que as superfícies soltas levam, juntas, com a aresta edge.
func _index_count_at(mesh: Mesh, apart: Array, edge: float) -> int:
	var count: int = 0

	for surface in apart.size():
		var reached: Array = apart[surface].keys().filter(
			func(own: float) -> bool: return own <= edge
		)
		var whole: int = mesh.surface_get_array_index_len(surface)

		count += apart[surface][reached.max()].size() if not reached.is_empty() else whole

	return count
