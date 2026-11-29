extends GutTest
## Testes do detalhe de perto das flores e da grama (features/wilds/wilds_grass_mesh.gd e
## variedade por flor em features/wilds/wilds_grass.gd).

const SEED: int = 20261128
const OTHER_SEED: int = 919


func test_tuft_mesh_builds_cupped_flower_head_stem_and_blade_ids() -> void:
	var mesh: ArrayMesh = WildsGrassMesh.tuft_mesh()
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var stats: Dictionary = _inspect_tuft_vertices(vertices, colors, uvs)

	assert_eq(stats["stem_count"], 4, "caule fino tem 4 vertices")
	assert_almost_eq(stats["stem_min_y"], 0.0, 0.001, "caule parte do chao")
	assert_gt(stats["stem_max_y"], WildsGrassMesh.HEAD_HEIGHT - 0.02, "caule chega na cabeca")
	assert_eq(stats["head_centers"], 1, "cabeca tem um centro unico")
	assert_eq(stats["head_rims"], WildsGrassMesh.HEAD_SEGMENTS, "borda tem 20 segmentos de petala")
	assert_gt(stats["rim_min_y"], stats["center_y"] + 0.02, "cabeca tem formato levemente em taca")
	assert_almost_eq(stats["blade_min_id"], 0.0, 0.001)
	assert_almost_eq(stats["blade_max_id"], 1.0, 0.001, "laminas carregam indice para variacao")
	assert_eq(stats["bad_head_uv"], 0, "UVs da borda ficam no disco polar centrado em (0.5, 0.5)")


func test_flower_variety_packing_is_deterministic_and_bounded() -> void:
	var open_a: Vector2 = WildsGrassMesh.pack_flower_variety(0.5, 0.4, 0.5)
	var open_b: Vector2 = WildsGrassMesh.pack_flower_variety(0.5, 0.4, 0.5)
	var bud: Vector2 = WildsGrassMesh.pack_flower_variety(0.5, 0.8, 0.05)
	var bud_scale: float = absf(bud.x)
	var is_open_bud: bool = WildsGrassMesh.is_bud_code(open_a.x)
	var is_closed_bud: bool = WildsGrassMesh.is_bud_code(bud.x)

	assert_eq(open_a, open_b, "empacotamento de variedade e deterministico")
	assert_false(is_open_bud, "flor aberta tem escala positiva")
	assert_between(open_a.x, WildsGrassMesh.SIZE_RANGE.x, WildsGrassMesh.SIZE_RANGE.y)
	assert_between(open_a.y, WildsGrassMesh.TILT_RANGE.x, WildsGrassMesh.TILT_RANGE.y)
	assert_true(is_closed_bud, "botao fechado tem sinal negativo")
	assert_between(bud_scale, WildsGrassMesh.BUD_SIZE_RANGE.x, WildsGrassMesh.BUD_SIZE_RANGE.y)
	assert_between(bud.y, WildsGrassMesh.TILT_RANGE.x, WildsGrassMesh.TILT_RANGE.y)


func test_wilds_grass_buffer_packs_deterministic_variety_and_buds() -> void:
	var first_node: WildsGrass = WildsGrass.new()
	var again_node: WildsGrass = WildsGrass.new()
	var other_node: WildsGrass = WildsGrass.new()
	var first: WildsGrass
	var again: WildsGrass
	var other: WildsGrass
	var chunk: WildsChunk = _flat_meadow_chunk()
	var samples: Dictionary
	var buffer_a: PackedFloat32Array
	var buffer_b: PackedFloat32Array
	var buffer_other: PackedFloat32Array
	var stats: Dictionary

	first_node.world_seed = SEED
	again_node.world_seed = SEED
	other_node.world_seed = OTHER_SEED
	first = add_child_autofree(first_node)
	again = add_child_autofree(again_node)
	other = add_child_autofree(other_node)
	samples = first._tile_samples(chunk, Vector2.ZERO)
	buffer_a = first._tuft_buffer(Vector2i.ZERO, Vector2.ZERO, samples, true)
	buffer_b = again._tuft_buffer(Vector2i.ZERO, Vector2.ZERO, samples, true)
	buffer_other = other._tuft_buffer(Vector2i.ZERO, Vector2.ZERO, samples, true)
	stats = _audit_buffer_variety(buffer_a)

	assert_eq(buffer_a, buffer_b, "variedade no buffer e deterministica")
	assert_ne(buffer_a, buffer_other, "outra semente varia tamanhos, inclinacoes e botoes")
	assert_gt(stats["open_count"], 100, "ladrilho tem flores abertas variadas")
	assert_gt(stats["bud_count"], 10, "ladrilho mistura botoes fechados")
	assert_gt(stats["max_size"] - stats["min_size"], 0.3, "flores variam de tamanho")
	assert_gt(stats["max_tilt"] - stats["min_tilt"], 0.25, "flores olham para direcoes diferentes")
	assert_eq(stats["out_of_range"], 0, "todos os tamanhos e inclinacoes respeitam os limites")


func _inspect_tuft_vertices(
	vertices: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array
) -> Dictionary:
	var stem_count: int = 0
	var stem_min_y: float = INF
	var stem_max_y: float = -INF
	var head_centers: int = 0
	var head_rims: int = 0
	var center_y: float = 0.0
	var rim_min_y: float = INF
	var blade_min_id: float = INF
	var blade_max_id: float = -INF
	var bad_head_uv: int = 0

	for index in vertices.size():
		var color: Color = colors[index]
		var point: Vector3 = vertices[index]
		var uv: Vector2 = uvs[index]

		if color.b > 0.5:
			stem_count += 1
			stem_min_y = minf(stem_min_y, point.y)
			stem_max_y = maxf(stem_max_y, point.y)
		elif color.r > 0.5 and color.g > 0.5:
			head_centers += 1
			center_y = point.y
		elif color.r > 0.5:
			var radius: float = (uv - Vector2(0.5, 0.5)).length()

			head_rims += 1
			rim_min_y = minf(rim_min_y, point.y)
			bad_head_uv += int(absf(radius - 0.5) > 0.02)
		else:
			blade_min_id = minf(blade_min_id, color.a)
			blade_max_id = maxf(blade_max_id, color.a)

	return {
		"stem_count": stem_count,
		"stem_min_y": stem_min_y,
		"stem_max_y": stem_max_y,
		"head_centers": head_centers,
		"head_rims": head_rims,
		"center_y": center_y,
		"rim_min_y": rim_min_y,
		"blade_min_id": blade_min_id,
		"blade_max_id": blade_max_id,
		"bad_head_uv": bad_head_uv,
	}


func _audit_buffer_variety(buffer: PackedFloat32Array) -> Dictionary:
	var open_count: int = 0
	var bud_count: int = 0
	var min_size: float = INF
	var max_size: float = -INF
	var min_tilt: float = INF
	var max_tilt: float = -INF
	var out_of_range: int = 0

	for offset in range(0, buffer.size(), GrassCover.FLOATS_PER_INSTANCE):
		var packed_size: float = buffer[offset + 12]
		var tilt: float = buffer[offset + 13]
		var is_bud: bool = WildsGrassMesh.is_bud_code(packed_size)

		var bad_tilt: bool = (
			tilt < WildsGrassMesh.TILT_RANGE.x - 0.001 or tilt > WildsGrassMesh.TILT_RANGE.y + 0.001
		)

		min_tilt = minf(min_tilt, tilt)
		max_tilt = maxf(max_tilt, tilt)
		out_of_range += int(bad_tilt)

		if is_bud:
			var bud_size: float = absf(packed_size)

			bud_count += 1
			out_of_range += int(
				(
					bud_size < WildsGrassMesh.BUD_SIZE_RANGE.x - 0.001
					or bud_size > WildsGrassMesh.BUD_SIZE_RANGE.y + 0.001
				)
			)
		else:
			open_count += 1
			min_size = minf(min_size, packed_size)
			max_size = maxf(max_size, packed_size)
			out_of_range += int(
				(
					packed_size < WildsGrassMesh.SIZE_RANGE.x - 0.001
					or packed_size > WildsGrassMesh.SIZE_RANGE.y + 0.001
				)
			)

	return {
		"open_count": open_count,
		"bud_count": bud_count,
		"min_size": min_size,
		"max_size": max_size,
		"min_tilt": min_tilt,
		"max_tilt": max_tilt,
		"out_of_range": out_of_range,
	}


func _flat_meadow_chunk() -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var side: int = WildsChunk.SAMPLES_PER_SIDE

	for _index in side * side:
		chunk.heights.append(0.0)
		chunk.normals.append(Vector3.UP)
		chunk.colors.append(Color(WildsChunkBuilder.MEADOW_GRASS, 0.0))

	return chunk
