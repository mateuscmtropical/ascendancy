class_name WildsNearClutter
extends Node3D
## Detalhe miúdo de perto em volta do foco (seixos, pedrinhas semienterradas e moitinhas de flores
## agrupadas sob árvores, pedras e arbustos). Carregado em ladrilhos de 16 m como o WildsGrass,
## só num raio de ~32 m, com fade suave na borda e excluindo estradas, água, vila e crateras.

## Quem abre um chão sem miudeza e não tem o mundo na mão (TroddenGround).
const GROUP: StringName = &"wilds_clutter"
const TILES_PER_FRAME: int = 1
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
## Deslocamento mínimo (1 m ao quadrado) para reavaliar os ladrilhos de detalhe já completos.
const REPLAN_DISTANCE_SQ: float = 1.0

var streamer: WildsStreamer
var clearing: WildsClearing
var world_seed: int = 0

var _tiles: Dictionary[Vector2i, Node3D] = {}
var _scar_rects: Array[Rect2] = []
var _last_scan_center: Vector2 = Vector2.INF
var _has_pending: bool = true


func _ready() -> void:
	add_to_group(GROUP)

	for kind: WildsFlora.Kind in WildsClutter.FLORA_KIND_BY_PROP.values():
		WildsChunkContent.meshes_of(kind).map(_fading)


func _process(_delta: float) -> void:
	var center: Vector2

	if streamer == null or streamer.focus == null:
		return

	center = Vector2(streamer.focus.global_position.x, streamer.focus.global_position.z)

	if (
		not _has_pending
		and _last_scan_center.is_finite()
		and center.distance_squared_to(_last_scan_center) < REPLAN_DISTANCE_SQ
	):
		return

	_last_scan_center = center
	_drop_far_tiles(center)
	_has_pending = not _build_missing_tiles(center)


## Um chão de cratera (WildsScars) abriu em area: limpa e impede detalhe miúdo ali.
func exclude_scar(area: Rect2) -> void:
	_scar_rects.append(area)
	_invalidate_tiles_touching(area)
	_has_pending = true


## O chão de cratera em area sarou: libera os ladrilhos para refazerem o detalhe miúdo.
func restore_scar(area: Rect2) -> void:
	_scar_rects.erase(area)
	_invalidate_tiles_touching(area)
	_has_pending = true


func tile_count() -> int:
	return _tiles.size()


func scar_rects() -> Array[Rect2]:
	return _scar_rects


func _invalidate_tiles_touching(area: Rect2) -> void:
	var keys: Array[Vector2i] = _tiles.keys()

	for coords: Vector2i in keys:
		var corner: Vector2 = Vector2(coords) * WildsClutter.TILE_SIZE
		var tile_area: Rect2 = Rect2(corner, Vector2.ONE * WildsClutter.TILE_SIZE)

		if tile_area.intersects(area):
			_tiles[coords].queue_free()
			_tiles.erase(coords)


func _drop_far_tiles(center: Vector2) -> void:
	var limit: float = WildsClutter.REACH + WildsClutter.TILE_SIZE
	var keys: Array[Vector2i] = _tiles.keys()

	for coords: Vector2i in keys:
		var distance: float = WildsClutter.tile_distance(coords, center)

		if distance > limit:
			_tiles[coords].queue_free()
			_tiles.erase(coords)


func _build_missing_tiles(center: Vector2) -> bool:
	var reach_tiles: int = ceili(WildsClutter.REACH / WildsClutter.TILE_SIZE) + 1
	var side: int = reach_tiles * 2 + 1
	var middle: Vector2i = WildsClutter.tile_of(center.x, center.y)
	var wanted: Array[Vector2i] = []
	var built: int = 0
	var missing_left: int

	for index in side * side:
		@warning_ignore("integer_division")
		var offset: Vector2i = Vector2i(index % side, index / side) - Vector2i.ONE * reach_tiles
		var coords: Vector2i = middle + offset
		var distance: float = WildsClutter.tile_distance(coords, center)

		if distance <= WildsClutter.REACH and not _tiles.has(coords):
			wanted.append(coords)

	if wanted.is_empty():
		return true

	wanted.sort_custom(
		func(first: Vector2i, second: Vector2i) -> bool:
			return (
				WildsClutter.tile_distance(first, center)
				< WildsClutter.tile_distance(second, center)
			)
	)
	missing_left = wanted.size()

	for coords: Vector2i in wanted:
		if built >= TILES_PER_FRAME:
			return false

		if _build_tile(coords):
			built += 1
			missing_left -= 1

	return missing_left == 0


func _build_tile(coords: Vector2i) -> bool:
	var corner: Vector2 = Vector2(coords) * WildsClutter.TILE_SIZE
	var chunk: WildsChunk
	var buffers: Dictionary[WildsClutter.Prop, PackedFloat32Array]
	var tile: Node3D

	if WildsClutter.is_town_tile(coords, clearing):
		tile = Node3D.new()
	else:
		chunk = streamer.chunk_at(corner.x + 1.0, corner.y + 1.0)

		if chunk == null:
			return false

		buffers = WildsClutter.generate_tile(chunk, coords, world_seed, clearing, _scar_rects)
		tile = _tile_node(corner, buffers)

	_tiles[coords] = tile
	add_child(tile)

	return true


func _tile_node(
	corner: Vector2, buffers: Dictionary[WildsClutter.Prop, PackedFloat32Array]
) -> Node3D:
	var tile: Node3D = Node3D.new()

	tile.position = Vector3(corner.x, 0.0, corner.y)

	for prop: WildsClutter.Prop in buffers:
		var transforms: PackedFloat32Array = buffers[prop]

		if not transforms.is_empty():
			_add_prop_meshes(tile, prop, transforms)

	return tile


func _add_prop_meshes(
	tile: Node3D, prop: WildsClutter.Prop, transforms: PackedFloat32Array
) -> void:
	var kind: WildsFlora.Kind = WildsClutter.FLORA_KIND_BY_PROP[prop]
	var meshes: Array = WildsChunkContent.meshes_of(kind)

	for mesh: Mesh in meshes:
		var instance: MultiMeshInstance3D = _build_multimesh(mesh, transforms)

		tile.add_child(instance)


static func _fading(mesh: Mesh) -> Mesh:
	return WildsPlantFade.mesh_of(mesh, WildsClutter.FADE_WINDOW)


func _build_multimesh(mesh: Mesh, transforms: PackedFloat32Array) -> MultiMeshInstance3D:
	var multimesh: MultiMesh = MultiMesh.new()
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()

	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _fading(mesh)
	@warning_ignore("integer_division")
	multimesh.instance_count = transforms.size() / FLOATS
	multimesh.buffer = transforms
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = WildsPlantFade.end_in_cell(
		WildsClutter.FADE_WINDOW, WildsClutter.TILE_SIZE
	)

	return instance
