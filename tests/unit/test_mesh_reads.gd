extends GutTest
## Ler uma malha de volta da placa espera a thread de desenho, e a malha de uma planta era lida de
## novo por cada parte do jogo que a usa (inteira, rala de longe, de sombra, da queda): ~390
## leituras, cada uma um quadro travado, no começo do jogo. Lida uma vez por superfície, as outras
## sabem dela.

const TREE: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const USES: Array[WildsThinCrown.Use] = [
	WildsThinCrown.Use.WHOLE, WildsThinCrown.Use.MIDDLE, WildsThinCrown.Use.FAR
]


func _square() -> ArrayMesh:
	var arrays: Array = []
	var mesh: ArrayMesh = ArrayMesh.new()

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(
		[Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3(1.0, 1.0, 0.0)]
	)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	return mesh


func test_a_surface_is_read_from_the_card_once() -> void:
	var mesh: ArrayMesh = _square()
	var reads_before: int = MeshSurfaces.read_count

	for ask in 5:
		MeshSurfaces.arrays_of(mesh, 0)
		MeshLods.of(mesh, 0)

	assert_eq(
		MeshSurfaces.read_count - reads_before, 2, "one read of the arrays, one of the levels"
	)


func test_each_asker_gets_arrays_of_its_own() -> void:
	var mesh: ArrayMesh = _square()
	var first: Array = MeshSurfaces.arrays_of(mesh, 0)
	var vertices: PackedVector3Array = first[Mesh.ARRAY_VERTEX]

	first[Mesh.ARRAY_VERTEX] = null
	vertices[0] = Vector3.ONE * 9.0

	assert_eq(
		(MeshSurfaces.arrays_of(mesh, 0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0],
		Vector3.ZERO,
		"what one asker changes never reaches the next"
	)


## A malha inteira, a rala do meio e a de longe saem da mesma planta: a placa é lida uma vez por
## superfície (as arrays e os níveis), não uma vez por uso.
func test_the_three_crowns_of_a_tree_read_each_surface_once() -> void:
	var tree: Mesh = MeshSurfaces.read(WildsChunkContent.meshes_of(TREE)[0]).to_mesh()
	var reads_before: int = MeshSurfaces.read_count

	for use in USES:
		WildsThinCrown.of(tree, use)

	assert_eq(
		MeshSurfaces.read_count - reads_before,
		tree.get_surface_count() * 2,
		"arrays and levels of each surface, once"
	)
