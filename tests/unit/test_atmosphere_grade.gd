extends GutTest
## Cor do ar pela hora (AtmosphereGrade): de dia claro nada muda; só o sol baixo e a noite mexem.

const NOON_SUN: Color = Color(1.0, 0.902, 0.769)
const DAY_FOG: Color = Color(0.48, 0.64, 0.86)
const CLEAR_DENSITY: float = 0.0009
const CLEAR_SCATTER: float = 0.2
const DAY_SATURATION: float = 1.1


func test_the_high_sun_keeps_the_noon_color() -> void:
	assert_true(AtmosphereGrade.sun_color_for(0.4).is_equal_approx(NOON_SUN))
	assert_true(AtmosphereGrade.sun_color_for(1.0).is_equal_approx(NOON_SUN))


func test_the_sun_warms_all_the_way_down_without_turning_pure_red() -> void:
	var heights: PackedFloat32Array = [0.4, 0.3, 0.2, 0.1, 0.05, 0.0, -0.1]
	var previous: Color = AtmosphereGrade.sun_color_for(0.5)

	for height in heights:
		var color: Color = AtmosphereGrade.sun_color_for(height)

		assert_lte(color.g, previous.g, "verde não sobe com o sol descendo (%.2f)" % height)
		assert_lte(color.b, previous.b, "azul não sobe com o sol descendo (%.2f)" % height)
		assert_gt(color.g, 0.4, "nunca vermelho puro (%.2f)" % height)
		previous = color


func test_the_sun_color_has_no_jump_between_table_knots() -> void:
	var below: Color = AtmosphereGrade.sun_color_for(0.26 - 0.001)
	var above: Color = AtmosphereGrade.sun_color_for(0.26 + 0.001)

	assert_almost_eq(below.g, above.g, 0.01)
	assert_almost_eq(below.b, above.b, 0.01)


func test_clear_day_haze_is_the_scene_haze() -> void:
	var environment: Environment = _clear_environment()
	var grade: AtmosphereGrade = AtmosphereGrade.new(environment)

	grade.thicken_haze(environment, 0.0, 1.0)
	grade.drain_night_color(environment, 1.0)

	assert_almost_eq(environment.fog_density, CLEAR_DENSITY, 0.000001)
	assert_almost_eq(environment.fog_sun_scatter, CLEAR_SCATTER, 0.0001)
	assert_almost_eq(environment.adjustment_saturation, DAY_SATURATION, 0.0001)
	assert_true(AtmosphereGrade.fog_color_for(DAY_FOG, 0.0).is_equal_approx(DAY_FOG))


func test_golden_hour_thickens_the_haze_and_turns_it_to_the_sun() -> void:
	var environment: Environment = _clear_environment()
	var grade: AtmosphereGrade = AtmosphereGrade.new(environment)
	var fog: Color = AtmosphereGrade.fog_color_for(DAY_FOG, 1.0)

	grade.thicken_haze(environment, 1.0, 1.0)

	assert_almost_eq(
		environment.fog_density, CLEAR_DENSITY * AtmosphereGrade.TWILIGHT_HAZE_DENSITY, 0.000001
	)
	assert_almost_eq(environment.fog_sun_scatter, AtmosphereGrade.TWILIGHT_SUN_SCATTER, 0.0001)
	assert_gt(fog.r, fog.b, "bruma do crepúsculo segue quente")
	# Pêssego, não lilás: a bruma lilás lavava o verde da grama no print do PC (16/12).
	assert_gt(fog.g, fog.b, "e puxa para o pêssego, não para o lilás")


func test_haze_applied_twice_does_not_pile_up() -> void:
	var environment: Environment = _clear_environment()
	var grade: AtmosphereGrade = AtmosphereGrade.new(environment)

	grade.thicken_haze(environment, 1.0, 3.2)
	grade.thicken_haze(environment, 1.0, 3.2)
	grade.thicken_haze(environment, 0.0, 1.0)

	assert_almost_eq(environment.fog_density, CLEAR_DENSITY, 0.000001)
	assert_almost_eq(environment.fog_sun_scatter, CLEAR_SCATTER, 0.0001)


func test_a_scene_with_more_sun_scatter_keeps_it_at_golden_hour() -> void:
	assert_almost_eq(AtmosphereGrade.sun_scatter_for(0.9, 1.0), 0.9, 0.0001)


func test_the_night_loses_color_and_the_day_gets_it_back() -> void:
	var environment: Environment = _clear_environment()
	var grade: AtmosphereGrade = AtmosphereGrade.new(environment)

	grade.drain_night_color(environment, 0.0)

	assert_almost_eq(
		environment.adjustment_saturation,
		DAY_SATURATION * AtmosphereGrade.NIGHT_SATURATION_SHARE,
		0.0001
	)

	grade.drain_night_color(environment, 1.0)

	assert_almost_eq(environment.adjustment_saturation, DAY_SATURATION, 0.0001)


func _clear_environment() -> Environment:
	var environment: Environment = Environment.new()

	environment.fog_density = CLEAR_DENSITY
	environment.fog_sun_scatter = CLEAR_SCATTER
	environment.adjustment_saturation = DAY_SATURATION

	return environment
