extends GutTest
## Separa a luz dourada do preenchimento frio e protege os extremos do ciclo de dia e noite.

const SKY_MATERIAL: ShaderMaterial = preload("res://art/materials/sky.tres")
const GOLDEN_HEIGHT: float = 0.15
const NOON_HEIGHT: float = 0.707107
const NIGHT_HEIGHT: float = -0.707107


func test_golden_light_has_warm_highlights_and_cool_legible_shadows() -> void:
	var sunlight: Color = SkyPalette.sun_tint(GOLDEN_HEIGHT)
	var shade: Color = SkyPalette.ambient_tint(GOLDEN_HEIGHT, 1.0, 0.0)
	var balance: Vector2 = SkyPalette.contrast(GOLDEN_HEIGHT)

	assert_gt(sunlight.r - sunlight.b, 0.3, "sol quente")
	assert_gt(shade.b - shade.r, 0.35, "preenchimento azul-violeta")
	assert_gt(balance.x / balance.y, 1.75, "separa a luz direta da ambiente")
	assert_gt(balance.y, 0.7, "sombra ainda legível")
	assert_lt(SkyPalette.sky_share(GOLDEN_HEIGHT, 0.75), 0.5, "limita o rosa refletido")


func test_golden_valley_uses_cool_air_without_washing_the_foreground() -> void:
	var fog: Color = SkyPalette.fog_tint(GOLDEN_HEIGHT, 1.0, 0.0)
	var air: float = SkyPalette.air_share(GOLDEN_HEIGHT, 1.0)

	assert_gt(fog.b - fog.r, 0.12, "serras lilases em profundidade, não marrom")
	assert_gt(fog.r, fog.g, "bruma conserva o rosa do entardecer")
	assert_gt(air, 0.5, "bruma no fundo do vale")
	assert_lt(air, SkyPalette.air_share(NOON_HEIGHT, 1.0), "primeiro plano mais limpo")


func test_golden_sky_material_keeps_warmth_and_cloud_midtones() -> void:
	var sky_fill: float = _float_parameter(&"golden_sky_fill")
	var crest_parameter: Variant = SKY_MATERIAL.get_shader_parameter(&"golden_crest")
	var crest: Vector2 = crest_parameter if crest_parameter is Vector2 else Vector2.ZERO
	var crest_mix: float = _float_parameter(&"golden_crest_mix")
	var fold_mix: float = _float_parameter(&"golden_fold_mix")
	var shoulder: float = _float_parameter(&"golden_light_shoulder")
	var cloud_fill: float = _float_parameter(&"golden_cloud_fill")

	assert_between(sky_fill, 0.75, 0.92, "conserva o entardecer mesmo longe do sol")
	assert_gt(crest.y - crest.x, 0.6, "faixa de meios-tons sem cortar as luzes")
	assert_between(crest_mix, 0.4, 0.65, "preserva a luz direcional dos dois atlas")
	assert_between(fold_mix, 0.2, 0.5, "cor da dobra não cobre todo o seu volume")
	assert_between(cloud_fill, 0.8, 0.95, "as cristas distantes do sol continuam douradas")
	assert_between(shoulder, 0.98, 1.1, "luz forte com detalhe, sem cristas chapadas")


func test_sunset_keeps_the_warm_direct_light_and_direction() -> void:
	var sun: DirectionalLight3D = add_child_autofree(DirectionalLight3D.new())
	var cycle: DayNightCycle = add_child_autofree(DayNightCycle.new())
	var time_from_horizon: float = (
		asin(GOLDEN_HEIGHT / cos(deg_to_rad(SkyClock.PATH_TILT_DEGREES))) / TAU
	)
	var evening_time: float = SkyClock.SUNSET - time_from_horizon
	var direction: Vector3 = SkyClock.sun_direction(evening_time)
	var strength: float = smoothstep(-0.03, 0.18, direction.y)

	cycle.sun = sun
	cycle._light_with_sun_or_moon(direction, SkyClock.moon_direction(evening_time), Vector2.ZERO)

	assert_true(sun.visible, "sol ainda ilumina ao entardecer")
	assert_true(sun.light_color.is_equal_approx(Color(1.0, 0.84, 0.58)), "mantém a luz dourada")
	assert_gt(sun.light_energy, DayNightCycle.SUN_ENERGY * strength * 1.3, "luz direta não cai")
	assert_true(sun.global_basis.z.is_equal_approx(direction), "mantém direção e sombra do poente")


func test_noon_and_night_keep_their_existing_environment() -> void:
	var night: Color = SkyPalette.ambient_tint(NIGHT_HEIGHT, 0.0, 0.0)
	var noon: Color = SkyPalette.ambient_tint(NOON_HEIGHT, 1.0, 0.0)

	assert_eq(SkyPalette.contrast(NOON_HEIGHT), Vector2.ONE)
	assert_eq(SkyPalette.contrast(NIGHT_HEIGHT), Vector2.ONE)
	assert_true(night.is_equal_approx(Color(0.22, 0.28, 0.46)))
	assert_true(noon.is_equal_approx(Color(0.6, 0.76, 0.98)))
	assert_true(
		SkyPalette.fog_tint(NIGHT_HEIGHT, 0.0, 0.0).is_equal_approx(Color(0.05, 0.07, 0.12))
	)
	assert_almost_eq(SkyPalette.air_share(NIGHT_HEIGHT, 0.0), 1.0, 0.001)
	assert_almost_eq(SkyPalette.sky_share(NIGHT_HEIGHT, 0.3), 0.3, 0.001)
	assert_almost_eq(SkyPalette.air_share(NOON_HEIGHT, 1.0), 0.78, 0.001)
	assert_almost_eq(SkyPalette.sky_share(NOON_HEIGHT, 0.75), 0.75, 0.001)


func _float_parameter(parameter: StringName) -> float:
	var value: Variant = SKY_MATERIAL.get_shader_parameter(parameter)

	return float(value) if value is float or value is int else -1.0
