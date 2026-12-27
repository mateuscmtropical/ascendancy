extends GutTest
## A armadura viva da masmorra do cavaleiro (boss_2): fica parada como estátua, sem andar nem se
## virar, até o herói chegar perto; o broquel segura o golpe leve de frente; golpe leve não a faz
## tremer, mas três seguidos quebram a postura. Tem saque, voz e nome como os outros bichos.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const STATUE_SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
## O peso de cada casca, em triângulos de perto (de longe valem os níveis da malha).
const MOST_TRIANGLES: int = 17000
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


## Achado da revisão: a lâmina passava aos 0,45 s e o dano só saía no fim do aviso, aos 0,6 s.
func test_the_common_cut_plays_at_the_pace_of_its_warning() -> void:
	var armor: Creature = _spawn(Vector3(2.0, 0.0, 0.0))
	var model: LivingArmorModel

	await wait_physics_frames(2)
	model = armor._body._model as LivingArmorModel
	armor.alert()
	await wait_process_frames(2)
	armor._body.wind_up(CreatureStats.WINDUP_BY_SPECIES[ARMOR])

	assert_eq(model._animation_player.current_animation, "Attack")
	assert_almost_eq(
		model._animation_player.get_playing_speed() * CreatureStats.WINDUP_BY_SPECIES[ARMOR],
		CreatureStats.WINDUP_BY_SPECIES[Creature.Species.BANDIT],
		0.001,
		"the blade lands as the warning ends"
	)


## Achado da revisão: com passeio 0, qualquer passo virava corrida, e rodeando os pés patinavam.
func test_its_steps_match_the_ground_circling_and_hunting() -> void:
	var armor: Creature = _spawn(Vector3(30.0, 0.0, 0.0))
	var walk: float = CreatureStats.SPEED_BY_SPECIES[ARMOR].x
	var circling: float = CreatureStats.circle_speed(ARMOR)
	var hunting: float = CreatureStats.SPEED_BY_SPECIES[ARMOR].y

	await wait_physics_frames(2)
	assert_eq(_gait(armor, circling, walk, true), &"Guard_Walk")
	assert_eq(_gait(armor, hunting, walk, false), &"Run")
	assert_true(_is_planted(armor, &"Guard_Walk", circling), "circling")
	assert_true(_is_planted(armor, &"Run", hunting), "hunting")


## Achado da revisão: quem desistia da caça parava a até 2 m do lugar, virado errado e aceso.
func test_giving_up_it_goes_back_to_its_very_spot_and_freezes_again() -> void:
	var armor: Creature = _spawn(Vector3(5.0, 0.0, 0.0), 1.2)
	var home: Vector3 = armor.global_position
	var model: LivingArmorModel

	await wait_physics_frames(2)
	model = armor._body._model as LivingArmorModel

	# O golpe com que ela abre é sorteado, e uns quase não andam.
	for tick in 5:
		_step(armor, 1.0)

		if armor.global_position.distance_to(home) > 0.3:
			break

	await wait_process_frames(2)
	assert_true(model.is_awake())
	assert_gt(armor.global_position.distance_to(home), 0.3, "it came for the hero")

	_prey.global_position = Vector3(500.0, 0.0, 0.0)
	armor.global_position = home + Vector3(0.0, 0.0, 6.0)
	armor._mood = Creature.Mood.GO_HOME
	_step(armor, 6.0)
	await wait_seconds(LivingArmorModel.WAKE_SECONDS + 0.1)

	assert_eq(armor.mood(), Creature.Mood.WANDER)
	assert_almost_eq(armor.global_position, home, Vector3.ONE * 0.01)
	assert_almost_eq(angle_difference(armor.rotation.y, 1.2), 0.0, 0.001, "facing as it was born")
	assert_false(model.is_awake())
	assert_false(model._animation_player.active, "a statue again")
	assert_almost_eq(model._eyes.emission_energy_multiplier, 0.0, 0.01, "eyes out")


## Achado da revisão: dormindo ela já era alvo da trava de mira, a 25 m, e entregava a surpresa.
func test_asleep_it_is_no_target_for_the_lock() -> void:
	var armor: Creature = _spawn(Vector3(30.0, 0.0, 0.0))

	await wait_process_frames(2)
	assert_false(armor._body.is_in_group(TargetLock.GROUP), "asleep")

	armor.alert()
	await wait_process_frames(2)
	assert_true(armor._body.is_in_group(TargetLock.GROUP), "awake")

	armor.vitals.take_damage(99999.0)
	await wait_process_frames(2)
	assert_false(armor._body.is_in_group(TargetLock.GROUP), "dead")


## Achado da revisão: giro e tamanho sorteados punham a armadura do nicho de cara para a parede.
func test_a_pen_sets_the_way_each_one_faces_and_they_are_all_one_size() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var pen: CreaturePen = autofree(CreaturePen.new())
	var born: Array

	pen.species = ARMOR
	pen.area = Rect2(-5.0, -5.0, 10.0, 10.0)
	pen.spots = PackedVector2Array([Vector2(-3.0, 0.0), Vector2(0.0, 0.0), Vector2(3.0, 0.0)])
	pen.facings = PackedFloat32Array([90.0, 180.0, -90.0])
	add_child_autofree(rings)
	rings.set_process(false)
	born = range(3).map(
		func(index: int) -> Creature: return rings._spawn_one(rings._site_of_pen(pen), index)
	)

	for index in 3:
		var turned: float = angle_difference(born[index].rotation.y, deg_to_rad(pen.facings[index]))

		assert_almost_eq(turned, 0.0, 0.001)
		assert_eq(born[index].size, 1.0)


## São dezenas na masmorra e mais as de enfeite: cada casca tem um teto de triângulos.
func test_every_shell_is_light_worn_and_black_inside() -> void:
	for role: String in LivingArmorModel.SCENE_BY_ROLE:
		var statue: LivingArmorModel = add_child_autofree(LivingArmorModel.of_role(role))
		var shell: MeshInstance3D = _shell_of(statue)
		var looks: Dictionary[String, StandardMaterial3D] = {}

		for surface in shell.mesh.get_surface_count():
			var look: StandardMaterial3D = shell.mesh.surface_get_material(surface)

			looks[look.resource_name] = look

		@warning_ignore("integer_division")
		assert_between(shell.mesh.get_faces().size() / 3, 1000, MOST_TRIANGLES, role)
		assert_true(looks["M_ArmorPlate"].vertex_color_use_as_albedo, role + ": the rust shows")
		assert_not_null(looks["M_ArmorPlate"].normal_texture, role + ": and the dents")
		assert_true(looks["M_ArmorCloth"].vertex_color_use_as_albedo, role + ": the cloth fades")
		assert_eq(
			looks["M_ArmorVoid"].shading_mode,
			BaseMaterial3D.SHADING_MODE_UNSHADED,
			role + ": black in any light"
		)


## Pedido do dono (27/12): cada classe com o seu desenho. E todas na mesma escala: medida pela
## malha inteira, a mitra encolhia o mago.
func test_every_class_wears_its_own_body_at_the_same_scale() -> void:
	var bodies: Dictionary[Mesh, String] = {}
	var scales: Array[float] = []

	for role: String in LivingArmorModel.SCENE_BY_ROLE:
		var armor: Creature = Creature.new()

		armor.species = ARMOR
		armor.tactics = ArmorTactics.of_role(role)
		add_child_autofree(armor)
		bodies[_shell_of(armor._body._model as LivingArmorModel).mesh] = role
		scales.append(armor._body._model_scale)
		assert_true(
			CreatureStride.CLIP_SPEED_BY_MODEL.has(armor._body._model_name), role + ": feet planted"
		)

	assert_eq(bodies.size(), LivingArmorModel.SCENE_BY_ROLE.size())
	assert_almost_eq(scales.max() as float, scales.min() as float, 0.001)


func test_the_warriors_helm_is_the_height_the_rest_are_measured_by() -> void:
	var warrior: LivingArmorModel = autofree(LivingArmorModel.of_role(ArmorTactics.WARRIOR))
	var shell: MeshInstance3D = _shell_of(warrior)

	assert_almost_eq(shell.get_aabb().end.y, LivingArmorModel.HELM_TOP, 0.06)


func _shell_of(model: LivingArmorModel) -> MeshInstance3D:
	return (
		model
		. find_children("*", "MeshInstance3D", true, false)
		. filter(func(mesh: MeshInstance3D) -> bool: return mesh.skin != null)
		. front()
	)


## Achado em 22/12: o Godot tira o "_Loop" do nome ao importar, e as poses pedidas com ele não
## existiam: a armadura "sentada" ficava em pé, na guarda.
func test_every_rest_pose_is_a_clip_that_exists_and_is_held() -> void:
	for pose in LivingArmorModel.REST_CLIPS:
		var clip: Array = LivingArmorModel.REST_CLIPS[pose]
		var statue: LivingArmorModel = STATUE_SCENE.instantiate()

		assert_true((clip[0] as AnimationLibrary).has_animation(clip[1]), pose)
		statue.rest_pose = pose
		add_child_autofree(statue)
		assert_eq(statue._animation_player.current_animation, "Rest", pose)


func test_a_wild_pack_of_them_has_a_size() -> void:
	assert_true(CreatureRings.GROUP_BY_SPECIES.has(ARMOR))


func _gait(armor: Creature, speed: float, walk: float, is_wary: bool) -> StringName:
	return CreatureBodyTables.gait_clip(armor._body._animation_player, speed, walk, is_wary)


## O clipe toca na razão exata entre o chão e o passo dele, sem bater nos limites (patinar).
func _is_planted(armor: Creature, clip: StringName, speed: float) -> bool:
	var pace: float = CreatureStride.playback_speed(
		armor._body._model_name, clip, speed, armor._body._model_scale
	)

	return pace > CreatureStride.SCALE_RANGE.x and pace < CreatureStride.SCALE_RANGE.y


func _spawn(spot: Vector3, yaw: float = 0.0) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.rotation.y = yaw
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
