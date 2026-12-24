extends GutTest
## O ar em volta da câmera já nasce com a hora certa: de dia não sobra vaga-lume do começo do jogo
## (um deles, a 8 vezes o brilho, era o clarão branco atrás da banca do mercador).

const NOON: float = 0.25
const MIDNIGHT: float = 0.75


func test_by_day_there_is_pollen_and_no_firefly_from_the_first_frame() -> void:
	var air: AirMotes = _air_at(NOON)

	assert_false(air._fireflies.visible)
	assert_true(air._pollen.visible)


func test_by_night_the_fireflies_come_and_the_pollen_goes() -> void:
	var air: AirMotes = _air_at(MIDNIGHT)

	assert_true(air._fireflies.visible)
	assert_false(air._pollen.visible)


func _air_at(time: float) -> AirMotes:
	var clock: DayNightCycle = autofree(DayNightCycle.new())
	var air: AirMotes = AirMotes.new()

	clock.start_time_of_day = time
	air.day_night = clock
	add_child_autofree(air)

	return air
