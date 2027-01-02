extends GutTest
## Capim de longe (WildsFarGrass): o campo não pode ficar pelado a 65 m de quem joga, onde a grama
## de perto acaba (defeito visto pelo dono do jogo), e continua barato.

const SEED: int = 4242
## A grama de perto acabava a 65 m; o alcance pedido é de umas 6 vezes isso.
const LEAST_REACH: float = 380.0
const MOST_TRIANGLES_PER_CHUNK: int = 25000

var _chunk: WildsChunk


func before_all() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(SEED, 0, null)

	_chunk = WildsChunkBuilder.build(terrain, Vector2i(3, 2))


func test_there_is_grass_at_every_distance_up_to_the_far_end() -> void:
	var full_until: float = GrassCover.FADE_FROM
	var covered_to: float = 0.0

	for band: WildsFarGrass.Band in WildsFarGrass.SHOWN_FROM_TO:
		var shown: Vector4 = WildsFarGrass.SHOWN_FROM_TO[band]

		assert_lt(shown.x, full_until, "a faixa nasce antes de a anterior encolher")
		assert_lt(shown.y, lerpf(full_until, maxf(covered_to, GrassCover.FADE_TO), 0.9))
		full_until = shown.z
		covered_to = shown.w

	assert_gt(covered_to, LEAST_REACH)


func test_the_grass_ends_before_the_loaded_chunks_do() -> void:
	var streamer: WildsStreamer = autofree(WildsStreamer.new())
	var last: Vector4 = WildsFarGrass.SHOWN_FROM_TO[WildsFarGrass.Band.HORIZON]

	assert_lt(
		last.z, streamer.view_radius * WildsChunk.SIZE, "some antes da borda do último pedaço"
	)


func test_every_chunk_brings_its_own_far_grass_and_it_is_cheap() -> void:
	var view: WildsChunkView = autofree(WildsChunkView.build(_chunk))
	var grass: WildsFarGrass = view.get_node("FarGrass")
	var triangles: int = 0

	for band: MultiMeshInstance3D in grass.get_children():
		var indices_or_points: Array = band.multimesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = indices_or_points[Mesh.ARRAY_VERTEX]

		@warning_ignore("integer_division")
		triangles += points.size() / 3 * band.multimesh.instance_count
		assert_eq(band.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	assert_eq(grass.get_child_count(), WildsFarGrass.SHOWN_FROM_TO.size())
	assert_between(triangles, 10000, MOST_TRIANGLES_PER_CHUNK)


func test_the_blades_read_the_ground_of_their_chunk() -> void:
	var grass: WildsFarGrass = autofree(WildsFarGrass.build(_chunk))
	var band: MultiMeshInstance3D = grass.get_child(0)
	var material: ShaderMaterial = band.material_override
	var relief: Image = (material.get_shader_parameter(&"chunk_relief") as Texture2D).get_image()
	var worst_miss: float = 0.0

	for index in WildsChunk.SAMPLES_PER_SIDE * WildsChunk.SAMPLES_PER_SIDE:
		@warning_ignore("integer_division")
		var texel: Vector2i = Vector2i(
			index % WildsChunk.SAMPLES_PER_SIDE, index / WildsChunk.SAMPLES_PER_SIDE
		)

		worst_miss = maxf(worst_miss, absf(relief.get_pixelv(texel).r - _chunk.heights[index]))

	assert_lt(worst_miss, 0.001)
	assert_eq(material.get_shader_parameter(&"chunk_corner"), _chunk.area().position)
	assert_false(
		"- NODE_POSITION_WORLD" in material.shader.code,
		"no MultiMesh ele é o centro do canteiro: o capim voava ou ficava enterrado"
	)


## A inclinação de cada amostra vem dos mesmos quatro vértices do relevo. O miolo preserva
## a diferença original; nas bordas vale a normal calculada com a fileira a mais do vizinho.
func test_the_relief_has_the_slope_and_the_shore_of_every_vertex() -> void:
	var side: int = WildsChunk.SAMPLES_PER_SIDE
	var slope_error: float = 0.0
	var inner_error: float = 0.0
	var height_error: float = 0.0
	var shore_error: float = 0.0

	WildsFarGrass.prepare(_chunk)

	for vertex in side * side:
		var x: int = vertex % side
		@warning_ignore("integer_division")
		var z: int = vertex / side
		var texel: Color = _chunk.grass_relief.get_pixel(x, z)
		var normal: Vector3 = Vector3(-texel.g, 2.0 * WildsChunk.CELL, -texel.b).normalized()

		slope_error = maxf(slope_error, normal.distance_to(_chunk.normals[vertex]))
		height_error = maxf(height_error, absf(texel.r - _chunk.heights[vertex]))
		shore_error = maxf(shore_error, absf(texel.a - _chunk.colors[vertex].a))

		if x > 0 and x < side - 1 and z > 0 and z < side - 1:
			var east: float = _chunk.heights[vertex + 1] - _chunk.heights[vertex - 1]
			var south: float = _chunk.heights[vertex + side] - _chunk.heights[vertex - side]

			inner_error = maxf(inner_error, maxf(absf(texel.g - east), absf(texel.b - south)))

	assert_lt(slope_error, 0.0001, "the grass receives the ground's own lighting normal")
	assert_eq(inner_error, 0.0, "unchanged interior slope data")
	assert_eq(height_error, 0.0, "unchanged blade seating")
	assert_eq(shore_error, 0.0, "unchanged shore mask")


## Regressão numa ladeira real do primeiro andar: as duas margens do mesmo pedaço de
## terreno discordavam sobre deixar ou não crescer capim e recebiam normais distintas.
func test_far_grass_has_no_slope_or_growth_seam_between_chunks() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	var left: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(-3, 5))
	var right: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(-2, 5))
	var below: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(-3, 6))
	var last: int = WildsChunk.SAMPLES_PER_SIDE - 1

	WildsFarGrass.prepare(left)
	WildsFarGrass.prepare(right)
	WildsFarGrass.prepare(below)

	assert_lt(_seam_error(left, right, true), 0.0001, "east/west normal seam")
	assert_lt(_seam_error(left, below, false), 0.0001, "north/south normal seam")
	assert_eq(_growth(left.grass_relief.get_pixel(last, 12)), 0.0, "left cliff")
	assert_eq(_growth(right.grass_relief.get_pixel(0, 12)), 0.0, "right cliff")


func _seam_error(first: WildsChunk, second: WildsChunk, east: bool) -> float:
	var last: int = WildsChunk.SAMPLES_PER_SIDE - 1
	var worst: float = 0.0

	for i in WildsChunk.SAMPLES_PER_SIDE:
		var a: Vector2i = Vector2i(last, i) if east else Vector2i(i, last)
		var b: Vector2i = Vector2i(0, i) if east else Vector2i(i, 0)
		var first_texel: Color = first.grass_relief.get_pixelv(a)
		var second_texel: Color = second.grass_relief.get_pixelv(b)

		worst = maxf(
			worst, maxf(absf(first_texel.g - second_texel.g), absf(first_texel.b - second_texel.b))
		)

	return worst


func _growth(texel: Color) -> float:
	var normal: Vector3 = Vector3(-texel.g, 2.0 * WildsChunk.CELL, -texel.b).normalized()

	return smoothstep(0.78, 0.84, normal.y)


## O material do pedaço é montado à mão (duplicate() segurava o quadro): nada do comum pode faltar.
func test_every_chunk_has_all_that_the_shared_material_has() -> void:
	var grass: WildsFarGrass = autofree(WildsFarGrass.build(_chunk))
	var material: ShaderMaterial = (grass.get_child(0) as MultiMeshInstance3D).material_override
	var shared: int = 0

	for uniform: Dictionary in WildsFarGrass.MATERIAL.shader.get_shader_uniform_list():
		var value: Variant = WildsFarGrass.MATERIAL.get_shader_parameter(uniform.name)

		if value != null:
			var expected: Variant = value
			if uniform.name == &"built_rect_count":
				var area: Rect2 = _chunk.area().grow(WildsFarGrass.PATCH_EDGE_MARGIN)
				if not WildsFarGrass._built_rects.any(
					func(rect: Rect2) -> bool: return rect.intersects(area, true)
				):
					expected = 0

			shared += 1
			assert_eq(material.get_shader_parameter(uniform.name), expected, uniform.name)

	assert_eq(material.shader, WildsFarGrass.MATERIAL.shader)
	assert_gt(shared, 0)


func test_a_flower_field_is_the_same_near_and_far() -> void:
	var fields: WildsFlowerFields = WildsFlowerFields.new(SEED)
	var area: Rect2 = _chunk.area()
	var spot: Vector2 = area.position + Vector2(20.0, 36.0)
	var texel: Color

	WildsFarGrass.open_world(SEED, null)
	texel = WildsFarGrass._field_image(area).get_pixel(5, 9)

	assert_eq(roundi(texel.r * 255.0), int(fields.field_kind_at(spot.x, spot.y)))
	assert_almost_eq(texel.g, fields.patch_share_at(spot.x, spot.y), 0.005)


func test_no_far_grass_on_the_village_ground() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()

	WildsFarGrass.open_world(SEED, clearing)

	assert_eq(
		WildsFarGrass.MATERIAL.get_shader_parameter(&"built_rect_count"),
		clearing.built_rects().size()
	)
	WildsFarGrass.open_world(SEED, null)
	assert_eq(WildsFarGrass.MATERIAL.get_shader_parameter(&"built_rect_count"), 0)


## Em solo inteiramente nu o shader já colapsa cada triângulo em um único ponto:
## não precisamos enviar nenhuma lâmina ou textura à placa para esse pedaço.
func test_totally_bare_chunk_has_no_far_grass_draw() -> void:
	var chunk: WildsChunk = _bare_test_chunk()
	var view: WildsFarGrass = autofree(WildsFarGrass.build(chunk))

	assert_eq(view.get_child_count(), 0)
	assert_null(view._material.get_shader_parameter(&"chunk_relief"))


## Uma única amostra viva na divisa serve aos quatro canteiros. Os que ficam guardam
## exatamente o giro e o lugar que tinham, não os do novo índice compactado.
func test_one_green_texel_keeps_adjacent_grass_patches_with_the_same_transforms() -> void:
	var chunk: WildsChunk = _bare_test_chunk()
	var cells: int = int(WildsFarGrass.PATCH_SIZE / WildsChunk.CELL)
	var edge: int = cells * 2

	chunk.colors[edge * WildsChunk.SAMPLES_PER_SIDE + edge] = Color(0.2, 0.5, 0.1, 0.0)

	var grass: WildsFarGrass = autofree(WildsFarGrass.build(chunk))
	var kept: PackedInt32Array = [5, 6, 9, 10]
	var turns: int = hash(chunk.coords)

	assert_eq(grass.get_child_count(), 2)
	assert_eq(chunk.grass_patches, kept)
	for band: MultiMeshInstance3D in grass.get_children():
		assert_eq(band.multimesh.instance_count, kept.size())
		# O servidor de desenho falso sempre devolve a identidade.
		if DisplayServer.get_name() == "headless":
			continue

		for entry in mini(kept.size(), band.multimesh.instance_count):
			var index: int = kept[entry]
			@warning_ignore("integer_division")
			var patch: Vector3 = Vector3(index % 4, 0.0, index / 4)
			var middle: Vector3 = (patch + Vector3(0.5, 0.0, 0.5)) * WildsFarGrass.PATCH_SIZE
			var turn: float = float((turns >> (2 * index)) & 3) * PI / 2.0

			assert_true(
				band.multimesh.get_instance_transform(entry).is_equal_approx(
					Transform3D(Basis(Vector3.UP, turn), middle)
				)
			)


## Só o canteiro inteiramente sob o retângulo desaparece. Na borda o shader mantém o
## seu recorte por lâmina; longe dele o laço de retângulos não executa.
func test_far_grass_omits_only_whole_town_patches_and_keeps_partial_edges() -> void:
	var clearing: WildsClearing = WildsClearing.new([Rect2(-2.0, -2.0, 32.0, 19.0)], 0.0)
	var chunk: WildsChunk = _bare_test_chunk()

	WildsFarGrass.open_world(SEED, clearing)
	chunk.coords = Vector2i.ZERO
	chunk.colors.fill(Color(0.2, 0.5, 0.1, 0.0))
	var touching: WildsFarGrass = autofree(WildsFarGrass.build(chunk))
	for band: MultiMeshInstance3D in touching.get_children():
		assert_eq(band.multimesh.instance_count, 15)

	assert_eq(touching.get_child_count(), 2)
	assert_eq(touching._material.get_shader_parameter(&"built_rect_count"), 1)

	chunk.coords = Vector2i(-10, -10)
	var far: WildsFarGrass = autofree(WildsFarGrass.build(chunk))
	for band: MultiMeshInstance3D in far.get_children():
		assert_eq(band.multimesh.instance_count, 16)

	assert_eq(far._material.get_shader_parameter(&"built_rect_count"), 0)
	WildsFarGrass.open_world(SEED, null)


func _bare_test_chunk() -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(Vector2i(-3, 5))
	var size_in_points: int = WildsChunk.SAMPLES_PER_SIDE * WildsChunk.SAMPLES_PER_SIDE

	chunk.colors.resize(size_in_points)
	chunk.colors.fill(Color(0.72, 0.64, 0.46, 1.0))
	chunk.heights.resize(size_in_points)
	chunk.normals.resize(size_in_points)
	chunk.normals.fill(Vector3.UP)
	return chunk
