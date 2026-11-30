extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const GRASS_SHADER: Shader = preload("res://art/shaders/grass_blades.gdshader")


func test_the_grass_reads_a_registered_global() -> void:
	var setting: String = "shader_globals/%s" % GrassPusher.GLOBAL_NAME

	assert_true(ProjectSettings.has_setting(setting))
	assert_string_contains(GRASS_SHADER.code, "global uniform vec4 grass_pusher")


func test_a_rider_opens_a_wider_path_than_a_walker() -> void:
	var feet: Vector3 = Vector3(3.0, 1.0, -2.0)
	var walking: Vector4 = GrassPusher.pusher_value(feet, false)
	var riding: Vector4 = GrassPusher.pusher_value(feet, true)

	assert_eq(Vector3(walking.x, walking.y, walking.z), feet, "the feet go in xyz")
	assert_almost_eq(walking.w, GrassPusher.WALKING_RADIUS, 0.0001)
	assert_gt(riding.w, walking.w)


func test_the_player_pushes_the_grass_from_its_own_feet() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var pusher: GrassPusher = player.get_node("GrassPusher")

	autofree(player)

	assert_eq(pusher.player, player)
	assert_eq(pusher.position, Vector3.ZERO, "at the feet")
