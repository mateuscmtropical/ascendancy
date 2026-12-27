extends GutTest
## O acabamento pictórico deve continuar sendo o mesmo nos LODs e nos materiais
## usados enquanto uma árvore cai, some à distância ou recebe fuligem.

const GROUND_INCLUDE: String = "res://art/shaders/wilds_ground_color.gdshaderinc"
const CANOPY_INCLUDE: String = "res://art/shaders/foliage_canopy.gdshaderinc"
const GROUND_SHADERS: Array[String] = [
	"res://art/shaders/wilds_ground.gdshader",
	"res://art/shaders/wilds_ground_opaque.gdshader",
	"res://art/shaders/far_grass.gdshader",
]
const CANOPY_SHADERS: Array[String] = [
	"res://art/shaders/foliage_canopy.gdshader",
	"res://art/shaders/foliage_canopy_solid.gdshader",
	"res://art/shaders/foliage_canopy_fading.gdshader",
	"res://art/shaders/foliage_canopy_falling.gdshader",
	"res://art/shaders/foliage_canopy_sooty.gdshader",
	"res://art/shaders/foliage_canopy_solid_sooty.gdshader",
]
const CROWN_PARAMS: Dictionary[StringName, float] = {
	&"crown_mass_strength": 0.46,
	&"crown_dome_target": 0.27,
	&"crown_diffuse_gain": 0.35,
}


func test_all_terrain_variants_share_the_same_macro_color_and_can_be_tuned() -> void:
	for path: String in GROUND_SHADERS:
		var shader: Shader = load(path) as Shader
		assert_not_null(shader, path)
		assert_string_contains(shader.code, GROUND_INCLUDE)
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = shader
		for parameter: StringName in [&"meadow_mass_strength", &"cliff_plane_strength"]:
			material.set_shader_parameter(parameter, 0.25)
			assert_eq(material.get_shader_parameter(parameter), 0.25, "%s: %s" % [path, parameter])

	var source: String = FileAccess.get_file_as_string(GROUND_INCLUDE)
	# Há uma definição e uma chamada em cada caminho de cor:
	# o terreno (wilds_ground_albedo) e a cor copiada pelas lâminas (wilds_meadow_color).
	assert_eq(source.count("meadow_mass_tint("), 3)
	assert_string_contains(source, "1.0 - crop_share(biome_color)")
	assert_string_contains(
		source, "ground = mix(ground, biome_color * (0.9 + 0.2 * fine), ground_color.a)"
	)


func test_canopy_tuning_survives_all_shader_variants() -> void:
	var leaves: ShaderMaterial = ShaderMaterial.new()
	leaves.shader = WildsFoliage.FOLIAGE_SHADER
	for parameter: StringName in CROWN_PARAMS:
		assert_has(WildsFoliage.LEAF_PARAMETERS, parameter)
		leaves.set_shader_parameter(parameter, CROWN_PARAMS[parameter])

	for path: String in CANOPY_SHADERS:
		var shader: Shader = load(path) as Shader
		assert_not_null(shader, path)
		assert_string_contains(shader.code, CANOPY_INCLUDE)
		var copy: ShaderMaterial = WildsFoliage.with_shader(leaves, shader)
		for parameter: StringName in CROWN_PARAMS:
			assert_eq(
				copy.get_shader_parameter(parameter),
				CROWN_PARAMS[parameter],
				"%s: %s" % [path, parameter]
			)


func test_canopy_mass_respects_the_atlas_transition_and_local_lights() -> void:
	var source: String = FileAccess.get_file_as_string(CANOPY_INCLUDE)
	assert_string_contains(source, "1.0 - smoothstep(180.0, 265.0, view_distance)")
	assert_eq(WildsImpostors.FADE_IN_START, 265.0)
	# A compensação do ALBEDO é do sol. A iluminação de uma lâmpada fica no
	# alcance de ATTENUATION, sem voltar a acender quadrados da copa de noite.
	assert_string_contains(source, "float paint = LIGHT_IS_DIRECTIONAL ? crown_mass : 0.0")
	assert_string_contains(
		source, "LIGHT_IS_DIRECTIONAL ? mix(0.22, 1.0, ATTENUATION) : ATTENUATION"
	)
	assert_string_contains(source, "ALPHA = use_alpha_scissor ? tex.a * coverage : 1.0")
