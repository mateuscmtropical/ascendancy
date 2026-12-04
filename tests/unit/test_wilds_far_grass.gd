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


## A inclinação vinha de quatro leituras da altura por vértice de lâmina; agora vem pronta, igual.
func test_the_relief_has_the_slope_and_the_shore_of_every_vertex() -> void:
	var side: int = WildsChunk.SAMPLES_PER_SIDE
	var inner: int = 7 * side + 12
	var corner: int = side * side - 1
	var relief: Image

	WildsFarGrass.prepare(_chunk)
	relief = _chunk.grass_relief

	for vertex: int in [inner, corner]:
		var x: int = vertex % side
		@warning_ignore("integer_division")
		var z: int = vertex / side
		var east: float = (
			_chunk.heights[z * side + mini(x + 1, side - 1)] - _chunk.heights[vertex - 1]
		)
		var south: float = (
			_chunk.heights[mini(z + 1, side - 1) * side + x] - _chunk.heights[vertex - side]
		)
		var texel: Color = relief.get_pixel(x, z)

		assert_almost_eq(texel.g, east, 0.0001)
		assert_almost_eq(texel.b, south, 0.0001)
		assert_almost_eq(texel.a, _chunk.colors[vertex].a, 0.0001)


## O material do pedaço é montado à mão (duplicate() segurava o quadro): nada do comum pode faltar.
func test_every_chunk_has_all_that_the_shared_material_has() -> void:
	var grass: WildsFarGrass = autofree(WildsFarGrass.build(_chunk))
	var material: ShaderMaterial = (grass.get_child(0) as MultiMeshInstance3D).material_override
	var shared: int = 0

	for uniform: Dictionary in WildsFarGrass.MATERIAL.shader.get_shader_uniform_list():
		var value: Variant = WildsFarGrass.MATERIAL.get_shader_parameter(uniform.name)

		if value != null:
			shared += 1
			assert_eq(material.get_shader_parameter(uniform.name), value, uniform.name)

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
