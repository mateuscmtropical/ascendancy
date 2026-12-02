class_name MeshSurfaces
extends RefCounted
## Cópia na CPU das superfícies de uma malha (arrays + material de cada uma). Ler uma malha de
## volta da placa (surface_get_arrays, get_faces) custa ~1 ms por superfície; o corte de uma peça
## fatiável lia a mesma malha umas cinco vezes e travava o estrondo da explosão. A peça guarda a
## cópia e as metades de um corte já nascem com a delas.

var arrays: Array[Array] = []
var materials: Array[Material] = []


## Lê a malha da placa uma vez.
static func read(mesh: Mesh) -> MeshSurfaces:
	var surfaces: MeshSurfaces = MeshSurfaces.new()

	for surface in mesh.get_surface_count():
		surfaces.add(mesh.surface_get_arrays(surface), mesh.surface_get_material(surface))

	return surfaces


## Superfície sem triângulo (um lado do corte que não ficou com nada dela) fica de fora, como no
## SurfaceTool.commit.
func add(surface_arrays: Array, material: Material) -> void:
	if surface_arrays.is_empty() or surface_arrays[Mesh.ARRAY_VERTEX] == null:
		return

	arrays.append(surface_arrays)
	materials.append(material)


## Todos os vértices de todas as superfícies (para o alcance de um corte e o casco convexo).
func positions() -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()

	for surface_arrays in arrays:
		points.append_array(surface_arrays[Mesh.ARRAY_VERTEX])

	return points


func to_mesh() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()

	for surface in arrays.size():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays[surface])
		mesh.surface_set_material(surface, materials[surface])

	return mesh
