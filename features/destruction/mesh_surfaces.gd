class_name MeshSurfaces
extends RefCounted
## Cópia na CPU das superfícies de uma malha (arrays + material de cada uma). Ler uma malha de
## volta da placa (surface_get_arrays, get_faces) custa ~1 ms por superfície; o corte de uma peça
## fatiável lia a mesma malha umas cinco vezes e travava o estrondo da explosão. A peça guarda a
## cópia e as metades de um corte já nascem com a delas.

## Quantas vezes uma superfície foi lida de verdade da placa e quanto tempo (µs) isso levou: o que
## o jogo lê aqui conta para os testes e para a medida sem tela.
static var read_count: int = 0
static var read_usec: int = 0

## Malha -> superfície -> arrays já lidas. A malha das plantas é lida por quem monta a inteira, a
## rala de longe, a de sombra e a da queda, e cada leitura espera a thread de desenho (um quadro
## travado por superfície, ~390 vezes no começo do jogo). Lida uma vez, as outras saem daqui. Só
## para malhas que vivem o jogo todo (plantas, bichos): peça que se parte e some não entra.
static var _arrays_by_mesh: Dictionary[Mesh, Dictionary] = {}

var arrays: Array[Array] = []
var materials: Array[Material] = []


## Lê a malha da placa uma vez.
static func read(mesh: Mesh) -> MeshSurfaces:
	var surfaces: MeshSurfaces = MeshSurfaces.new()

	for surface in mesh.get_surface_count():
		surfaces.add(mesh.surface_get_arrays(surface), mesh.surface_get_material(surface))

	return surfaces


## As arrays da superfície de uma malha de vida longa, lidas da placa só na primeira vez. Cada
## chamada recebe a sua cópia funda (vetores incluídos, que o motor passa por referência): quem muda
## um vértice ou uma entrada não mexe na dos outros.
static func arrays_of(mesh: Mesh, surface: int) -> Array:
	var by_surface: Dictionary = _arrays_by_mesh.get_or_add(mesh, {})
	var started: int = Time.get_ticks_usec()

	if not by_surface.has(surface):
		by_surface[surface] = mesh.surface_get_arrays(surface)
		read_count += 1
		read_usec += Time.get_ticks_usec() - started

	return by_surface[surface].duplicate(true)


## Como read, mas por arrays_of: para malhas de vida longa que várias partes do jogo leem.
static func read_cached(mesh: Mesh) -> MeshSurfaces:
	var surfaces: MeshSurfaces = MeshSurfaces.new()

	for surface in mesh.get_surface_count():
		surfaces.add(arrays_of(mesh, surface), mesh.surface_get_material(surface))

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
