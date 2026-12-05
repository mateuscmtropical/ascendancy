class_name WildsTreeCut
extends RefCounted
## Uma árvore do mundo gerado partida em duas no plano da lâmina (plane, no modelo): standing fica
## de pé e loose escorrega. slice() é a conta pesada (~15 ms) e roda numa thread; finish() faz as
## malhas. As duas metades usam os mesmos vértices, com os do corte no fim: só os triângulos são
## repartidos, e os que a lâmina atravessa viram três.

## Lado do modelo com menos que isto (m) não vale o corte.
const MIN_SIDE: float = 0.3
## Lenho claro com anéis, do miolo à casca.
const WOOD_LIGHT: Color = Color("e8c48c")
const WOOD_RING: Color = Color("c08f58")
const RINGS: int = 5
## Pontos do corte a menos que isto (m) são o mesmo: as costuras da casca repetem vértices.
const WELD: float = 0.002
## Tronco que sobra mais baixo que isto não barra ninguém.
const MIN_POST: float = 0.4
const STANDING: int = 0
const LOOSE: int = 1

static var _surfaces_by_kind: Dictionary[WildsFlora.Kind, MeshSurfaces] = {}
static var _wood: StandardMaterial3D

## Null se a lâmina não atravessa a árvore.
var standing: ArrayMesh
var loose: ArrayMesh

var _kind: WildsFlora.Kind
var _plane: Plane
var _source: MeshSurfaces
var _bounds: AABB
var _rings: StandardMaterial3D
var _halves: Array[MeshSurfaces] = []


func _init(kind: WildsFlora.Kind, plane: Plane) -> void:
	_kind = kind
	_plane = plane
	_source = surfaces_of(kind)
	_bounds = WildsFloraBreaker.whole(kind).get_aabb()
	_rings = _wood_material()


## Cópia do modelo na CPU, lida da placa uma vez por espécie.
static func surfaces_of(kind: WildsFlora.Kind) -> MeshSurfaces:
	if not _surfaces_by_kind.has(kind):
		_surfaces_by_kind[kind] = MeshSurfaces.read_cached(WildsFloraBreaker.whole(kind))

	return _surfaces_by_kind[kind]


func slice() -> void:
	var halves: Array[MeshSurfaces] = [MeshSurfaces.new(), MeshSurfaces.new()]
	var wounds: PackedVector3Array = PackedVector3Array()

	if not _crosses():
		return

	for surface in _source.arrays.size():
		var crossings: PackedVector3Array = _split(surface, halves)

		if WildsFloraBreaker.is_bark(_source.materials[surface]):
			wounds.append_array(crossings)

	_cover_wounds(wounds, halves)
	_halves = halves


func finish() -> void:
	if _halves.is_empty():
		return

	standing = _halves[STANDING].to_mesh()
	loose = _halves[LOOSE].to_mesh()
	_halves = []


## Põe o que sobrou em pé no pedaço: a malha e, no tronco, um poste da altura do corte.
func stand_in(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	var size: Vector3 = WildsFloraBreaker.size_of(_kind, placed)
	var height: float = _height_on_trunk() * placed.basis.get_scale().y

	content.remnants.add(plant, standing, placed)
	content.remove_obstacle_at(Vector2(placed.origin.x, placed.origin.z))

	# ponytail: a metade de pé de um corte na vertical barra como o tronco inteiro.
	if height >= MIN_POST:
		content.remnants.add_post(plant, placed.origin, size.x, minf(height, size.z))


## O casco da árvore inteira sem o que ficou abaixo da lâmina. scale: a escala da planta.
func trim(hull: ConvexPolygonShape3D, scale: Vector3) -> ConvexPolygonShape3D:
	var trimmed: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var points: PackedVector3Array = PackedVector3Array()

	for point in hull.points:
		var on_model: Vector3 = point / scale
		var onto: Vector3 = _raised(on_model) if _plane.distance_to(on_model) < 0.0 else on_model

		points.append(onto * scale)

	trimmed.points = points

	return trimmed


## O ponto subido até a lâmina; com ela quase em pé, levado de lado.
func _raised(point: Vector3) -> Vector3:
	if absf(_plane.normal.y) < Impact.SLOPED_BLADE:
		return _plane.project(point)

	return point - Vector3.UP * _plane.distance_to(point) / _plane.normal.y


## Altura (no modelo) em que a lâmina cruza o meio do tronco; com ela em pé, a da árvore.
func _height_on_trunk() -> float:
	if absf(_plane.normal.y) < Impact.SLOPED_BLADE:
		return INF

	return maxf(_plane.d / _plane.normal.y, 0.0)


func _crosses() -> bool:
	var highest: Vector3 = _bounds.get_support(_plane.normal)
	var lowest: Vector3 = _bounds.get_support(-_plane.normal)

	return _plane.distance_to(highest) > MIN_SIDE and _plane.distance_to(lowest) < -MIN_SIDE


## Reparte os triângulos da superfície nas duas metades e devolve os pontos do corte, de dois em
## dois (cada par é a linha da lâmina num triângulo).
func _split(surface: int, halves: Array[MeshSurfaces]) -> PackedVector3Array:
	var arrays: Array = _source.arrays[surface].duplicate(true)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var distances: PackedFloat32Array = PackedFloat32Array()
	var sides: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	var crossings: PackedVector3Array = PackedVector3Array()
	var original_count: int = vertices.size()

	distances.resize(original_count)

	for index in original_count:
		distances[index] = _plane.distance_to(vertices[index])

	for first in range(0, indices.size(), 3):
		var corners: PackedInt32Array = indices.slice(first, first + 3)
		var above: int = (
			int(distances[corners[0]] >= 0.0)
			+ int(distances[corners[1]] >= 0.0)
			+ int(distances[corners[2]] >= 0.0)
		)

		if above == 0 or above == 3:
			sides[LOOSE if above == 3 else STANDING].append_array(corners)
		else:
			_split_triangle(arrays, corners, distances, sides, above == 1)

	vertices = arrays[Mesh.ARRAY_VERTEX]

	for added in range(original_count, vertices.size()):
		crossings.append(vertices[added])

	for side in halves.size():
		_add_side(halves[side], arrays, sides[side], _source.materials[surface])

	return crossings


## Um canto fica sozinho de um lado (is_lone_above: em cima): ele e os dois pontos da lâmina fazem
## um triângulo; os outros dois cantos e esses pontos, dois.
func _split_triangle(
	arrays: Array,
	corners: PackedInt32Array,
	distances: PackedFloat32Array,
	sides: Array[PackedInt32Array],
	is_lone_above: bool
) -> void:
	var turn: int = 0
	var lone: int
	var second: int
	var third: int
	var cut: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var lone_side: int = LOOSE if is_lone_above else STANDING

	while (distances[corners[turn]] >= 0.0) != is_lone_above:
		turn += 1

	lone = corners[turn]
	second = corners[(turn + 1) % 3]
	third = corners[(turn + 2) % 3]
	_add_between(arrays, lone, second, distances)
	_add_between(arrays, lone, third, distances)
	sides[lone_side].append_array([lone, cut, cut + 1])
	sides[1 - lone_side].append_array([cut, second, third, cut, third, cut + 1])


## Vértice novo onde a lâmina cruza a aresta from-to, com tudo (normal, cor, UV) misturado.
func _add_between(arrays: Array, from: int, to: int, distances: PackedFloat32Array) -> void:
	var share: float = distances[from] / (distances[from] - distances[to])

	for attribute: int in [
		Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV
	]:
		var values: Variant = arrays[attribute]

		if values != null:
			values.append(values[from].lerp(values[to], share))
			arrays[attribute] = values

	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]

		tangents.append_array(tangents.slice(from * 4, from * 4 + 4))
		arrays[Mesh.ARRAY_TANGENT] = tangents


static func _add_side(
	half: MeshSurfaces, arrays: Array, indices: PackedInt32Array, material: Material
) -> void:
	var own: Array = arrays.duplicate()

	if indices.is_empty():
		return

	own[Mesh.ARRAY_INDEX] = indices
	half.add(own, material)


## Uma tampa de lenho por tronco ou galho cortado, nas duas metades.
func _cover_wounds(wounds: PackedVector3Array, halves: Array[MeshSurfaces]) -> void:
	for outline in _outlines(wounds):
		halves[STANDING].add(_cap(outline, _plane.normal), _rings)
		halves[LOOSE].add(_cap(outline, -_plane.normal), _rings)


## Leque do meio até o contorno convexo de outline, de frente para outward, com os anéis no UV.
static func _cap(outline: PackedVector3Array, outward: Vector3) -> Array:
	var arrays: Array = []
	var facing: Basis = Basis(Quaternion(Vector3.UP, outward))
	var middle: Vector3 = Vector3.ZERO
	var flat: PackedVector2Array = PackedVector2Array()
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array([Vector2.ONE / 2.0])
	var indices: PackedInt32Array = PackedInt32Array()

	for point in outline:
		middle += point / outline.size()

	for point in outline:
		var local: Vector3 = (point - middle) * facing

		flat.append(Vector2(local.x, local.z))

	vertices.append(middle)

	for corner in Geometry2D.convex_hull(flat):
		vertices.append(middle + facing * Vector3(corner.x, 0.0, corner.y))
		uvs.append((corner.normalized() + Vector2.ONE) / 2.0)

	for corner in range(1, vertices.size() - 1):
		indices.append_array([0, corner, corner + 1])

	if indices.is_empty():
		return []

	normals.resize(vertices.size())
	normals.fill(outward)
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	return arrays


## Os pares de pontos de wounds que se tocam, juntos: um contorno por galho cortado.
static func _outlines(wounds: PackedVector3Array) -> Array[PackedVector3Array]:
	var neighbors: Dictionary[Vector3i, Array] = {}
	var outlines: Array[PackedVector3Array] = []

	for first in range(0, wounds.size(), 2):
		var here: Vector3i = Vector3i((wounds[first] / WELD).round())
		var there: Vector3i = Vector3i((wounds[first + 1] / WELD).round())

		neighbors.get_or_add(here, []).append(there)
		neighbors.get_or_add(there, []).append(here)

	while not neighbors.is_empty():
		outlines.append(_take_outline(neighbors))

	return outlines


static func _take_outline(neighbors: Dictionary[Vector3i, Array]) -> PackedVector3Array:
	var outline: PackedVector3Array = PackedVector3Array()
	var waiting: Array = [neighbors.keys()[0]]

	while not waiting.is_empty():
		var spot: Vector3i = waiting.pop_back()

		if neighbors.has(spot):
			outline.append(Vector3(spot) * WELD)
			waiting.append_array(neighbors[spot])
			neighbors.erase(spot)

	return outline


static func _wood_material() -> StandardMaterial3D:
	var rings: GradientTexture2D = GradientTexture2D.new()
	var tones: Gradient = Gradient.new()

	if _wood != null:
		return _wood

	tones.offsets = range(RINGS * 2).map(
		func(tone: int) -> float: return float(tone) / (RINGS * 2 - 1)
	)
	tones.colors = range(RINGS * 2).map(
		func(tone: int) -> Color: return WOOD_LIGHT if tone % 2 == 0 else WOOD_RING
	)
	rings.gradient = tones
	rings.fill = GradientTexture2D.FILL_RADIAL
	rings.fill_from = Vector2.ONE / 2.0
	rings.fill_to = Vector2(1.0, 0.5)
	_wood = StandardMaterial3D.new()
	_wood.albedo_texture = rings
	_wood.roughness = 0.9

	return _wood
