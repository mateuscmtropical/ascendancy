class_name SingleShadow
extends RefCounted
## A sombra de um modelo de várias superfícies numa malha só. Os bichos têm uma superfície por cor
## (casco, corpo, focinho e três do olho) e o mapa de sombra desenhava cada uma, em cada cascata:
## seis ou sete desenhos por bicho onde a cor não conta. A malha da sombra junta as superfícies
## inteiras (posição, normal, ossos e pesos) e os níveis de detalhe de cada uma; a que se vê para de
## fazer sombra, e uma irmã com o mesmo esqueleto, que só o mapa de sombra desenha, faz por ela.

## O que a sombra usa de cada vértice.
const SHADOW_ARRAYS: Array[Mesh.ArrayType] = [
	Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS
]
const SHADOW_NAME_SUFFIX: String = "Shadow"
## Chave das arrays da superfície inteira entre os níveis de detalhe dela.
const WHOLE: StringName = &"whole"

## Malha de várias superfícies -> a de uma só.
static var _joined_by_mesh: Dictionary[Mesh, ArrayMesh] = {}


## Cada malha de model com mais de uma superfície passa a fazer sombra por uma irmã de superfície
## única. Ler a malha espera a thread de desenho: a primeira vez de cada modelo é na carga do mundo
## (prepare), não quando o bicho nasce.
static func cast_from(model: Node3D) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if _casts_many(node):
			_add_caster(node)


## Monta já a malha de sombra de cada malha do modelo scene.
static func prepare(scene: PackedScene) -> void:
	var model: Node = scene.instantiate()

	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if _casts_many(node):
			joined_mesh_of(node.mesh)

	model.free()


## A malha de uma superfície só com todas as de mesh.
static func joined_mesh_of(mesh: Mesh) -> ArrayMesh:
	if not _joined_by_mesh.has(mesh):
		_joined_by_mesh[mesh] = _join(mesh)

	return _joined_by_mesh[mesh]


static func _casts_many(node: MeshInstance3D) -> bool:
	var casts: bool = node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	return casts and node.mesh != null and node.mesh.get_surface_count() > 1


static func _add_caster(node: MeshInstance3D) -> void:
	var caster: MeshInstance3D = MeshInstance3D.new()

	caster.name = str(node.name) + SHADOW_NAME_SUFFIX
	caster.mesh = joined_mesh_of(node.mesh)
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Sem esqueleto, a peça se mexe inteira: a sombra vai presa nela, ou ficaria parada na pose de
	# montagem enquanto a placa, a perna ou o caco andam.
	if node.skin == null:
		node.add_child(caster)

		return

	caster.skin = node.skin
	caster.skeleton = node.skeleton
	caster.transform = node.transform
	node.add_sibling(caster)


static func _join(mesh: Mesh) -> ArrayMesh:
	var joined: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	var indices: PackedInt32Array = PackedInt32Array()
	var levels: Array[Dictionary] = []
	var format: int = mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS

	arrays.resize(Mesh.ARRAY_MAX)

	for surface in mesh.get_surface_count():
		levels.append(_shifted_levels(mesh, surface, _vertex_count(arrays)))
		_append_surface(arrays, levels[-1][WHOLE])

	for level in levels:
		indices.append_array(level[WHOLE][Mesh.ARRAY_INDEX])

	arrays[Mesh.ARRAY_INDEX] = indices
	joined.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], _joined_lods(levels), format
	)

	return joined


static func _vertex_count(arrays: Array) -> int:
	return arrays[Mesh.ARRAY_VERTEX].size() if arrays[Mesh.ARRAY_VERTEX] != null else 0


## Os níveis de detalhe da superfície (tamanho da aresta -> índices) e, em WHOLE, as arrays dela
## inteira, com os índices já contando depois dos first vértices que vêm antes na malha juntada.
static func _shifted_levels(mesh: Mesh, surface: int, first: int) -> Dictionary:
	var levels: Dictionary = MeshLods.of(mesh, surface)
	var whole: Array = MeshSurfaces.arrays_of(mesh, surface)

	for edge: float in levels:
		levels[edge] = _shifted(levels[edge], first)

	whole[Mesh.ARRAY_INDEX] = _shifted(whole[Mesh.ARRAY_INDEX], first)
	levels[WHOLE] = whole

	return levels


static func _shifted(indices: PackedInt32Array, first: int) -> PackedInt32Array:
	var shifted: PackedInt32Array = indices.duplicate()

	for position in shifted.size():
		shifted[position] += first

	return shifted


## Soma os vértices de surface a arrays.
static func _append_surface(arrays: Array, surface: Array) -> void:
	for kind in SHADOW_ARRAYS:
		if surface[kind] != null:
			arrays[kind] = surface[kind] if arrays[kind] == null else arrays[kind] + surface[kind]


## Para cada tamanho de aresta em que alguma superfície troca de nível, todas juntas, cada uma no
## nível que ela mesma teria ali: a sombra juntada leva os mesmos triângulos que as soltas levavam.
static func _joined_lods(levels: Array[Dictionary]) -> Dictionary:
	var edges: Dictionary[float, bool] = {}
	var lods: Dictionary = {}

	for level in levels:
		for edge: Variant in level:
			if edge is float:
				edges[edge] = true

	for edge in edges:
		lods[edge] = _indices_at(levels, edge)

	return lods


static func _indices_at(levels: Array[Dictionary], edge: float) -> PackedInt32Array:
	var indices: PackedInt32Array = PackedInt32Array()

	for level in levels:
		indices.append_array(_level_at(level, edge))

	return indices


## O nível mais leve da superfície que já vale com a aresta edge; nenhum, ela inteira.
static func _level_at(level: Dictionary, edge: float) -> PackedInt32Array:
	var reached: Array = level.keys().filter(
		func(own: Variant) -> bool: return own is float and own <= edge
	)

	return level[reached.max()] if not reached.is_empty() else level[WHOLE][Mesh.ARRAY_INDEX]
