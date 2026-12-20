extends GutTest
## Com MSAA a UV passa um pouco da beirada da malha: "1 - |2u - 1|" fica negativo, pow dele dá NaN e
## o glow espalha (o dragão todo branco do dono, 20/12). Quem mede a distância à beirada assim tem
## de prender em zero.

const SHADERS: String = "res://art/shaders"


func test_the_distance_to_a_ribbon_edge_never_goes_below_zero() -> void:
	var loose: RegEx = RegEx.create_from_string("= 1\\.0 - abs\\(UV\\.[xy] \\* 2\\.0 - 1\\.0\\)")

	for file: String in DirAccess.get_files_at(SHADERS):
		if file.ends_with(".gdshader"):
			var code: String = FileAccess.get_file_as_string(SHADERS.path_join(file))

			assert_null(loose.search(code), file)

	assert_string_contains(CleaveRibbon.SHADER_CODE, "max(1.0 - across, 0.0)")
