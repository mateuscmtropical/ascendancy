extends GutTest
## Com MSAA a UV passa um pouco da beirada da malha: "1 - |2u - 1|" fica negativo, pow dele dá NaN e
## o glow espalha (o dragão todo branco do dono, 20/12). Quem mede a distância à beirada assim tem
## de prender em zero.

const SHADERS: String = "res://art/shaders"
const KNIGHT: String = "res://features/floor"
const KNIGHT_FIRE: String = '#include "res://features/floor/knight_fire.gdshaderinc"'


func test_the_distance_to_a_ribbon_edge_never_goes_below_zero() -> void:
	var loose: RegEx = RegEx.create_from_string("= 1\\.0 - abs\\(UV\\.[xy] \\* 2\\.0 - 1\\.0\\)")

	for file: String in DirAccess.get_files_at(SHADERS):
		if file.ends_with(".gdshader"):
			var code: String = FileAccess.get_file_as_string(SHADERS.path_join(file))

			assert_null(loose.search(code), file)

	assert_string_contains(CleaveRibbon.SHADER_CODE, "max(1.0 - across, 0.0)")


func test_the_colour_of_a_vertex_is_held_before_it_is_raised() -> void:
	var file: String = FileAccess.get_file_as_string(SHADERS + "/wilds_ground_color.gdshaderinc")
	var held: int = file.find("ground_color = clamp(ground_color, vec4(0.0), vec4(1.0));")

	assert_gt(held, 0, "a cor passa da beirada do triângulo e fica negativa")
	assert_gt(file.find("pow(ground_color.rgb"), held)
	assert_string_contains(file, "if (!(size > 1e-9))")


## A copa rosa cortada ao meio de noite (print do dono, 26/12): ATTENUATION com piso acende o que
## está fora do alcance da lâmpada, em quadrados da tela. O piso só vale para o sol.
func test_no_lamp_lights_past_its_own_range() -> void:
	var lifted: RegEx = RegEx.create_from_string("mix\\([^,]+, 1\\.0, (ATTENUATION|reach)\\)")

	for file: String in DirAccess.get_files_at(SHADERS):
		if not (file.ends_with(".gdshader") or file.ends_with(".gdshaderinc")):
			continue

		for line: String in FileAccess.get_file_as_string(SHADERS.path_join(file)).split("\n"):
			if lifted.search(line) != null:
				assert_true(
					"LIGHT_IS_DIRECTIONAL ?" in line or "* from_sun, 1.0" in line, file + line
				)


## With the camera pressed into a corner of his hall one tongue of the fire of the forsworn knight
## hid the whole fight (seen in the film of 2027-01-01): whatever burns with it thins out before the
## eye.
func test_no_fire_of_the_knight_fills_the_screen() -> void:
	var burning: int = 0

	for file: String in DirAccess.get_files_at(KNIGHT):
		var code: String = FileAccess.get_file_as_string(KNIGHT.path_join(file))

		if file.ends_with(".gdshader") and KNIGHT_FIRE in code:
			burning += 1
			assert_string_contains(code, "off_the_eye(VERTEX)")

	assert_gt(burning, 3)
