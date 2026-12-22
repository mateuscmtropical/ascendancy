class_name WildsCampWreck
extends RefCounted
## The wreckage of one camp part (WildsOutlawParts): its own model come apart in planks, logs,
## stones and scraps of cloth, so what flies is what stood there. Each loose island of the model is
## a shard; a wide one (cloth, a big rock) is torn in cells, and the small ones go with the nearest
## of the MAX_SHARDS biggest. The surfaces are read once on the main thread and split in a thread
## (OwnThreads); the meshes are made the first time the part breaks and shared by every copy of it.

const MAX_SHARDS: int = 14
## An island wider than this in two directions is torn in cells of this size (metres).
const TEAR_CELL: float = 1.5
## Vertices closer than this are the same corner.
const WELD: float = 0.01
const COPIED_ARRAYS: Array[int] = [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]

static var _by_part: Dictionary[int, WildsCampWreck] = {}

## The box of the whole part, in its own space.
var bounds: AABB = AABB()

var _surfaces: Array[Surface] = []
var _shards: Array[Shard] = []
var _task: int = 0


## The wreckage of part, being split since the first call.
static func of(part: int) -> WildsCampWreck:
	if not _by_part.has(part):
		_by_part[part] = WildsCampWreck.new(WildsPlaceModels.meshes_of(part))

	return _by_part[part]


func _init(meshes: Array) -> void:
	for entry: Array in meshes:
		_read(entry[0], entry[1])

	_task = OwnThreads.start(_split)


func shards() -> Array[Shard]:
	OwnThreads.wait_for(_task)

	return _shards


func _read(mesh: Mesh, placed: Transform3D) -> void:
	var box: AABB = placed * mesh.get_aabb()

	bounds = box if _surfaces.is_empty() else bounds.merge(box)

	for index in mesh.get_surface_count():
		var surface: Surface = Surface.new()

		surface.arrays = MeshSurfaces.arrays_of(mesh, index)
		surface.material = mesh.surface_get_material(index)
		surface.placed = placed
		_surfaces.append(surface)


func _split() -> void:
	var found: Array[Shard] = []

	for index in _surfaces.size():
		found.append_array(_surfaces[index].islands(index))

	found.sort_custom(func(one: Shard, other: Shard) -> bool: return one.reach() > other.reach())
	_shards = found.slice(0, MAX_SHARDS)

	for crumb: Shard in found.slice(MAX_SHARDS):
		_nearest_to(crumb).take(crumb)

	for shard in _shards:
		shard.cut_out(_surfaces)


func _nearest_to(crumb: Shard) -> Shard:
	var center: Vector3 = crumb.box.get_center()
	var nearest: Shard = _shards[0]

	for shard in _shards:
		var is_nearer: bool = (
			shard.box.get_center().distance_squared_to(center)
			< nearest.box.get_center().distance_squared_to(center)
		)

		nearest = shard if is_nearer else nearest

	return nearest


## One piece of the wreckage: which triangles of each surface are its, and where its middle is.
class Shard:
	extends RefCounted
	var box: AABB
	## Surface index -> vertex indices, three by three.
	var triangles: Dictionary[int, PackedInt32Array] = {}

	var _parts: Array[Array] = []
	var _materials: Array[Material] = []
	var _mesh: ArrayMesh

	func reach() -> float:
		return box.size.length()

	func take(crumb: Shard) -> void:
		box = box.merge(crumb.box)

		for surface in crumb.triangles:
			triangles.get_or_add(surface, PackedInt32Array()).append_array(crumb.triangles[surface])

	## The mesh around the middle of the shard (main thread).
	func mesh() -> ArrayMesh:
		if _mesh != null:
			return _mesh

		_mesh = ArrayMesh.new()

		for index in _parts.size():
			_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _parts[index])
			_mesh.surface_set_material(index, _materials[index])

		return _mesh

	func cut_out(surfaces: Array[Surface]) -> void:
		for index in triangles:
			_parts.append(surfaces[index].cut_out(triangles[index], box.get_center()))
			_materials.append(surfaces[index].material)


## One surface of the model on the CPU, with its place inside the part.
class Surface:
	extends RefCounted
	var arrays: Array
	var material: Material
	var placed: Transform3D

	var _parents: PackedInt32Array = PackedInt32Array()
	var _points: PackedVector3Array = PackedVector3Array()

	## The loose islands of the surface (index is its number in the part).
	func islands(index: int) -> Array[Shard]:
		var corners: PackedInt32Array = _corners()
		var box_by_root: Dictionary[int, AABB] = {}
		var shard_by_key: Dictionary[Vector4i, Shard] = {}
		var found: Array[Shard] = []

		_points = placed * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		_weld()

		for at in range(0, corners.size(), 3):
			_join(corners[at], corners[at + 1])
			_join(corners[at], corners[at + 2])

		for corner in corners:
			var root: int = _root_of(corner)
			var box: AABB = box_by_root.get(root, AABB(_points[corner], Vector3.ZERO))

			box_by_root[root] = box.expand(_points[corner])

		for at in range(0, corners.size(), 3):
			_add_triangle(shard_by_key, box_by_root, corners.slice(at, at + 3), index)

		found.assign(shard_by_key.values())

		return found

	## The arrays of only these triangles, around center.
	func cut_out(triangles: PackedInt32Array, center: Vector3) -> Array:
		var new_by_old: Dictionary[int, int] = {}
		var indices: PackedInt32Array = PackedInt32Array()
		var points: PackedVector3Array = PackedVector3Array()
		var normals: PackedVector3Array = PackedVector3Array()
		var cut: Array = []

		for corner in triangles:
			if not new_by_old.has(corner):
				new_by_old[corner] = new_by_old.size()

			indices.append(new_by_old[corner])

		for corner in new_by_old:
			points.append(_points[corner] - center)
			normals.append((placed.basis * arrays[Mesh.ARRAY_NORMAL][corner]).normalized())

		cut.resize(Mesh.ARRAY_MAX)
		cut[Mesh.ARRAY_VERTEX] = points
		cut[Mesh.ARRAY_NORMAL] = normals
		cut[Mesh.ARRAY_INDEX] = indices

		for kind in COPIED_ARRAYS:
			cut[kind] = _picked(arrays[kind], new_by_old.keys())

		cut[Mesh.ARRAY_TANGENT] = _picked_tangents(new_by_old.keys())

		return cut

	func _corners() -> PackedInt32Array:
		if arrays[Mesh.ARRAY_INDEX] != null:
			return arrays[Mesh.ARRAY_INDEX]

		return PackedInt32Array(range((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))

	func _add_triangle(
		shard_by_key: Dictionary[Vector4i, Shard],
		box_by_root: Dictionary[int, AABB],
		corners: PackedInt32Array,
		surface: int
	) -> void:
		var root: int = _root_of(corners[0])
		var middle: Vector3 = (
			(_points[corners[0]] + _points[corners[1]] + _points[corners[2]]) / 3.0
		)
		var cell: Vector3i = Vector3i.ZERO
		var key: Vector4i
		var shard: Shard

		if _is_wide(box_by_root[root].size):
			cell = Vector3i((middle / TEAR_CELL).floor())

		key = Vector4i(root, cell.x, cell.y, cell.z)

		if not shard_by_key.has(key):
			shard = Shard.new()
			shard.box = AABB(middle, Vector3.ZERO)
			shard.triangles[surface] = PackedInt32Array()
			shard_by_key[key] = shard

		shard = shard_by_key[key]
		shard.triangles[surface].append_array(corners)

		for corner in corners:
			shard.box = shard.box.expand(_points[corner])

	## A sheet or a boulder, and not a log: long in two directions.
	static func _is_wide(size: Vector3) -> bool:
		var sides: Array[float] = [size.x, size.y, size.z]

		sides.sort()

		return sides[1] > TEAR_CELL

	## Corners in the same spot count as one: hard edges and seams of the texture repeat them.
	func _weld() -> void:
		var first_by_spot: Dictionary[Vector3i, int] = {}

		_parents.resize(_points.size())

		for index in _points.size():
			var spot: Vector3i = Vector3i((_points[index] / WELD).round())

			_parents[index] = first_by_spot.get_or_add(spot, index)

	func _join(one: int, other: int) -> void:
		_parents[_root_of(other)] = _root_of(one)

	func _root_of(index: int) -> int:
		var root: int = index

		while _parents[root] != root:
			_parents[root] = _parents[_parents[root]]
			root = _parents[root]

		return root

	static func _picked(values: Variant, corners: Array) -> Variant:
		var picked: Variant

		if values == null or values.is_empty():
			return null

		picked = values.duplicate()
		picked.resize(corners.size())

		for index in corners.size():
			picked[index] = values[corners[index]]

		return picked

	func _picked_tangents(corners: Array) -> Variant:
		var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
		var picked: PackedFloat32Array = PackedFloat32Array()

		if tangents == null or tangents.is_empty():
			return null

		for corner: int in corners:
			var turned: Vector3 = (
				placed.basis
				* Vector3(tangents[corner * 4], tangents[corner * 4 + 1], tangents[corner * 4 + 2])
			)

			turned = turned.normalized()
			picked.append_array([turned.x, turned.y, turned.z, tangents[corner * 4 + 3]])

		return picked
