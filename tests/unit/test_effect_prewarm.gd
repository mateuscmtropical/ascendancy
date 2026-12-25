extends GutTest
## O aquecimento guarda o efeito: se ele sai da memória, os shaders dele saem junto e o próximo
## disparo da magia compila tudo de novo (a explosão travava ao começar a carregar).

const EXPLOSION_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")


func test_the_warmed_effect_stays_hidden_and_still() -> void:
	var host: Node3D = add_child_autofree(Node3D.new())
	var effect: Node3D = EffectPrewarm.warm(EXPLOSION_SCENE, host)

	assert_true(effect.is_visible_in_tree(), "aparece enquanto aquece")
	await wait_seconds(EffectPrewarm.SECONDS + 0.2)

	assert_true(is_instance_valid(effect), "continua na memória, com os shaders dele")

	if is_instance_valid(effect):
		assert_false(effect.is_visible_in_tree(), "não é mais desenhado")
		assert_false(effect.can_process(), "não gasta mais nada por quadro")


## O quadro depois de carregar o mundo traz os segundos da carga inteira: o tempo do aquecimento
## acabava ali, e o efeito sumia sem ter sido desenhado.
func test_a_long_first_frame_does_not_put_it_out_before_it_is_drawn() -> void:
	var host: Node3D = add_child_autofree(Node3D.new())
	var effect: Node3D = EffectPrewarm.warm(EXPLOSION_SCENE, host)

	OS.delay_msec(ceili(EffectPrewarm.SECONDS * 1000.0) + 300)
	await wait_process_frames(2)
	assert_true(effect.is_visible_in_tree())


## A primeira explosão depois de mexer no menu travava quase um segundo.
func test_a_graphics_option_warms_it_all_again_and_a_sound_one_does_not() -> void:
	var host: Node3D = add_child_autofree(Node3D.new())
	var effect: Node3D = EffectPrewarm.warm(EXPLOSION_SCENE, host)

	await wait_seconds(EffectPrewarm.SECONDS + 0.2)
	GameSettings.setting_changed.emit(GameSettings.Setting.MASTER_VOLUME)
	assert_false(effect.is_visible_in_tree(), "volume não mexe em desenho")

	GameSettings.setting_changed.emit(GameSettings.Setting.SHADOWS)
	assert_true(effect.is_visible_in_tree(), "acende de novo")
	await wait_seconds(EffectPrewarm.SECONDS + 0.2)
	assert_false(effect.is_visible_in_tree(), "e apaga sozinha")

	host.free()
	GameSettings.setting_changed.emit(GameSettings.Setting.SHADOWS)
	assert_false(is_instance_valid(effect), "sem quem aquecer, nada a fazer")


## O clarão da explosão é uma luz direcional: aquecido, acendia o mundo inteiro por meio segundo ao
## abrir a fase e a cada opção gráfica trocada.
func test_warming_never_lights_the_whole_world() -> void:
	var host: Node3D = add_child_autofree(Node3D.new())
	var effect: Node3D = EffectPrewarm.warm(EXPLOSION_SCENE, host)
	var lights: Array[Node] = effect.find_children("*", "DirectionalLight3D", true, false)

	await wait_process_frames(2)
	assert_gt(lights.size(), 0, "a explosão tem o clarão do céu")

	for light in lights:
		assert_false((light as DirectionalLight3D).is_visible_in_tree())
