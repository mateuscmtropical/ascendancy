extends GutTest
## A luz e a névoa de dentro da armadura viva: nada enquanto é estátua, clarão ao acordar, mais
## forte no golpe, e some quando ela volta ao posto ou cai.

const SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const STEP: float = 0.05


func test_a_sleeping_armor_has_no_soul_at_all() -> void:
	assert_null(_statue()._soul)


func test_waking_flashes_and_settles_into_a_steady_blue_light() -> void:
	var model: LivingArmorModel = _statue()
	var brightest: float = 0.0
	var soul: ArmorSoul

	model._rouse(true)
	soul = model._soul

	for index in 60:
		soul._process(STEP)
		brightest = maxf(brightest, soul._light.light_energy)

	assert_gt(brightest, ArmorSoul.LIGHT.y * 1.8, "clarão")
	assert_almost_eq(soul._light.light_energy, ArmorSoul.LIGHT.y, 0.05)
	# Fria, mas não azul pura: ela apagava a cor do pano das armaduras.
	assert_gt(soul._light.light_color.b, soul._light.light_color.r * 2.0)
	assert_false(soul._light.shadow_enabled)
	assert_true(soul._breath.all(func(mist: CPUParticles3D) -> bool: return mist.emitting))


func test_a_blow_raises_the_light() -> void:
	var model: LivingArmorModel = _statue()

	model._rouse(true)
	model._soul.is_striking = func() -> bool: return true
	_run(model._soul)

	assert_almost_eq(model._soul._light.light_energy, ArmorSoul.LIGHT.z, 0.05)
	assert_eq(model._soul.fervor(), 1.0)


func test_back_at_its_post_the_light_dies_and_the_soul_stops_working() -> void:
	var model: LivingArmorModel = _statue()

	model._rouse(true)
	_run(model._soul)
	model._rouse(false)
	_run(model._soul)

	assert_false(model._soul._light.visible)
	assert_false(model._soul._halo.visible)
	assert_false(model._soul.is_processing())
	assert_false(model._soul._breath.any(func(mist: CPUParticles3D) -> bool: return mist.emitting))


func test_death_lets_it_out_upwards_and_puts_it_out() -> void:
	var model: LivingArmorModel = _statue()

	model._rouse(true)
	_run(model._soul)
	model._soul.leave()

	assert_eq(model._soul._burst.direction, Vector3.UP)
	assert_true(model._soul._burst.emitting)
	_run(model._soul)
	assert_false(model._soul._light.visible)


## Os olhos saíam brancos: a cor clara do arquivo, acesa, estourava os três canais.
func test_the_eyes_stay_blue_even_in_the_middle_of_a_blow() -> void:
	var hot: Color = LivingArmorModel.EYES_COLOR * LivingArmorModel.EYES_FERVOR

	assert_eq(_statue()._eyes.emission, LivingArmorModel.EYES_COLOR)
	assert_lt(hot.r, 0.3)
	assert_gt(hot.b, hot.g * 4.0)


func _statue() -> LivingArmorModel:
	var model: LivingArmorModel = autofree(SCENE.instantiate())

	model.is_statue = true
	model.role = ArmorTactics.WARRIOR
	add_child(model)

	return model


func _run(soul: ArmorSoul) -> void:
	for index in 80:
		soul._process(STEP)
