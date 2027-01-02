extends GutTest
## O ar em volta da câmera já nasce com a hora certa: de dia não sobra vaga-lume do começo do jogo
## (um deles, a 8 vezes o brilho, era o clarão branco atrás da banca do mercador).

const NOON: float = 0.25
const MIDNIGHT: float = 0.75

var _camera: Camera3D


func test_by_day_there_is_pollen_and_no_firefly_from_the_first_frame() -> void:
	var air: AirMotes = _air_at(NOON)

	assert_false(air._fireflies.visible)
	assert_true(air._pollen.visible)


func test_by_night_the_fireflies_come_and_the_pollen_goes() -> void:
	var air: AirMotes = _air_at(MIDNIGHT)

	assert_true(air._fireflies.visible)
	assert_false(air._pollen.visible)


## O dono viu vaga-lumes na fortaleza (02/01).
func test_in_an_enclosed_place_there_is_none_at_once() -> void:
	var air: AirMotes = _air_at(MIDNIGHT)
	var gloom: GloomZone = GloomZone.new()
	var crypt: SunlessZone = SunlessZone.new()

	_see_from(Vector3.ZERO)
	gloom.box = AABB(Vector3(40.0, -5.0, -5.0), Vector3.ONE * 10.0)
	crypt.box = AABB(Vector3(80.0, -5.0, -5.0), Vector3.ONE * 10.0)
	add_child_autofree(gloom)
	add_child_autofree(crypt)

	for spot: Vector3 in [Vector3(45.0, 0.0, 0.0), Vector3(85.0, 0.0, 0.0)]:
		_camera.global_position = spot
		air._process(0.016)
		assert_false(air._fireflies.visible, "inside %s" % spot)

		_camera.global_position = Vector3.ZERO
		_let_pass(air)
		assert_true(air._fireflies.visible, "and back outside")
		assert_almost_eq(air._fireflies.transparency, 0.0, 0.001)


func test_by_day_the_pollen_stays_outside_too() -> void:
	var air: AirMotes = _air_at(NOON)
	var gloom: GloomZone = GloomZone.new()

	_see_from(Vector3.ZERO)
	gloom.box = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	add_child_autofree(gloom)
	air._process(0.016)

	assert_false(air._pollen.visible)


func test_under_any_roof_they_fade_and_outside_they_come_back() -> void:
	var air: AirMotes = _air_at(MIDNIGHT)
	var roof: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(8.0, 0.2, 8.0)
	roof.add_child(shape)
	roof.position = Vector3(0.0, 4.0, 0.0)
	add_child_autofree(roof)
	_see_from(Vector3.UP)
	await wait_physics_frames(2)

	_let_pass(air)
	assert_false(air._fireflies.visible, "under the roof")

	_camera.global_position = Vector3(20.0, 1.0, 0.0)
	_let_pass(air)
	assert_true(air._fireflies.visible, "in the open")


func _see_from(spot: Vector3) -> void:
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.global_position = spot
	_camera.make_current()


## Um segundo de jogo.
func _let_pass(air: AirMotes) -> void:
	for _step in 60:
		air._process(1.0 / 60.0)


func _air_at(time: float) -> AirMotes:
	var clock: DayNightCycle = autofree(DayNightCycle.new())
	var air: AirMotes = AirMotes.new()

	clock.start_time_of_day = time
	air.day_night = clock
	add_child_autofree(air)

	return air
