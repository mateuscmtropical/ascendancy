class_name PlaneSlicer
extends RefCounted
## Parte uma malha convexa em duas por um plano, na hora (o corte da lâmina no morro passa onde
## ela passou de verdade, não numa fatia pronta). Cada triângulo é recortado nos dois lados do
## plano, levando normal e UV junto; a ferida plana ganha uma tampa no material de terra crua com
## UV pelo mundo, como `earth_inner` do gerador (tools_src/build_destructibles.py). Função pura:
## a mesma malha e o mesmo plano dão sempre o mesmo resultado (rede manda só o Impact).

## Lado mais fino que isto não vale o corte (lasca): a peça fica inteira.
const MIN_SLIVER: float = 0.25
## Crista mais baixa que isto não é aparada: de MIN_CREST a MIN_SLIVER o corte apara a peça e joga
## fora a lasca, senão ela ficaria de meio-fio na frente do topo que escorrega.
const MIN_CREST: float = 0.04
## Metros por repetição da textura na tampa (`earth_inner`: modo "world", 1,6 m).
const CAP_UV_METERS: float = 1.6
const BELOW: int = 0
const ABOVE: int = 1


## Devolve [malha de baixo, malha de cima] (o "cima" é o lado para onde a normal do plano
## aponta), ou [] se o plano não atravessa a peça com folga dos dois lados.
static func split(mesh: Mesh, plane: Plane, cap_material: Material) -> Array[ArrayMesh]:
	var halves: Array[MeshSurfaces] = split_surfaces(MeshSurfaces.read(mesh), plane, cap_material)

	if halves.is_empty():
		return []

	return [halves[BELOW].to_mesh(), halves[ABOVE].to_mesh()]


## O mesmo corte sobre a cópia na CPU das superfícies (sem ler a malha da placa).
static func split_surfaces(
	source: MeshSurfaces, plane: Plane, cap_material: Material
) -> Array[MeshSurfaces]:
	var builders: Array[Array] = [[], []]
	var cap_points: PackedVector3Array = PackedVector3Array()
	var reach: Vector2 = _reach_on_both_sides(source.positions(), plane)
	var winding: float = _winding_of(source.arrays[0])
	var below: MeshSurfaces
	var above: MeshSurfaces

	if reach.x < MIN_SLIVER or reach.y < MIN_CREST:
		return []

	for surface in source.arrays.size():
		_split_surface(source.arrays[surface], plane, builders, cap_points)

	below = _finish(builders[BELOW], source.materials)
	above = _finish(builders[ABOVE], source.materials)
	below.add(_cap(cap_points, plane, plane.normal, winding).commit_to_arrays(), cap_material)
	above.add(_cap(cap_points, plane, -plane.normal, winding).commit_to_arrays(), cap_material)

	return [below, above]


## O que um corte no plano (do mundo) solta da peça: ela mesma se está toda acima dele, a metade de
## cima se ele a atravessa, null se ela fica toda (menos uma lasca aparada) abaixo.
static func cut_loose(piece: BreakablePiece, plane: Plane) -> BreakablePiece:
	var local_plane: Plane = piece.global_transform.affine_inverse() * plane
	var reach: Vector2 = _reach_on_both_sides(piece.surfaces().positions(), local_plane)
	var upper: BreakablePiece

	if reach.y < MIN_CREST:
		return null

	if reach.x < MIN_SLIVER:
		return piece

	upper = split_piece(piece, plane)

	if reach.y >= MIN_SLIVER:
		return upper

	upper.free()

	return null


## Parte a peça no plano (do mundo): ela fica com a parte de baixo (congelada no lugar) e a de cima,
## para onde a normal aponta, vira uma peça nova, ao lado dela no mesmo pai. Devolve a de cima, ou
## null se o plano não atravessa a peça.
static func split_piece(piece: BreakablePiece, plane: Plane) -> BreakablePiece:
	var view: MeshInstance3D = piece.get_child(1)
	var local_plane: Plane = piece.global_transform.affine_inverse() * plane
	var halves: Array[MeshSurfaces] = split_surfaces(
		piece.surfaces(), local_plane, wound_material(view.mesh)
	)
	var upper_view: MeshInstance3D = MeshInstance3D.new()
	var upper: BreakablePiece

	if halves.is_empty():
		return null

	upper_view.mesh = halves[ABOVE].to_mesh()
	upper_view.visibility_range_end = view.visibility_range_end
	upper_view.transform = piece.transform
	piece.get_parent().add_child(upper_view)
	upper = BreakablePiece.make_from_mesh(
		upper_view, piece.substance, piece.toughness, halves[ABOVE]
	)
	upper.is_sliceable = true
	piece.get_parent().add_child(upper)
	piece.take_shape(halves[BELOW])
	piece.sliced.emit(piece, upper, local_plane)

	return upper


## Material da ferida: o de dentro da peça (o `*Inner` do gerador), ou o da última superfície.
static func wound_material(mesh: Mesh) -> Material:
	var last: int = mesh.get_surface_count() - 1

	for surface in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)

		if material != null and material.resource_name.contains("Inner"):
			return material

	return mesh.surface_get_material(last)


## Quanto a peça passa do plano para baixo (x) e para cima (y).
static func _reach_on_both_sides(points: PackedVector3Array, plane: Plane) -> Vector2:
	var reach: Vector2 = Vector2.ZERO

	for point in points:
		var distance: float = plane.distance_to(point)

		reach = Vector2(maxf(reach.x, -distance), maxf(reach.y, distance))

	return reach


## +1 se a ordem dos vértices de um triângulo, pela regra da mão direita, concorda com a normal
## guardada; -1 se é o contrário. A tampa segue a mesma convenção da malha.
static func _winding_of(arrays: Array) -> float:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var triangle: PackedInt32Array = _triangle_indices(arrays, 0)
	var face: Vector3 = (positions[triangle[1]] - positions[triangle[0]]).cross(
		positions[triangle[2]] - positions[triangle[0]]
	)

	return signf(face.dot(normals[triangle[0]]))


static func _split_surface(
	arrays: Array, plane: Plane, builders: Array[Array], cap_points: PackedVector3Array
) -> void:
	var tool_below: SurfaceTool = _new_tool()
	var tool_above: SurfaceTool = _new_tool()
	var count: int = _triangle_count(arrays)

	for triangle in count:
		var corners: Array[Dictionary] = _corners(arrays, _triangle_indices(arrays, triangle))

		_add_polygon(tool_below, _clip(corners, plane, -1.0, cap_points))
		_add_polygon(tool_above, _clip(corners, plane, 1.0, PackedVector3Array()))

	builders[BELOW].append(tool_below)
	builders[ABOVE].append(tool_above)


static func _new_tool() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	return tool


static func _triangle_count(arrays: Array) -> int:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else []

	if indices.is_empty():
		return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3

	return indices.size() / 3


static func _triangle_indices(arrays: Array, triangle: int) -> PackedInt32Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else []
	var first: int = triangle * 3

	if indices.is_empty():
		return PackedInt32Array([first, first + 1, first + 2])

	return indices.slice(first, first + 3)


static func _corners(arrays: Array, indices: PackedInt32Array) -> Array[Dictionary]:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else []
	var corners: Array[Dictionary] = []

	for index in indices:
		(
			corners
			. append(
				{
					&"position": positions[index],
					&"normal": normals[index],
					&"uv": uvs[index] if not uvs.is_empty() else Vector2.ZERO,
				}
			)
		)

	return corners


## Sutherland-Hodgman de um triângulo contra um lado do plano (side -1 embaixo, +1 em cima). Os
## pontos novos, em cima do plano, vão para cap_points (para a tampa).
static func _clip(
	corners: Array[Dictionary], plane: Plane, side: float, cap_points: PackedVector3Array
) -> Array[Dictionary]:
	var kept: Array[Dictionary] = []

	for index in corners.size():
		var current: Dictionary = corners[index]
		var following: Dictionary = corners[(index + 1) % corners.size()]
		var current_distance: float = plane.distance_to(current.position) * side
		var following_distance: float = plane.distance_to(following.position) * side

		if current_distance >= 0.0:
			kept.append(current)

		if (current_distance >= 0.0) != (following_distance >= 0.0):
			var crossing: Dictionary = _between(
				current, following, current_distance / (current_distance - following_distance)
			)

			kept.append(crossing)
			cap_points.append(crossing.position)

	return kept


static func _between(from: Dictionary, to: Dictionary, weight: float) -> Dictionary:
	return {
		&"position": from.position.lerp(to.position, weight),
		&"normal": from.normal.lerp(to.normal, weight).normalized(),
		&"uv": from.uv.lerp(to.uv, weight),
	}


## Polígono convexo recortado (3 ou 4 cantos) vira leque de triângulos na ordem de origem.
static func _add_polygon(tool: SurfaceTool, polygon: Array[Dictionary]) -> void:
	for fan in range(1, polygon.size() - 1):
		_add_vertex(tool, polygon[0])
		_add_vertex(tool, polygon[fan])
		_add_vertex(tool, polygon[fan + 1])


static func _add_vertex(tool: SurfaceTool, corner: Dictionary) -> void:
	tool.set_normal(corner.normal)
	tool.set_uv(corner.uv)
	tool.add_vertex(corner.position)


## Junta as superfícies recortadas de um lado, cada uma no material da de origem.
static func _finish(tools: Array, materials: Array[Material]) -> MeshSurfaces:
	var surfaces: MeshSurfaces = MeshSurfaces.new()

	for surface in tools.size():
		surfaces.add((tools[surface] as SurfaceTool).commit_to_arrays(), materials[surface])

	return surfaces


## Tampa plana: o contorno convexo dos pontos do corte, em leque, com normal outward.
static func _cap(
	cap_points: PackedVector3Array, plane: Plane, outward: Vector3, winding: float
) -> SurfaceTool:
	var u_axis: Vector3 = plane.normal.cross(Vector3.RIGHT)
	var v_axis: Vector3
	var flat: PackedVector2Array = PackedVector2Array()
	var outline: PackedVector2Array
	var tool: SurfaceTool = _new_tool()

	if u_axis.length_squared() < 0.01:
		u_axis = plane.normal.cross(Vector3.FORWARD)

	u_axis = u_axis.normalized()
	v_axis = plane.normal.cross(u_axis)

	for point in cap_points:
		flat.append(Vector2(point.dot(u_axis), point.dot(v_axis)))

	outline = Geometry2D.convex_hull(flat)
	outline.resize(maxi(outline.size() - 1, 0))

	for fan in range(1, outline.size() - 1):
		_add_cap_triangle(
			tool, [outline[0], outline[fan], outline[fan + 1]], plane, u_axis, outward, winding
		)

	return tool


## Um triângulo da tampa, de volta ao plano em 3D, com a frente para outward (na convenção de
## ordem da malha, winding).
static func _add_cap_triangle(
	tool: SurfaceTool,
	triangle: Array[Vector2],
	plane: Plane,
	u_axis: Vector3,
	outward: Vector3,
	winding: float
) -> void:
	var v_axis: Vector3 = plane.normal.cross(u_axis)
	var corners: Array[Vector3] = [
		_on_plane(triangle[0], plane, u_axis),
		_on_plane(triangle[1], plane, u_axis),
		_on_plane(triangle[2], plane, u_axis)
	]

	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(outward) * winding < 0.0:
		corners.reverse()

	for corner in corners:
		tool.set_normal(outward)
		tool.set_uv(Vector2(corner.dot(u_axis), corner.dot(v_axis)) / CAP_UV_METERS)
		tool.add_vertex(corner)


static func _on_plane(point: Vector2, plane: Plane, u_axis: Vector3) -> Vector3:
	return plane.project(u_axis * point.x + plane.normal.cross(u_axis) * point.y)
