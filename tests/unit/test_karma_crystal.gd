extends GutTest
## O cristal do carma: verde de paz, vermelho com RED_KILLS mortes, preto com muitas; quem mata o
## jogador ganha a morte; todo bicho tem um, os bandidos já nascem vermelhos.

## O braço da câmera atrás do herói (player.tscn).
const CAMERA_ARM: float = 4.2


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


## O dono, 24/12: "Os mobs hostis o cristal em cima da cabeça deles tem que ficar vermelho".
func test_every_hostile_creature_wears_a_red_one_and_the_herd_a_green_one() -> void:
	for species: Creature.Species in Creature.Species.values():
		var crystal: KarmaCrystal = KarmaCrystal.of(_body(species))
		var expected: Color = (
			KarmaCrystal.PEACEFUL_COLOR if CreatureHerd.has(species) else KarmaCrystal.KILLER_COLOR
		)

		assert_eq(
			crystal.get_instance_shader_parameter(&"crystal_color"),
			expected,
			Creature.Species.find_key(species)
		)
		assert_gt(crystal.position.y, 0.3, "above the head")


func test_every_boss_wears_a_red_one() -> void:
	for boss_id in BossCatalog.BOSSES:
		var boss: Boss = add_child_autofree(Boss.new(boss_id))

		assert_eq(
			KarmaCrystal.of(boss).get_instance_shader_parameter(&"crystal_color"),
			KarmaCrystal.KILLER_COLOR,
			boss_id
		)


func test_a_hostile_one_stays_red_after_many_kills() -> void:
	var crystal: KarmaCrystal = KarmaCrystal.of(_body(Creature.Species.WOLF))

	for kill in KarmaCrystal.BLACK_KILLS:
		crystal.add_kill()

	assert_eq(crystal.color(), KarmaCrystal.KILLER_COLOR)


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


## Na luta dos juramentos, com o herói encostado na parede, ele era um triângulo verde na tela.
func test_up_close_it_shrinks_away_and_at_the_arm_of_the_camera_it_is_whole() -> void:
	for shader: Shader in [KarmaCrystal.SHADER, KarmaCrystal.OUTLINE_SHADER]:
		var gone_at: float = _default_of(shader, "gone_at")
		var whole_at: float = _default_of(shader, "whole_at")

		assert_gt(gone_at, KarmaCrystal.BOTTOM_TIP * 4.0, shader.resource_path)
		assert_between(whole_at, gone_at + 0.5, CAMERA_ARM - 1.0, shader.resource_path)
		assert_string_contains(shader.code, "VERTEX *= smoothstep(gone_at, whole_at,")


func _default_of(shader: Shader, parameter: String) -> float:
	var found: RegEx = RegEx.create_from_string("uniform float %s = ([0-9.]+);" % parameter)

	return found.search(shader.code).get_string(1).to_float()
