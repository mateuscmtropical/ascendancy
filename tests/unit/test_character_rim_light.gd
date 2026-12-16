extends GutTest
## Luz de recorte dos personagens (CharacterRimLight): oposta ao sol, só no corpo, sem sombra.

const MORNING_SUN: Vector3 = Vector3(0.6, 0.6, 0.53)

var _sun: DirectionalLight3D
var _rim: CharacterRimLight


func before_each() -> void:
	_sun = DirectionalLight3D.new()
	_rim = CharacterRimLight.new()
	_rim.sun = _sun
	add_child_autofree(_sun)
	_sun.global_basis = Basis.looking_at(-MORNING_SUN.normalized(), Vector3.UP)
	_sun.light_energy = 1.35
	add_child_autofree(_rim)


func test_it_comes_from_the_side_away_from_the_sun_and_from_above() -> void:
	var to_sun: Vector3 = _sun.global_basis.z
	var to_rim: Vector3 = _rim.global_basis.z
	var sun_side: Vector2 = Vector2(to_sun.x, to_sun.z).normalized()
	var rim_side: Vector2 = Vector2(to_rim.x, to_rim.z).normalized()

	assert_almost_eq(sun_side.dot(rim_side), -1.0, 0.001, "lado oposto no horizonte")
	assert_almost_eq(
		rad_to_deg(asin(to_rim.y)), CharacterRimLight.ELEVATION_DEGREES, 0.01, "altura fixa"
	)


func test_it_lights_only_the_character_layer_and_casts_no_shadow() -> void:
	assert_eq(_rim.light_cull_mask, CharacterModel.BODY_LAYER)
	assert_false(_rim.shadow_enabled)
	assert_eq(_rim.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "não entra no céu")
	assert_almost_eq(_rim.light_specular, 0.0, 0.0001)


func test_it_follows_the_strength_of_the_sun() -> void:
	_sun.light_energy = 0.4
	_rim._process(0.0)

	assert_almost_eq(_rim.light_energy, 0.4 * CharacterRimLight.ENERGY_SHARE, 0.0001)


func test_it_goes_out_with_the_sun() -> void:
	_sun.visible = false
	_rim._process(0.0)

	assert_false(_rim.visible, "debaixo da terra ou no eclipse total não há recorte")

	_sun.visible = true
	_rim._process(0.0)

	assert_true(_rim.visible)


func test_a_sun_straight_overhead_still_gives_it_a_side() -> void:
	var to_rim: Vector3 = CharacterRimLight.direction_opposite(Vector3.UP)

	assert_almost_eq(to_rim.length(), 1.0, 0.0001)
	assert_gt(Vector2(to_rim.x, to_rim.z).length(), 0.5)


func test_without_a_sun_it_stays_dark() -> void:
	var lone: CharacterRimLight = CharacterRimLight.new()

	add_child_autofree(lone)

	assert_false(lone.visible)
