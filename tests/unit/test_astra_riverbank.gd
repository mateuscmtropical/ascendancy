extends GutTest
## A tinta da margem é visual: varia de forma contínua por posição, sem mudar a máscara usada
## por flora, estradas e navegação. Sem custo de ruído fora da margem.

const PAINT = preload("res://art/materials/riverbank_paint.tres")
const GRASS := Color(0.39, 0.6, 0.27, 0.18)


func test_shore_coverage_is_unchanged_at_every_wetness() -> void:
	for shore: float in [0.0, 0.13, 0.42, 0.97, 1.0]:
		var painted: Color = PAINT.blend_at(GRASS, 14.0, -26.0, shore)
		var old: Color = GRASS.lerp(Color(0.72, 0.64, 0.46), shore)

		assert_almost_eq(painted.a, old.a, 0.000001, "a mesma máscara de margem e relva")

	assert_eq(PAINT.blend_at(GRASS, 2.0, 7.0, 0.0), GRASS)


func test_shore_deposits_have_broad_light_and_dark_patches() -> void:
	var lowest: float = 1.0
	var highest: float = 0.0

	for i: int in range(-96, 97, 2):
		var color: Color = PAINT.blend_at(GRASS, float(i), 31.0, 1.0)

		lowest = minf(lowest, color.r)
		highest = maxf(highest, color.r)
		assert_eq(color, PAINT.blend_at(GRASS, float(i), 31.0, 1.0), "cor determinista")

	assert_lt(lowest, 0.44, "há trechos de argila úmida")
	assert_gt(highest, 0.66, "a areia clara continua à vista")


func test_sampling_is_continuous_across_chunk_boundaries() -> void:
	var seam: float = WildsChunk.SIZE
	var left: Color = PAINT.blend_at(GRASS, seam - 0.001, 13.0, 1.0)
	var right: Color = PAINT.blend_at(GRASS, seam + 0.001, 13.0, 1.0)

	assert_almost_eq(left.r, right.r, 0.001)
	assert_almost_eq(left.g, right.g, 0.001)
	assert_almost_eq(left.b, right.b, 0.001)


func test_builder_only_repaints_vertices_inside_the_existing_bank() -> void:
	var terrain := FlatBank.new(531, 1)
	var base: Color = WildsChunkBuilder.grass_color(terrain, 0.0, 0.0)

	for rise: float in [-0.2, 0.0, 0.35, 0.7, 1.0]:
		var wetness: float = 1.0 - smoothstep(0.0, WildsChunkBuilder.SHORE_HEIGHT, rise)
		var result: Color = WildsChunkBuilder.ground_color(terrain, 0.0, 0.0, 5.0 + rise)
		var target: Color = PAINT.blend_at(base, 0.0, 0.0, wetness)

		assert_true(result.is_equal_approx(target), "a malha recebe a cor da margem ou a relva")


class FlatBank:
	extends WildsTerrain

	func water_level_at(_x: float, _z: float) -> float:
		return 5.0
