extends GutTest
## A cara da imagem num recurso só (WorldLook) e as copas da vila no shader pintado das do campo.

const LEAF_CARD: ShaderMaterial = preload("res://art/materials/tree_leaf_card.tres")
const LOOK: WorldLook = preload("res://features/sky/world_look.tres")


func test_the_look_dresses_the_environment_of_any_scene() -> void:
	var environment: Environment = Environment.new()

	LOOK.dress(environment)
	LOOK.grade(environment, 0.12, 1.0)
	assert_almost_eq(
		environment.adjustment_saturation, LOOK.golden_grade.y, 0.01, "o dourado tem a dele"
	)
	assert_true(environment.adjustment_enabled)
	assert_eq(environment.adjustment_color_correction, LOOK.color_curve)
	assert_not_null(LOOK.color_curve)
	assert_almost_eq(environment.fog_sky_affect, LOOK.fog_sky_affect, 0.001)
	assert_almost_eq(environment.glow_bloom, LOOK.glow_bloom, 0.001)


func test_the_closed_storm_is_thicker_than_any_clear_air() -> void:
	assert_eq(LOOK.air_share(-0.3, 0.0), 1.0, "de noite, a névoa da cena")
	assert_almost_eq(LOOK.air_share(0.9, 1.0), LOOK.day_air, 0.001)
	assert_almost_eq(LOOK.air_share(0.12, 1.0), LOOK.golden_air, 0.01)
	assert_gt(DayNightCycle.STORM_FOG_DENSITY, 2.0 * maxf(LOOK.day_air, LOOK.golden_air))


func test_the_shade_of_the_day_is_lavender_not_cyan() -> void:
	var stone: Color = Color(0.7, 0.54, 0.3) * SkyPalette.DAY_AMBIENT

	assert_gt(stone.r, stone.g, "a sombra da pedra creme não fica verde")
	assert_gt(SkyPalette.DAY_AMBIENT.b, SkyPalette.DAY_AMBIENT.r, "e continua fria")


func test_town_leaves_keep_their_texture_out_in_the_wilds() -> void:
	var leaves: ShaderMaterial = WildsFoliage.build_leaf_material(LEAF_CARD, Vector2(3.0, 14.0))

	assert_eq(
		leaves.get_shader_parameter(&"albedo_texture"),
		LEAF_CARD.get_shader_parameter(&"albedo_texture")
	)
	assert_true(leaves.get_shader_parameter(&"use_albedo_texture"))
	assert_eq(leaves.shader, WildsFoliage.FOLIAGE_SHADER)
	assert_eq(LEAF_CARD.get_shader_parameter(&"cloud_share"), 0.0, "a calçada não leva a nuvem")
	assert_null(leaves.get_shader_parameter(&"cloud_share"), "no campo a copa leva")
