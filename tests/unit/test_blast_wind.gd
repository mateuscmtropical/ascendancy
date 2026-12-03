extends GutTest
## Vento da explosão (BlastWind): as plantas leem o centro e a idade da onda, no passo do anel da
## onda de choque, e nada fica deitado depois que ela acaba.

const EFFECT_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")
const INCLUDE_PATH: String = "res://art/shaders/blast_wind.gdshaderinc"
const PLANT_CODE: PackedStringArray = [
	"res://art/shaders/grass_blades.gdshader",
	"res://art/shaders/far_grass.gdshader",
	"res://art/shaders/foliage_canopy.gdshaderinc",
]


func test_every_plant_shader_bends_with_the_blast() -> void:
	for path in PLANT_CODE:
		var code: String = FileAccess.get_file_as_string(path)

		assert_string_contains(code, INCLUDE_PATH)
		assert_string_contains(code, "blast_push(")


func test_the_globals_are_registered() -> void:
	for global_name: StringName in [BlastWind.SOURCE_NAME, BlastWind.TIMING_NAME]:
		assert_true(ProjectSettings.has_setting("shader_globals/%s" % global_name))


func test_the_wind_starts_where_the_shock_ring_starts() -> void:
	var code: String = FileAccess.get_file_as_string(INCLUDE_PATH)
	var start: float = code.get_slice("BLAST_FRONT_START = ", 1).to_float()

	assert_almost_eq(start * MushroomCloud.SHOCK_REACH, 0.6, 0.001)


func test_a_blast_brings_one_wind_that_goes_away() -> void:
	var effect: ExplosionEffect = EFFECT_SCENE.instantiate()
	var winds: Array[Node]
	var wind: BlastWind

	add_child_autofree(effect)
	effect.play_blast(ExplosionEffect.WEAK_ENERGY)
	winds = effect.get_children().filter(func(child: Node) -> bool: return child is BlastWind)

	assert_eq(winds.size(), 1)

	wind = winds[0]
	wind._process(wind._seconds)
	assert_false(wind.is_queued_for_deletion(), "ainda balança")
	wind._process(BlastWind.CALM_SECONDS + 0.1)
	assert_true(wind.is_queued_for_deletion())
