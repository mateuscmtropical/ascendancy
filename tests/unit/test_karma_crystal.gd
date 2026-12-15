extends GutTest
## O cristal do carma: verde de paz, vermelho com RED_KILLS mortes, preto com muitas; quem mata o
## jogador ganha a morte; todo bicho tem um, os bandidos já nascem vermelhos.


func test_the_colour_goes_from_green_to_red_to_black() -> void:
	var peaceful: Color = KarmaCrystal.color_for(0)
	var killer: Color = KarmaCrystal.color_for(KarmaCrystal.RED_KILLS)
	var mass_killer: Color = KarmaCrystal.color_for(KarmaCrystal.BLACK_KILLS * 3)

	assert_gt(peaceful.g, peaceful.r * 2.0, "green without kills")
	assert_gt(killer.r, killer.g * 4.0, "red at RED_KILLS")
	assert_lt(mass_killer.get_luminance(), 0.05, "black with very many")
	assert_gt(KarmaCrystal.color_for(2).r, peaceful.r, "each kill reddens")


func test_whoever_kills_gets_the_kill() -> void:
	var killer: Node3D = Node3D.new()
	var crystal: KarmaCrystal = KarmaCrystal.attach(killer, 2.0)

	add_child_autofree(killer)
	KarmaCrystal.credit_kill(killer)
	KarmaCrystal.credit_kill(null)

	assert_eq(crystal.kills, 1)
	assert_eq(KarmaCrystal.of(killer), crystal)


func test_every_creature_wears_one_and_bandits_start_red() -> void:
	var boar: CreatureBody = _body(Creature.Species.BOAR)
	var bandit: CreatureBody = _body(Creature.Species.BANDIT)

	assert_eq(KarmaCrystal.of(boar).kills, 0)
	assert_eq(KarmaCrystal.of(bandit).kills, CreatureBody.BANDIT_KILLS)
	assert_gt(KarmaCrystal.of(boar).position.y, 0.3, "above the head")


func test_the_locked_target_keeps_its_crystal_as_it_was() -> void:
	# O dono, 13/12: só o ponto branco da trava (LockDot) diz qual bicho está travado.
	var boar: CreatureBody = _body(Creature.Species.BOAR)
	var crystal: KarmaCrystal = KarmaCrystal.of(boar)

	boar.mark(true)
	assert_ne(crystal.get_instance_shader_parameter(&"marked"), 1.0)


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)

	return body
