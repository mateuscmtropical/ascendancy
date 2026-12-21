extends GutTest
## A armadura viva da masmorra do cavaleiro (boss_2): fica parada como estátua, sem andar nem se
## virar, até o herói chegar perto; o broquel segura o golpe leve de frente; golpe leve não a faz
## tremer, mas três seguidos quebram a postura. Tem saque, voz e nome como os outros bichos.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const STATUE_SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_far_from_the_hero_it_stands_like_a_statue() -> void:
	var armor: Creature = _spawn(Vector3(30.0, 0.0, 0.0))
	var start: Vector3 = armor.global_position

	armor.rotation.y = 1.2
	await wait_physics_frames(2)
	_step(armor, 8.0)

	assert_eq(armor.mood(), Creature.Mood.WANDER)
	assert_almost_eq(armor.global_position, start, Vector3.ONE * 0.001, "it does not stroll")
	assert_almost_eq(armor.rotation.y, 1.2, 0.001, "and does not turn")


func test_it_wakes_only_when_the_hero_comes_close() -> void:
	var near: Creature = _spawn(Vector3(CreatureStats.AGGRO_BY_SPECIES[ARMOR] - 1.0, 0.0, 0.0))
	var far: Creature = _spawn(Vector3(0.0, 0.0, CreatureStats.AGGRO_BY_SPECIES[ARMOR] + 2.0))

	await wait_physics_frames(2)
	_step(near, 0.1)
	_step(far, 1.0)

	assert_eq(near.mood(), Creature.Mood.NOTICE)
	assert_eq(far.mood(), Creature.Mood.WANDER)


func test_the_buckler_holds_a_light_blow_from_the_front_only() -> void:
	var armor: Creature = _spawn(Vector3(3.0, 0.0, 0.0))

	await wait_physics_frames(2)

	assert_true(CreatureBlows.is_guarded(armor, _blow(armor, -armor.global_basis.z, 40.0)))
	assert_false(CreatureBlows.is_guarded(armor, _blow(armor, armor.global_basis.z, 40.0)))
	assert_false(
		CreatureBlows.is_guarded(armor, _blow(armor, -armor.global_basis.z, 400.0)),
		"magic goes over the buckler"
	)


func test_light_blows_do_not_shake_it_but_three_in_a_row_break_its_poise() -> void:
	var armor: Creature = _spawn(Vector3(3.0, 0.0, 0.0))

	await wait_physics_frames(2)

	for blow in CreatureBlows.HITS_TO_BREAK[ARMOR] - 1:
		armor.take_world_impact(_blow(armor, armor.global_basis.z, 20.0), _prey)
		_step(armor, 0.3)
		assert_false(armor.is_stunned(), "blow %d from behind: stands firm" % (blow + 1))

	armor.take_world_impact(_blow(armor, armor.global_basis.z, 20.0), _prey)

	assert_true(armor.is_stunned(), "the third blow in a row breaks its poise")


func test_it_has_loot_a_voice_and_a_name() -> void:
	assert_false(ItemCatalog.info(CreatureLoot.LOOT_BY_SPECIES[ARMOR]).is_empty())
	assert_true(GearRoll.SOURCE_BY_SPECIES.has(ARMOR))
	assert_eq(CreatureBodyTables.SHOWN_NAME_BY_SPECIES[ARMOR], "Living Armor")
	assert_not_null(CreatureVoice.stream_for(ARMOR, CreatureVoice.Phase.WINDUP))
	assert_not_null(CreatureVoice.stream_for(ARMOR, CreatureVoice.Phase.STRIKE))


func test_the_statue_stands_frozen_with_its_eyes_out_until_it_wakes() -> void:
	var armor: Creature = _spawn(Vector3(30.0, 0.0, 0.0))
	var model: LivingArmorModel

	await wait_physics_frames(2)
	model = armor._body._model as LivingArmorModel
	assert_not_null(model, "the hollow shell, not the capsule")

	_step(armor, 1.0)
	assert_false(model.is_awake())
	assert_false(model._animation_player.active, "frozen in its guard")
	assert_eq(model._eyes.emission_energy_multiplier, 0.0, "eyes out")

	_prey.global_position = armor.global_position + Vector3(2.0, 0.0, 0.0)
	_step(armor, 0.1)
	await wait_process_frames(2)
	assert_true(model.is_awake(), "it wakes with the creature")
	assert_true(model._animation_player.active)

	await wait_seconds(LivingArmorModel.WAKE_SECONDS + 0.1)
	assert_almost_eq(model._eyes.emission_energy_multiplier, LivingArmorModel.EYES_GLOW, 0.01)


func test_a_dungeon_statue_never_wakes() -> void:
	var statue: LivingArmorModel = autofree(STATUE_SCENE.instantiate())

	statue.is_statue = true
	add_child(statue)
	await wait_seconds(0.3)

	assert_false(statue.is_awake())
	assert_false(statue._animation_player.active)


func _spawn(spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _step(creature: Creature, seconds: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		creature._physics_process(1.0 / STEPS_PER_SECOND)


## Golpe que chega ao meio do corpo andando na direção heading.
func _blow(creature: Creature, heading: Vector3, energy: float) -> Impact:
	var center: Vector3 = creature.global_position + Vector3.UP * 0.9

	return Impact.new(center, heading, 1.0, energy)
