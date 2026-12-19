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
	var to_rim: Vector3 = _rim.global_position.normalized()
	var sun_side: Vector2 = Vector2(to_sun.x, to_sun.z).normalized()
	var rim_side: Vector2 = Vector2(to_rim.x, to_rim.z).normalized()

	assert_almost_eq(sun_side.dot(rim_side), -1.0, 0.001, "lado oposto no horizonte")
	assert_almost_eq(
		rad_to_deg(asin(to_rim.y)), CharacterRimLight.ELEVATION_DEGREES, 0.01, "altura fixa"
	)


func test_it_lights_only_the_character_layer_and_casts_no_shadow() -> void:
	assert_eq(_rim.light_cull_mask, CharacterModel.BODY_LAYER)
	assert_false(_rim.shadow_enabled)
	assert_almost_eq(_rim.light_specular, 0.0, 0.0001)


## A neblina soma o clarão de toda luz direcional sem olhar a máscara: o horizonte acendia do lado
## oposto ao sol e piscava ao passar debaixo de um teto.
func test_it_is_no_directional_light_so_the_fog_does_not_glow() -> void:
	assert_false((_rim as Light3D) is DirectionalLight3D)


func test_it_reaches_far_characters_as_strong_as_near_ones() -> void:
	var farthest: float = CharacterRimLight.DISTANCE * 2.0
	var window: float = pow(1.0 - pow(farthest / _rim.omni_range, 4.0), 2.0)

	assert_almost_eq(_rim.omni_attenuation, 0.0, 0.0001, "sem queda com a distância")
	assert_gt(window, 0.95)


func test_it_goes_along_with_the_camera() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var before: Vector3 = _rim.global_position

	camera.position = Vector3(500.0, 0.0, 200.0)
	camera.current = true
	_rim._process(0.0)

	assert_almost_eq(_rim.global_position - before, camera.position, Vector3.ONE * 0.01)

	before = _rim.global_position
	camera.position += Vector3.RIGHT * CharacterRimLight.MOVE_STEP * 0.5
	_rim._process(0.0)

	assert_eq(_rim.global_position, before, "alguns passos não mexem nela")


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


## Sem sombra, ela atravessava o telhado: dentro da taverna e das lojas o corpo ganhava luz fria
## vinda de lugar nenhum. Debaixo de teto ela apaga; ao sair, volta.
func test_under_a_roof_it_goes_out_and_comes_back_outside() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var roof: StaticBody3D = add_child_autofree(StaticBody3D.new())
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	roof.add_child(shape)
	roof.collision_layer = Destruction.WORLD_LAYER
	roof.position = Vector3.UP * 5.0
	camera.current = true
	await wait_physics_frames(2)
	_rim._process(1.0)

	assert_false(_rim.visible, "debaixo do telhado não há recorte")

	camera.position = Vector3(50.0, 0.0, 0.0)
	_rim._process(1.0)

	assert_true(_rim.visible, "lá fora ele volta")
	assert_almost_eq(_rim.light_energy, 1.35 * CharacterRimLight.ENERGY_SHARE, 0.0001)
