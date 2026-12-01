extends GutTest
## Pilha de círculos da explosão vista da câmera de trás do ombro: o círculo do céu enquadrado,
## largo e acendendo com a carga; os do chão à vista em volta do alvo.

const SHOULDER_PITCH_DEGREES: float = -8.0
const ASPECT: float = 16.0 / 9.0
const TOP_THIRD: float = 1.0 / 3.0


func test_only_the_sky_circle_lights_up_with_the_charge() -> void:
	var sky: int = MagicCircleStack.SKY_CIRCLE

	assert_eq(MagicCircleStack.beacon_for(0.0, sky), 0.0)
	assert_lt(MagicCircleStack.beacon_for(0.5, sky), 0.5, "slow at first")
	assert_eq(MagicCircleStack.beacon_for(1.0, sky), 1.0, "brightest at the full charge")
	assert_eq(MagicCircleStack.beacon_for(1.0, 0), 0.0, "the ground circle stays as it was")


func test_the_sky_circle_is_the_widest() -> void:
	var sky_size: float = MagicCircleStack.LAYOUT[MagicCircleStack.SKY_CIRCLE].y

	for placement in MagicCircleStack.LAYOUT:
		assert_lte(placement.y, sky_size)


## Carga cheia, alvo na distância cheia, câmera olhando reto: o círculo do céu inteiro no terço de
## cima da tela e com ~40% da largura dela, como um disco no céu acima do alvo.
func test_the_sky_circle_fills_the_top_third_of_the_shoulder_view() -> void:
	var scale: float = _full_charge_scale()
	var sky: Vector3 = MagicCircleStack.LAYOUT[MagicCircleStack.SKY_CIRCLE]
	var height: float = sky.x * scale
	var radius: float = sky.y * scale
	var distance: float = _camera_distance()

	assert_between(_screen_height(height, distance - radius), TOP_THIRD, 1.0, "near rim on screen")
	assert_between(_screen_height(height, distance + radius), TOP_THIRD, 1.0, "far rim up high")
	assert_between(radius / (distance * _half_width_slope()), 0.35, 0.45, "as wide as a disc")


func test_the_crown_and_the_ground_circles_stay_on_screen() -> void:
	var scale: float = _full_charge_scale()
	var crown: Vector3 = MagicCircleStack.LAYOUT[MagicCircleStack.LAYOUT.size() - 1]
	var ground: Vector3 = MagicCircleStack.LAYOUT[0]
	var distance: float = _camera_distance()

	assert_lt(_screen_height(crown.x * scale, distance - crown.y * scale), 1.0, "crown inside")
	assert_between(
		_screen_height(0.0, distance - ground.y * scale), -1.0, TOP_THIRD, "ground circle low"
	)


func _full_charge_scale() -> float:
	var effect: ExplosionEffect = (
		preload("res://features/destruction/explosion_effect.tscn").instantiate()
	)
	var scale: float = effect.charge_radius

	effect.free()

	return scale


func _camera_distance() -> float:
	return ExplosionSpell.FULL_CAST_DISTANCE + PlayerCamera.ARM_LENGTH


func _eye_height() -> float:
	var pitch: float = deg_to_rad(SHOULDER_PITCH_DEGREES)

	return PlayerCamera.PIVOT_HEIGHT - PlayerCamera.ARM_LENGTH * sin(pitch)


func _half_height_slope() -> float:
	var camera: Camera3D = preload("res://features/player/player.tscn").instantiate().find_child(
		"Camera3D"
	)
	var fov: float = camera.fov

	camera.owner.free()

	return tan(deg_to_rad(fov) / 2.0)


func _half_width_slope() -> float:
	return _half_height_slope() * ASPECT


## Altura na tela (-1 embaixo, 1 em cima) de um ponto a height metros do chão e distance metros à
## frente da câmera.
func _screen_height(height: float, distance: float) -> float:
	var angle: float = atan2(height - _eye_height(), distance)
	var view_angle: float = angle - deg_to_rad(SHOULDER_PITCH_DEGREES)

	return tan(view_angle) / _half_height_slope()
