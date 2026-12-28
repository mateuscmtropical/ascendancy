class_name WildsFarTrees
extends Node3D
## Camada de impostores de arvores distantes no horizonte (de ~265 m ate 2,8 km).
## Divide o entorno em ladrilhos grandes (TILE_SIZE m) construidos fora da thread principal usando
## uma instancia propria de WildsTerrain (sem disputar cache de rios com o WildsStreamer).
## O crossfade suave com as arvores 3D reais e o sumico na nevoa ocorrem por instancia no shader.

const SHADER: Shader = preload("res://art/shaders/tree_impostor.gdshader")
const TILE_CHUNKS: int = 8
const TILE_SIZE: float = WildsChunk.SIZE * TILE_CHUNKS
const REACH: float = WildsImpostors.FADE_OUT_END
const DROP_MARGIN: float = TILE_SIZE
const TILES_PER_BATCH: int = 4
## Folga de precisão da caixa calculada do billboard (m).
const CULL_MARGIN: float = 0.05
const WIDTH_OFFSET: int = 0
const HEIGHT_OFFSET: int = 5
const ORIGIN_Y_OFFSET: int = 7
const CUSTOM_W_OFFSET: int = 15
## Deslocamento mínimo (16 m ao quadrado) para reavaliar ladrilhos de 512 m já assentados.
const REPLAN_DISTANCE_SQ: float = 256.0

var streamer: WildsStreamer
var horizon: WildsHorizon

var _material: ShaderMaterial = ShaderMaterial.new()
var _quad: ArrayMesh
var _terrain: WildsTerrain
var _connected_horizon: WildsHorizon
var _horizon_center: Vector2i = Vector2i.MAX
var _metrics: Dictionary[WildsFlora.Kind, Vector2] = {}
var _tiles: Dictionary[Vector2i, MultiMeshInstance3D] = {}
var _tile_rings: Dictionary[Vector2i, int] = {}
var _task: int = -1
var _built_batch: Array[Dictionary] = []
var _has_settled_once: bool = false
var _last_hole_focus: Vector3 = Vector3.INF
var _last_hole_radius: float = -1.0
var _last_scan_center: Vector2 = Vector2.INF


func _ready() -> void:
	_quad = _build_quad_mesh()
	_metrics = WildsImpostors.metrics_snapshot()
	_configure_material()


func _process(_delta: float) -> void:
	var center: Vector2

	if streamer == null or streamer.focus == null or streamer.terrain == null:
		return

	_ensure_terrain()
	_ensure_horizon_connection()
	_sync_horizon_hole()
	_collect_finished_batch()

	if _task >= 0:
		return

	center = _focus_center()

	if (
		_has_settled_once
		and _last_scan_center.is_finite()
		and center.distance_squared_to(_last_scan_center) < REPLAN_DISTANCE_SQ
	):
		return

	_last_scan_center = center
	_drop_far_tiles(center)
	_start_next_batch(center)


func _exit_tree() -> void:
	if _task >= 0:
		OwnThreads.wait_for(_task)
		_task = -1


## Ladrilho que contem o ponto (x, z) do mundo.
static func tile_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TILE_SIZE), floori(z / TILE_SIZE))


## Distancia em metros do ponto ao ladrilho (0 dentro dele).
static func tile_distance(coords: Vector2i, center: Vector2) -> float:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var closest: Vector2 = center.clamp(corner, corner + Vector2.ONE * TILE_SIZE)

	return center.distance_to(closest)


## Todos os ladrilhos de impostores em volta do foco atual ja estao montados na cena.
func is_settled() -> bool:
	var center: Vector2
	var missing: Array[Dictionary]

	if streamer == null or streamer.focus == null:
		return false

	if _task >= 0:
		return false

	center = _focus_center()
	missing = _wanted_tiles(center)

	return _has_settled_once and missing.is_empty()


func tile_count() -> int:
	return _tiles.size()


func _configure_material() -> void:
	var atlas: Texture2D = _load_atlas_texture()

	_material.shader = SHADER
	_material.set_shader_parameter(&"atlas_columns", float(WildsImpostors.ATLAS_COLUMNS))
	_material.set_shader_parameter(&"atlas_rows", float(WildsImpostors.ATLAS_ROWS))
	_material.set_shader_parameter(&"fade_in_start", WildsImpostors.FADE_IN_START)
	_material.set_shader_parameter(&"fade_in_end", WildsImpostors.FADE_IN_END)
	_material.set_shader_parameter(&"fade_out_start", WildsImpostors.FADE_OUT_START)
	_material.set_shader_parameter(&"fade_out_end", WildsImpostors.FADE_OUT_END)
	_material.set_shader_parameter(&"hole_center", Vector3.ZERO)
	_material.set_shader_parameter(&"hole_radius", 0.0)

	if atlas != null:
		_material.set_shader_parameter(&"albedo_atlas", atlas)


func _load_atlas_texture() -> Texture2D:
	var loaded: Resource
	var file_path: String
	var image: Image

	if ResourceLoader.exists(WildsImpostors.ATLAS_PATH):
		loaded = load(WildsImpostors.ATLAS_PATH)

		if loaded is Texture2D:
			return loaded as Texture2D

	file_path = ProjectSettings.globalize_path(WildsImpostors.ATLAS_PATH)

	if not FileAccess.file_exists(file_path):
		return null

	image = Image.load_from_file(file_path)

	if image == null or image.is_empty():
		return null

	image.generate_mipmaps()

	return ImageTexture.create_from_image(image)


func _ensure_terrain() -> void:
	var source: WildsTerrain = streamer.terrain

	if _terrain != null:
		return

	_terrain = WildsTerrain.new(source.world_seed, source.floor_index, source.clearing)


func _ensure_horizon_connection() -> void:
	if horizon == null or horizon == _connected_horizon:
		return

	if (
		_connected_horizon != null
		and _connected_horizon.recentered.is_connected(_on_horizon_recentered)
	):
		_connected_horizon.recentered.disconnect(_on_horizon_recentered)

	_connected_horizon = horizon
	_connected_horizon.recentered.connect(_on_horizon_recentered)


func _on_horizon_recentered(center: Vector2i) -> void:
	_horizon_center = center
	_sync_horizon_hole()


func _sync_horizon_hole() -> void:
	var focus: Vector3
	var radius: float

	if streamer == null or streamer.focus == null:
		return

	focus = streamer.focus.global_position
	radius = _current_hole_radius()

	if (
		_last_hole_radius >= 0.0
		and focus.is_equal_approx(_last_hole_focus)
		and is_equal_approx(radius, _last_hole_radius)
	):
		return

	_last_hole_focus = focus
	_last_hole_radius = radius
	_material.set_shader_parameter(&"hole_center", focus)
	_material.set_shader_parameter(&"hole_radius", radius)


func _current_hole_radius() -> float:
	if horizon != null:
		return horizon.hole_radius()

	if streamer == null:
		return 0.0

	return maxf(streamer.complete_rings() * WildsChunk.SIZE - WildsHorizon.HOLE_MARGIN, 0.0)


func _focus_center() -> Vector2:
	var focus_pos: Vector3 = streamer.focus.global_position

	return Vector2(focus_pos.x, focus_pos.z)


func _drop_far_tiles(center: Vector2) -> void:
	var limit: float = REACH + DROP_MARGIN
	var keys: Array[Vector2i] = _tiles.keys()

	for coords: Vector2i in keys:
		var distance: float = tile_distance(coords, center)

		if distance > limit:
			_tiles[coords].queue_free()
			_tiles.erase(coords)
			_tile_rings.erase(coords)


func _wanted_tiles(center: Vector2) -> Array[Dictionary]:
	var radius_tiles: int = ceili(REACH / TILE_SIZE)
	var side: int = radius_tiles * 2 + 1
	var middle: Vector2i = tile_of(center.x, center.y)
	var wanted: Array[Dictionary] = []

	for index in side * side:
		@warning_ignore("integer_division")
		var offset: Vector2i = Vector2i(index % side, index / side) - Vector2i.ONE * radius_tiles
		var coords: Vector2i = middle + offset
		var distance: float = tile_distance(coords, center)
		var ring: int = WildsImpostors.ring_for_distance(distance)
		var current_ring: int = _tile_rings.get(coords, -1)

		if distance <= REACH and current_ring != ring:
			wanted.append({"coords": coords, "ring": ring, "distance": distance})

	wanted.sort_custom(
		func(first: Dictionary, second: Dictionary) -> bool:
			return first["distance"] < second["distance"]
	)

	return wanted


func _start_next_batch(center: Vector2) -> void:
	var wanted: Array[Dictionary] = _wanted_tiles(center)
	var batch: Array[Dictionary] = []
	var count: int
	var job: Callable

	if wanted.is_empty():
		_has_settled_once = true

		return

	count = mini(TILES_PER_BATCH, wanted.size())

	for index in count:
		batch.append(wanted[index])

	job = _build_batch_in_background.bind(batch)
	_task = OwnThreads.start(job)


func _collect_finished_batch() -> void:
	if _task < 0 or not OwnThreads.is_done(_task):
		return

	OwnThreads.wait_for(_task)
	_task = -1

	for tile_data: Dictionary in _built_batch:
		_install_tile(tile_data)

	_built_batch = []
	_last_scan_center = Vector2.INF


## Roda fora da thread principal: le apenas _terrain proprio e _metrics imutavel.
func _build_batch_in_background(batch: Array[Dictionary]) -> void:
	var results: Array[Dictionary] = []

	for entry: Dictionary in batch:
		var coords: Vector2i = entry["coords"]
		var ring: int = entry["ring"]
		var tile_data: Dictionary = _build_tile_data(coords, ring)

		results.append(tile_data)

	_built_batch = results


func _build_tile_data(coords: Vector2i, ring: int) -> Dictionary:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var tile_origin: Vector2 = Vector2(coords) * TILE_SIZE
	var first_chunk: Vector2i = coords * TILE_CHUNKS
	var chunk_total: int = TILE_CHUNKS * TILE_CHUNKS

	for index in chunk_total:
		@warning_ignore("integer_division")
		var chunk_offset: Vector2i = Vector2i(index % TILE_CHUNKS, index / TILE_CHUNKS)
		var chunk_coords: Vector2i = first_chunk + chunk_offset

		WildsImpostors.append_chunk_instances(
			buffer, _terrain, chunk_coords, tile_origin, ring, _metrics
		)

	return {
		"coords": coords,
		"ring": ring,
		"buffer": buffer,
		"bounds": _buffer_bounds(buffer),
	}


## O billboard gira em Y no shader (tree_impostor): a caixa inclui toda a largura em X/Z e
## as duas alturas em que pode assentar, sem ler o buffer da placa nem inflar o tile inteiro.
func _buffer_bounds(buffer: PackedFloat32Array) -> AABB:
	@warning_ignore("integer_division")
	var count: int = buffer.size() / WildsImpostors.FLOATS_PER_INSTANCE
	var low: Vector3 = Vector3.INF
	var high: Vector3 = -Vector3.INF

	if count == 0:
		return AABB()

	for index in count:
		var base: int = index * WildsImpostors.FLOATS_PER_INSTANCE
		var x: float = buffer[base + WildsFlora.ORIGIN_X]
		var z: float = buffer[base + WildsFlora.ORIGIN_Z]
		var exact_y: float = buffer[base + ORIGIN_Y_OFFSET]
		var horizon_y: float = exact_y + buffer[base + CUSTOM_W_OFFSET]
		var radius: float = buffer[base + WIDTH_OFFSET] * 0.5
		var height: float = buffer[base + HEIGHT_OFFSET]

		low = low.min(Vector3(x - radius, minf(exact_y, horizon_y), z - radius))
		high = high.max(Vector3(x + radius, maxf(exact_y, horizon_y) + height, z + radius))

	return AABB(low, high - low).grow(CULL_MARGIN)


func _install_tile(tile_data: Dictionary) -> void:
	var coords: Vector2i = tile_data["coords"]
	var ring: int = tile_data["ring"]
	var buffer: PackedFloat32Array = tile_data["buffer"]
	var tile: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var corner: Vector2 = Vector2(coords) * TILE_SIZE

	if not buffer.is_empty():
		var multimesh: MultiMesh = MultiMesh.new()
		var bounds: AABB = tile_data["bounds"]

		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = _quad
		@warning_ignore("integer_division")
		multimesh.instance_count = buffer.size() / WildsImpostors.FLOATS_PER_INSTANCE
		multimesh.buffer = buffer
		tile.multimesh = multimesh
		tile.material_override = _material
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# O motor mede até o centro da AABB e o shader até o pé de cada árvore.
		tile.visibility_range_end = REACH + maxf(TILE_SIZE, bounds.size.length() * 0.5)
		tile.position = Vector3(corner.x, 0.0, corner.y)
		tile.custom_aabb = bounds

	if _tiles.has(coords):
		_tiles[coords].queue_free()

	_tiles[coords] = tile
	_tile_rings[coords] = ring
	add_child(tile)


func _build_quad_mesh() -> ArrayMesh:
	var quad_normal: Vector3 = Vector3(0.0, 0.5, 1.0).normalized()
	var vertices: PackedVector3Array = PackedVector3Array(
		[
			Vector3(-0.5, 0.0, 0.0),
			Vector3(0.5, 0.0, 0.0),
			Vector3(0.5, 1.0, 0.0),
			Vector3(-0.5, 1.0, 0.0),
		]
	)
	var normals: PackedVector3Array = PackedVector3Array(
		[quad_normal, quad_normal, quad_normal, quad_normal]
	)
	var uvs: PackedVector2Array = PackedVector2Array(
		[
			Vector2(0.0, 1.0),
			Vector2(1.0, 1.0),
			Vector2(1.0, 0.0),
			Vector2(0.0, 0.0),
		]
	)
	var indices: PackedInt32Array = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays: Array = []
	var mesh: ArrayMesh = ArrayMesh.new()

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	return mesh
