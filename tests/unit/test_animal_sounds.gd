extends GutTest

const FARM_SOUND_COUNT: int = 3


func test_the_mula_has_hooves_for_every_kind_of_ground() -> void:
	for kind: int in GroundSurface.Kind.values():
		assert_not_null(MulaSounds.HOOVES_BY_SURFACE.get(kind), "sem casco para o piso %d" % kind)


func test_every_farm_animal_has_a_call() -> void:
	var sounds: Array = CreatureHerd.SOUNDS_BY_SPECIES.values()

	assert_eq(sounds.size(), FARM_SOUND_COUNT)

	for entry: Array in sounds:
		assert_true(entry[0] is AudioStream, "chamado do bicho")
