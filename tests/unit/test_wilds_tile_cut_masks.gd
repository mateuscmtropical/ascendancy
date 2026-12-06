extends GutTest
## Máscara de cortes por ladrilho da WildsGrass (WildsTileCutMasks, WildsGrassCuts.masks_by_tile):
## um corte novo só testa os ladrilhos embaixo dele e só reenvia os ladrilhos cuja máscara mudou.

const SEED: int = 4711
const SENTINEL: Vector2i = Vector2i(7, 7)

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	WildsFarGrass.show_cuts(
		get_tree(), PackedVector4Array(), PackedVector4Array(), PackedFloat32Array(), 0
	)


## Olhar só os ladrilhos embaixo de cada corte dá a mesma máscara que testar cada ladrilho contra
## todos os cortes (mask_for_area), inclusive cortes em coordenadas negativas e na metade alta.
func test_masks_by_tile_match_testing_every_tile_against_every_cut() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var lines: PackedVector4Array = PackedVector4Array()
	var half_widths: PackedFloat32Array = PackedFloat32Array()
	var count: int = WildsGrass.MAX_CUTS
	var masks: Dictionary[Vector2i, Vector2i]
	var mismatches: int = 0
	var touched: int = 0

	random.seed = SEED

	for index in count:
		var start: Vector2 = Vector2(
			random.randf_range(-40.0, 40.0), random.randf_range(-40.0, 40.0)
		)
		var angle: float = random.randf() * TAU
		var length: float = 0.02 if index % 6 == 0 else random.randf_range(2.0, 24.0)
		var end: Vector2 = start + Vector2(cos(angle), sin(angle)) * length
		var width: float = random.randf_range(0.5, 6.0)

		lines.append(Vector4(start.x, start.y, end.x, end.y))
		half_widths.append(-width if index % 2 == 1 else width)

	masks = WildsGrassCuts.masks_by_tile(lines, half_widths, count, WildsGrass.TILE_SIZE)
	mismatches = _mismatches(masks, [lines, half_widths, count], WildsGrass.TILE_SIZE, false)
	touched = (
		masks.values().filter(func(mask: Vector2i) -> bool: return mask != Vector2i.ZERO).size()
	)

	assert_eq(mismatches, 0, "same mask on every tile")
	assert_gt(touched, 10, "the cuts reach several tiles")
	assert_lt(masks.size(), 144, "tiles away from every cut are not even listed")

	masks = WildsGrassCuts.masks_by_tile(lines, half_widths, count, WildsChunk.SIZE, true)
	mismatches = _mismatches(masks, [lines, half_widths, count], WildsChunk.SIZE, true)

	assert_eq(mismatches, 0, "same burns-only mask on every far grass chunk")


## Regressão de custo: cada queimado novo (a bola de fogo manda um a cada 2,5 m de voo) reenviava a
## máscara a todos os ~80 ladrilhos. Agora só os ladrilhos que ele toca recebem de novo.
func test_a_new_burn_only_resends_the_tiles_it_touches() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var near_tile: MultiMeshInstance3D = _tile_with_flowers()
	var far_tile: MultiMeshInstance3D = _tile_with_flowers()

	grass.world_seed = SEED
	_stage.add_child(grass)
	grass._put_tile(Vector2i(0, 0), true, near_tile)
	grass._put_tile(Vector2i(6, 6), true, far_tile)
	far_tile.set_instance_shader_parameter(&"cut_mask", SENTINEL)

	grass.burn_along(Vector3(4.0, 0.0, 4.0), Vector3(9.0, 0.0, 4.0), 1.5)

	assert_eq(near_tile.get_instance_shader_parameter(&"cut_mask"), Vector2i(1, 0))
	assert_eq(
		far_tile.get_instance_shader_parameter(&"cut_mask"),
		SENTINEL,
		"the far tile is not sent its unchanged mask again"
	)

	grass.cut_along(Vector3(100.0, 0.0, 100.0), Vector3(104.0, 0.0, 100.0), 1.0)

	assert_eq(
		far_tile.get_instance_shader_parameter(&"cut_mask"), Vector2i(2, 0), "a cut inside it does"
	)
	assert_eq(near_tile.get_instance_shader_parameter(&"cut_mask"), Vector2i(1, 0))


## Contar envios: dois queimados no mesmo ladrilho, o segundo reenvia só esse ladrilho.
func test_show_all_counts_only_changed_tiles() -> void:
	var masks: WildsTileCutMasks = WildsTileCutMasks.new()
	var tiles: Dictionary[Vector2i, MultiMeshInstance3D] = {}
	var lines: PackedVector4Array = PackedVector4Array([Vector4(4.0, 4.0, 9.0, 4.0)])
	var half_widths: PackedFloat32Array = PackedFloat32Array([-1.5])

	for index in 25:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % 5 - 2, index / 5 - 2)

		tiles[coords] = _tile_with_flowers()
		_stage.add_child(tiles[coords])

	assert_eq(masks.show_all(tiles, PackedVector4Array(), PackedFloat32Array(), 0, 16.0), 25)
	assert_eq(masks.show_all(tiles, lines, half_widths, 1, 16.0), 1, "one tile under the burn")

	lines.append(Vector4(-20.0, -20.0, -18.0, -20.0))
	half_widths.append(-1.0)

	assert_eq(masks.show_all(tiles, lines, half_widths, 2, 16.0), 1, "only the newly burnt tile")
	assert_eq(masks.show_all(tiles, lines, half_widths, 2, 16.0), 0, "nothing changed")


## Regressão de custo na grama de longe: cada queimado reenviava cut_count e cut_mask zerados a
## todos os pedaços longe dele. Pedaço que já sabe que nenhum queimado o toca não recebe de novo,
## e o queimado novo só é testado contra os pedaços embaixo dele.
func test_far_grass_untouched_by_burns_is_not_sent_again() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var near_far: WildsFarGrass = WildsFarGrass.build(_flat_chunk(Vector2i(0, 0)))
	var distant_far: WildsFarGrass = WildsFarGrass.build(_flat_chunk(Vector2i(4, 4)))

	grass.world_seed = SEED
	_stage.add_child(grass)
	_stage.add_child(near_far)
	_stage.add_child(distant_far)
	grass.burn_along(Vector3(10.0, 0.0, 20.0), Vector3(25.0, 0.0, 20.0), 3.0)
	distant_far._material.set_shader_parameter(&"cut_mask", SENTINEL)
	grass.burn_along(Vector3(40.0, 0.0, 40.0), Vector3(44.0, 0.0, 30.0), 2.0)

	assert_eq(near_far._material.get_shader_parameter(&"cut_mask"), Vector2i(3, 0))
	assert_eq(
		distant_far._material.get_shader_parameter(&"cut_mask"),
		SENTINEL,
		"the distant chunk is not sent its empty mask again"
	)
	assert_eq(near_far._chunk_coords(), Vector2i(0, 0))
	assert_eq(distant_far._chunk_coords(), Vector2i(4, 4))


## Quantos ladrilhos de 12 x 12 em volta da origem têm máscara diferente de mask_for_area.
func _mismatches(
	masks: Dictionary[Vector2i, Vector2i], cuts: Array, tile_size: float, is_burns_only: bool
) -> int:
	var mismatches: int = 0

	for tile_index in 144:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(tile_index % 12 - 6, tile_index / 12 - 6)
		var area: Rect2 = Rect2(Vector2(coords) * tile_size, Vector2.ONE * tile_size)
		var expected: Vector2i = WildsGrassCuts.mask_for_area(
			area, cuts[0], cuts[1], cuts[2], is_burns_only
		)

		mismatches += int(masks.get(coords, Vector2i.ZERO) != expected)

	return mismatches


func _flat_chunk(coords: Vector2i) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(coords)
	var count: int = WildsChunk.SAMPLES_PER_SIDE * WildsChunk.SAMPLES_PER_SIDE

	for _index in count:
		chunk.heights.append(0.0)
		chunk.normals.append(Vector3.UP)
		chunk.colors.append(Color(WildsChunkBuilder.MEADOW_GRASS, 0.0))

	return chunk


func _tile_with_flowers() -> MultiMeshInstance3D:
	var tile: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var flowers: MultiMeshInstance3D = MultiMeshInstance3D.new()

	flowers.name = WildsGrass.FLOWERS_NODE
	tile.add_child(flowers)

	return tile
