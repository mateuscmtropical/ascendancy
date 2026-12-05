extends GutTest
## Estilo da água por andar (WaterStyle, WaterStyles): os andares só configuram.

const SHADER: Shader = preload("res://art/shaders/river_water.gdshader")


func test_default_floor_gets_the_clear_style() -> void:
	assert_eq(WaterStyles.for_floor(0), WaterStyles.PRESETS[WaterStyles.DEFAULT_PRESET])
	assert_eq(WaterStyles.for_floor(99), WaterStyles.PRESETS[WaterStyles.DEFAULT_PRESET])


func test_a_floor_can_pick_another_preset() -> void:
	var swamp: WaterStyle = WaterStyles.for_floor(3, {3: &"swamp"})

	assert_eq(swamp, WaterStyles.PRESETS[&"swamp"])
	assert_ne(swamp, WaterStyles.for_floor(2, {3: &"swamp"}), "os outros andares seguem no padrão")


func test_presets_look_different() -> void:
	var clear: WaterStyle = WaterStyles.PRESETS[&"clear"]
	var swamp: WaterStyle = WaterStyles.PRESETS[&"swamp"]
	var glacier: WaterStyle = WaterStyles.PRESETS[&"glacier"]

	assert_gt(swamp.absorption.x, clear.absorption.x, "pântano engole mais luz")
	assert_lt(glacier.absorption.x, clear.absorption.x, "geleira é mais limpa")
	assert_ne(swamp.band_colors.get_color(0), clear.band_colors.get_color(0))


func test_every_listed_parameter_exists_on_the_style() -> void:
	var style: WaterStyle = WaterStyles.PRESETS[&"clear"]

	for parameter in WaterStyle.SHADER_PARAMETERS:
		assert_true(parameter in style, "WaterStyle.%s existe" % parameter)


func test_every_listed_parameter_is_a_shader_uniform() -> void:
	for parameter in WaterStyle.SHADER_PARAMETERS:
		var pattern: RegEx = RegEx.create_from_string("uniform\\s+\\w+\\s+%s\\b" % parameter)

		assert_not_null(pattern.search(SHADER.code), "uniform %s no shader" % parameter)


func test_apply_to_copies_values_and_builds_the_band_ramp() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	var swamp: WaterStyle = WaterStyles.PRESETS[&"swamp"]

	material.shader = SHADER
	swamp.apply_to(material)

	assert_eq(material.get_shader_parameter(&"absorption"), swamp.absorption)
	assert_eq(material.get_shader_parameter(&"caustics_strength"), swamp.caustics_strength)
	assert_true(material.get_shader_parameter(&"band_ramp") is GradientTexture1D)
