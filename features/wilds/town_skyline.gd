class_name TownSkyline
extends Node3D
## Every town, village, post and hold of the floor as seen from outside the loaded chunks: the same
## houses in the same spots, each a simple mass (TownMass), so a city no longer fades to bare
## streets a few hundred metres away. The pieces come from the generators of the chunks, once, on
## a thread; the masses are made one per frame and joined on the thread again.
## A group of GROUP x GROUP chunks is one draw while none of them is loaded; after that each chunk
## has its own, and a loaded one shows its masses only past NEAR, where its real houses fade out.

const SHADER: Shader = preload("res://art/shaders/town_skyline.gdshader")
const GROUP: int = 4
## The real pieces are gone from here on (metres from the middle of the chunk).
const NEAR: float = 400.0
## Pieces seen for less than this from their chunk are street furniture: not in the skyline.
const LEAST_RANGE: float = 250.0
const FLOATS: int = 12

## Set before it enters the scene.
var streamer: WildsStreamer

var _material: ShaderMaterial = ShaderMaterial.new()
var _task: int = -1
var _step: Callable = _start
## Chunk -> part -> transforms (chunk space), as the generators left them.
var _placed: Dictionary[Vector2i, Dictionary] = {}
var _count_by_part: Dictionary[int, int] = {}
var _mass_by_part: Dictionary[int, TownMass] = {}
var _joined: Dictionary[Vector2i, TownMass] = {}
var _joined_groups: Dictionary[Vector2i, TownMass] = {}
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
## The actual landmark nodes for each group, so a chunk signal never scans the whole floor.
var _landmarks: Dictionary[Vector2i, Array] = {}
var _groups: Dictionary[Vector2i, Node3D] = {}
var _loaded: Dictionary[Vector2i, bool] = {}


func _ready() -> void:
	_material.shader = SHADER
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)


func _process(_delta: float) -> void:
	if streamer.terrain == null:
		return

	if _task >= 0 and not OwnThreads.is_done(_task):
		return

	if _task >= 0:
		OwnThreads.wait_for(_task)
		_task = -1

	_step.call()


func _exit_tree() -> void:
	if _task >= 0:
		OwnThreads.wait_for(_task)
		_task = -1


func is_settled() -> bool:
	return not is_processing()


static func group_of(coords: Vector2i) -> Vector2i:
	return Vector2i((Vector2(coords) / GROUP).floor())


static func is_seen_far(part: int) -> bool:
	if part == WildsPlaceParts.Part.COLLIDER or part == WildsPlaceParts.Part.PROXY:
		return false

	if WildsPlaceParts.near_of(part) > 0.0:
		return false

	var reach: float = WildsPlaceParts.range_of(WildsPlaceParts.distant_of(part))

	return (
		WildsPlaceParts.has_far_mass(part)
		or (reach >= LEAST_RANGE and WildsPlaceParts.has_shadow(part))
		or WildsPlaceParts.is_scene(part)
	)


func _start() -> void:
	_step = _make_next_mass
	_task = OwnThreads.start(_place_pieces.bind(streamer.terrain))


## On the thread, with a terrain of its own (that of the streamer keeps its rivers unshared).
func _place_pieces(source: WildsTerrain) -> void:
	var terrain: WildsTerrain = WildsTerrain.new(
		source.world_seed, source.floor_index, source.clearing
	)

	if terrain.clearing == null:
		return

	for place in terrain.clearing.pads.places:
		var area: Rect2 = place.core().grow(WildsPlacePlan.reach_of(place))
		var first: Vector2i = WildsChunk.coords_of(area.position.x, area.position.y)
		var span: Vector2i = WildsChunk.coords_of(area.end.x, area.end.y) - first + Vector2i.ONE

		for index in span.x * span.y:
			@warning_ignore("integer_division")
			var chunk: FarChunk = FarChunk.new(first + Vector2i(index % span.x, index / span.x))

			chunk.terrain = terrain
			WildsPlacePlan.fill_place(place, chunk, terrain)
			_keep_far_pieces(chunk)

	WildsPlacePlan.load_distant_parts(_count_by_part.keys())


func _keep_far_pieces(chunk: WildsChunk) -> void:
	for part: int in chunk.places:
		if not is_seen_far(part):
			continue

		var kept: Dictionary = _placed.get_or_add(chunk.coords, {})
		var buffer: PackedFloat32Array = kept.get(part, PackedFloat32Array())

		buffer.append_array(chunk.places[part])
		kept[part] = buffer
		@warning_ignore("integer_division")
		_count_by_part[part] = _count_by_part.get(part, 0) + chunk.places[part].size() / FLOATS


## One kind of piece per frame: reading a mesh back takes some milliseconds.
func _make_next_mass() -> void:
	for part in _count_by_part:
		if not _mass_by_part.has(part) and not WildsPlaceParts.is_scene(part):
			_mass_by_part[part] = TownMass.of(
				WildsPlaceParts.distant_of(part), _count_by_part[part]
			)

			return

	_step = _show_next
	_task = OwnThreads.start(_join)


## On the thread: the masses of each chunk (chunk space) and of each group (group space).
func _join() -> void:
	# Compact each prototype only once, before the hundreds of placed copies and the groups.
	for mass: TownMass in _mass_by_part.values():
		mass.index_for_render()

	for coords in _placed:
		var group: Vector2i = group_of(coords)
		var whole: TownMass = _joined_groups.get_or_add(group, TownMass.new())
		var one: TownMass = TownMass.new()
		var shift: Vector2 = Vector2(coords - group * GROUP) * WildsChunk.SIZE

		for part: int in _placed[coords]:
			if _mass_by_part.has(part):
				_add_copies(one, _mass_by_part[part], _placed[coords][part])

		if one.points.is_empty():
			continue

		whole.add(one, Transform3D(Basis.IDENTITY, Vector3(shift.x, 0.0, shift.y)), 0)
		_joined[coords] = one


static func _add_copies(to: TownMass, mass: TownMass, transforms: PackedFloat32Array) -> void:
	for offset in range(0, transforms.size(), FLOATS):
		var placed: Transform3D = WildsChunk.read_transform(transforms, offset)

		to.add(mass, placed, roundi(absf(placed.origin.x * 3.0 + placed.origin.z * 7.0)))


## One mesh per frame goes to the scene, then the node goes to sleep: the signals do the rest.
func _show_next() -> void:
	for coords in _joined:
		_chunks[coords] = _show(_joined[coords], coords, "Chunk")
		_joined.erase(coords)

		return

	for group in _joined_groups:
		if not _joined_groups[group].points.is_empty():
			_groups[group] = _show(_joined_groups[group], group * GROUP, "Group")

		_joined_groups.erase(group)

		return

	_raise_landmarks()
	_placed.clear()
	_mass_by_part.clear()
	set_process(false)

	for group in _groups:
		_refresh(group)


func _show(mass: TownMass, corner: Vector2i, kind: String) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = mass.commit()
	shown.material_override = _material
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.name = "%s_%d_%d" % [kind, corner.x, corner.y]
	shown.position = Vector3(corner.x, 0.0, corner.y) * WildsChunk.SIZE
	shown.visible = false
	add_child(shown)

	return shown


## Buildings of many meshes: the real model (its own levels of detail) stands far too.
func _raise_landmarks() -> void:
	for coords in _placed:
		for part: int in _placed[coords]:
			if WildsPlaceParts.is_scene(part):
				_raise(part, coords, WildsChunk.read_transform(_placed[coords][part], 0))


func _raise(part: int, coords: Vector2i, placed: Transform3D) -> void:
	var model: Node3D = WildsPlaceModels.scene_of(part).instantiate()

	model.name = "%s_%d_%d" % [WildsPlaceParts.name_of(part), coords.x, coords.y]
	model.set_meta(&"chunk", coords)
	model.transform = placed.translated(Vector3(coords.x, 0.0, coords.y) * WildsChunk.SIZE)
	model.transform = model.transform.scaled_local(TownMass.SHRINK)

	for body: Node in model.find_children("*", "CollisionObject3D", true, false):
		body.free()

	for shown: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(model)
	var models: Array = _landmarks.get_or_add(group_of(coords), [])
	models.append(model)
	_set_near(model, _loaded.has(coords))


func _on_chunk_loaded(chunk: WildsChunk, _view: WildsChunkView) -> void:
	_loaded[chunk.coords] = true
	_refresh(group_of(chunk.coords))


func _on_chunk_unloaded(coords: Vector2i) -> void:
	_loaded.erase(coords)
	_refresh(group_of(coords))


## Whole group or chunk by chunk, by what is loaded of it.
func _refresh(group: Vector2i) -> void:
	var is_split: bool = false

	if not _groups.has(group):
		return

	for index in GROUP * GROUP:
		is_split = is_split or _loaded.has(_chunk_in(group, index))

	_groups[group].visible = not is_split

	for index in GROUP * GROUP:
		var coords: Vector2i = _chunk_in(group, index)

		if _chunks.has(coords):
			_chunks[coords].visible = is_split
			_chunks[coords].visibility_range_begin = NEAR if _loaded.has(coords) else 0.0

	for model: Node3D in _landmarks.get(group, []):
		_set_near(model, _loaded.has(model.get_meta(&"chunk")))


static func _chunk_in(group: Vector2i, index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return group * GROUP + Vector2i(index % GROUP, index / GROUP)


static func _set_near(shown: Node, is_loaded: bool) -> void:
	var drawn: Array[Node] = shown.find_children("*", "GeometryInstance3D", true, false)

	if shown is GeometryInstance3D:
		drawn.append(shown)

	for piece: GeometryInstance3D in drawn:
		piece.visibility_range_begin = NEAR if is_loaded else 0.0


## A chunk with no ground of its own: the generators only ask it for the height at a point.
class FarChunk:
	extends WildsChunk

	var terrain: WildsTerrain

	func height_at(x: float, z: float) -> float:
		return terrain.height_at(x, z)
