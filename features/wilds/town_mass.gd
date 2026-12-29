class_name TownMass
extends RefCounted
## The mass of a town piece for the skyline (TownSkyline): a triangle list with colour, window UVs
## in metres and COLOR.a = 1 on the house walls. A house becomes a box with the roof of its own far
## mesh (same height, eaves, ridge and colours, 14 triangles); a piece few of a kind stays whole.

## A piece whose copies add up to more triangles than this is reduced to a box and a roof.
const WHOLE_BUDGET: int = 16000
## The mass stands inside the real piece, so the two may show together for some metres.
const SHRINK: Vector3 = Vector3(0.97, 0.985, 0.97)
## The walls go down below the ground: the far relief is lower and coarser than the real one.
const FOOT: float = 4.0
const EAVES: float = 0.94
const WALL_LEAN: float = 0.3
const FLAT_ROOF: float = 0.97
## Below this share of the height an upward face is a porch or a sill, not the roof.
const ROOF_FROM: float = 0.45

var points: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var colors: PackedColorArray = PackedColorArray()
var uvs: PackedVector2Array = PackedVector2Array()
var indices: PackedInt32Array = PackedInt32Array()

## A copy of the real mesh: its lowest corners still have to go down FOOT.
var is_whole: bool = false

## What _measure finds in the real mesh.
var _box: AABB
var _eave: float
var _is_ridge_along_x: bool
var _is_flat: bool
var _wall: Color
var _roof: Color


## Main thread only (reads the meshes of WildsPlaceModels). count: how many copies there are.
static func of(part: int, count: int) -> TownMass:
	var soup: TownMass = TownMass.new()
	var mass: TownMass = TownMass.new()

	soup._read(part)

	if soup.points.is_empty():
		return soup

	soup._measure()

	if not WildsPlaceParts.has_far_mass(part) and soup.triangle_count() * count <= WHOLE_BUDGET:
		soup._shrink()

		return soup

	mass._stand(soup, WildsPlaceParts.is_house(part))

	return mass


func triangle_count() -> int:
	@warning_ignore("integer_division")
	return (points.size() if indices.is_empty() else indices.size()) / 3


## One more copy of `mass`, placed; `house` slides its windows so that neighbours differ.
func add(mass: TownMass, placed: Transform3D, house: int) -> void:
	var turned: Transform3D = Transform3D(placed.basis.inverse().transposed(), Vector3.ZERO)
	var slide: Transform2D = Transform2D(0.0, Vector2(house % 97 * 26.0, 0.0))
	var standing: PackedVector3Array = placed * mass.points

	if mass.is_whole:
		for index in standing.size():
			if mass.points[index].y < mass._box.position.y + mass._box.size.y * 0.02:
				standing[index].y -= FOOT

	if not indices.is_empty() or not mass.indices.is_empty():
		_append_indices(mass, points.size())

	points.append_array(standing)
	normals.append_array(turned * mass.normals)
	colors.append_array(mass.colors)
	uvs.append_array(slide * mass.uvs)


## Preserve triangle order when combining indexed and unindexed source pieces.
func _append_indices(mass: TownMass, offset: int) -> void:
	if indices.is_empty() and offset > 0:
		indices = PackedInt32Array(range(offset))

	if mass.indices.is_empty():
		indices.append_array(PackedInt32Array(range(offset, offset + mass.points.size())))
	elif offset == 0:
		indices.append_array(mass.indices)
	else:
		var shifted: PackedInt32Array = mass.indices.duplicate()

		for index in shifted.size():
			shifted[index] += offset

		indices.append_array(shifted)


## Run on the joining worker before repeating a prototype. Index complete vertex records, not
## just positions: normals, window UVs and tints can differ on a shared edge. Keep triangle order.
func index_for_render() -> void:
	if points.is_empty() or not indices.is_empty():
		return

	var tool: SurfaceTool = SurfaceTool.new()

	tool.create_from_arrays(_arrays())
	tool.index()

	var packed: Array = tool.commit_to_arrays()
	var unique: PackedVector3Array = packed[Mesh.ARRAY_VERTEX]

	# Conservative storage check: at least 28 bytes for position, normal, colour and UV,
	# at most 4 per index. Leave a mesh alone if it is not guaranteed to shrink.
	if (points.size() - unique.size()) * 28 <= points.size() * 4:
		return

	points = unique
	normals = packed[Mesh.ARRAY_NORMAL]
	colors = packed[Mesh.ARRAY_COLOR]
	uvs = packed[Mesh.ARRAY_TEX_UV]
	indices = packed[Mesh.ARRAY_INDEX]


func commit() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays())

	return mesh


func _arrays() -> Array:
	var arrays: Array = []

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs

	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices

	return arrays


func _read(part: int) -> void:
	var plain: StringName = WildsPlaceParts.spec_of(part).get("material", &"stone")

	if WildsPlaceParts.has_far_mass(part):
		_append(
			WildsPlaceModels.far_mesh_of(part).get_meta(WildsPaintedMesh.ARRAYS_META),
			Transform3D.IDENTITY,
			Color.WHITE
		)

		return

	for entry: Array in WildsPlaceModels.meshes_of(part):
		var mesh: Mesh = entry[0]

		for surface in mesh.get_surface_count():
			_append(
				mesh.surface_get_arrays(surface),
				entry[1],
				_color_of(
					mesh.surface_get_material(surface), WildsPlaceModels.COLOR_BY_MATERIAL[plain]
				)
			)


## Average colour of a material: the table of the far houses, or its own texture and tint.
static func _color_of(source: Material, plain: Color) -> Color:
	var material: BaseMaterial3D = source as BaseMaterial3D
	var image: Image

	if source == WildsPaintedMesh.material():
		return Color.WHITE

	if WildsPlaceModels.FAR_COLOR_BY_MATERIAL.has(WildsPlaceModels.far_name_of(source)):
		return WildsPlaceModels.FAR_COLOR_BY_MATERIAL[WildsPlaceModels.far_name_of(source)]

	if material == null or material.vertex_color_use_as_albedo:
		return plain if material == null else Color.WHITE

	image = material.albedo_texture.get_image() if material.albedo_texture != null else null

	if image == null or image.is_empty():
		return material.albedo_color

	image = image.duplicate()

	if image.is_compressed() and image.decompress() != OK:
		return plain

	image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)

	return material.albedo_color * image.get_pixel(0, 0)


func _append(arrays: Array, placed: Transform3D, plain: Color) -> void:
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turned: Basis = placed.basis.inverse().transposed()
	var has_colors: bool = arrays[Mesh.ARRAY_COLOR] != null
	var tint: Color = plain.srgb_to_linear()
	var order: PackedInt32Array = (
		arrays[Mesh.ARRAY_INDEX]
		if arrays[Mesh.ARRAY_INDEX] != null
		else PackedInt32Array(range(corners.size()))
	)

	for corner in order:
		var color: Color = tint

		if has_colors:
			color *= arrays[Mesh.ARRAY_COLOR][corner]

		points.append(placed * corners[corner])
		normals.append((turned * facing[corner]).normalized())
		colors.append(Color(color.r, color.g, color.b, 0.0))
		uvs.append(Vector2.ZERO)


## Box, eaves, ridge and average colours of the triangles held.
func _measure() -> void:
	var wall: Array = [Color(0.0, 0.0, 0.0), 0.0]
	var roof: Array = [Color(0.0, 0.0, 0.0), 0.0]
	var lean: Vector2 = Vector2.ZERO
	var level: float = 0.0

	_box = AABB(points[0], Vector3.ZERO)

	for point in points:
		_box = _box.expand(point)

	_eave = _box.end.y

	for first in range(0, points.size(), 3):
		var across: Vector3 = (points[first + 1] - points[first]).cross(
			points[first + 2] - points[first]
		)
		var size: float = across.length() * 0.5
		var facing: Vector3 = normals[first]
		var lowest: float = minf(minf(points[first].y, points[first + 1].y), points[first + 2].y)

		if absf(facing.y) < WALL_LEAN:
			_weigh(wall, colors[first], size)
		elif facing.y > 0.0 and lowest > _box.position.y + _box.size.y * ROOF_FROM:
			_weigh(roof, colors[first], size)
			lean += Vector2(absf(facing.x), absf(facing.z)) * size
			level += facing.y * size
			_eave = minf(_eave, lowest)

	_wall = wall[0] / maxf(wall[1], 0.001)
	_roof = roof[0] / roof[1] if roof[1] > 0.0 else _wall
	_is_ridge_along_x = lean.y > lean.x
	_is_flat = roof[1] == 0.0 or level / roof[1] > FLAT_ROOF


static func _weigh(sum: Array, color: Color, size: float) -> void:
	sum[0] += color * size
	sum[1] += size


func _shrink() -> void:
	var middle: Vector3 = _box.get_center() * Vector3(1.0, 0.0, 1.0)

	is_whole = true
	points = (Transform3D(Basis.from_scale(SHRINK), middle - middle * SHRINK) * points)


## Box and roof with the measures of `soup`.
func _stand(soup: TownMass, has_windows: bool) -> void:
	var middle: Vector3 = soup._box.get_center()
	var half: Vector3 = soup._box.size * 0.5 * SHRINK
	var top: float = soup._box.end.y * SHRINK.y
	var eave: float = top if soup._is_flat else soup._eave
	var wall: Color = Color(soup._wall, 1.0 if has_windows else 0.0)
	var ring: Array[Vector3] = []

	for turn: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		ring.append(Vector3(middle.x + half.x * turn.x, eave, middle.z + half.z * turn.y))

	for side in ring.size():
		_add_wall(
			ring[side].lerp(Vector3(middle.x, eave, middle.z), 1.0 - EAVES),
			ring[(side + 1) % 4].lerp(Vector3(middle.x, eave, middle.z), 1.0 - EAVES),
			wall
		)

	if soup._is_flat:
		_add_face([ring[0], ring[1], ring[2], ring[3]], Color(soup._roof, 0.0))
	else:
		_add_gable(ring, top, soup)


func _add_wall(from: Vector3, to: Vector3, color: Color) -> void:
	var down: Vector3 = Vector3.DOWN * (from.y + FOOT)
	var wide: float = from.distance_to(to)
	var first: int = points.size()

	_add_face([from + down, to + down, to, from], color)

	for corner: Vector2 in [
		Vector2(0.0, -FOOT),
		Vector2(wide, from.y),
		Vector2(wide, -FOOT),
		Vector2(0.0, -FOOT),
		Vector2(0.0, from.y),
		Vector2(wide, from.y),
	]:
		uvs[first] = corner
		first += 1


func _add_gable(ring: Array[Vector3], top: float, soup: TownMass) -> void:
	var tiles: Color = Color(soup._roof, 0.0)
	var wall: Color = Color(soup._wall, 0.0)
	var turn: int = 0 if soup._is_ridge_along_x else 1
	var corners: Array[Vector3] = []
	var near: Vector3
	var far: Vector3

	for index in 4:
		corners.append(ring[(index + turn) % 4])

	near = (corners[0] + corners[3]) * 0.5
	far = (corners[1] + corners[2]) * 0.5
	near.y = top
	far.y = top
	_add_face([corners[0], corners[1], far, near], tiles)
	_add_face([corners[2], corners[3], near, far], tiles)
	_add_face([corners[3], corners[0], near], wall)
	_add_face([corners[1], corners[2], far], wall)


## A convex face given counter-clockwise as seen from outside.
func _add_face(corners: Array[Vector3], color: Color) -> void:
	var facing: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()

	for index in range(1, corners.size() - 1):
		for corner: Vector3 in [corners[0], corners[index + 1], corners[index]]:
			points.append(corner)
			normals.append(facing)
			colors.append(color)
			uvs.append(Vector2.ZERO)
