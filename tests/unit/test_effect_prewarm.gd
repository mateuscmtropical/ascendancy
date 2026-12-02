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
