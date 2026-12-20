extends GutTest
## A morte do bicho (pedido do dono): cada espécie com modelo tem duas ou três mortes diferentes,
## com movimento até o chão; cai numa delas e só depois some no efeito de antes (CreatureVanish).

const SPECIES_WITH_THREE: Array[Creature.Species] = [
	Creature.Species.BOAR,
	Creature.Species.WOLF,
	Creature.Species.SLIME,
	Creature.Species.SLIME_BRUTE,
	Creature.Species.GOBLIN,
]
## Quanto o ponto mais alto do esqueleto desce numa morte de bicho de pé ou de quatro patas.
const FALLEN_SHARE: float = 0.85
## Onde no clipe as mortes se comparam: no meio da queda (as gosmas acabam todas na mesma poça).
const MIDDLE_SHARE: float = 0.35


func test_every_modelled_species_has_several_deaths() -> void:
	for species in SPECIES_WITH_THREE:
		assert_eq(_body(species).death_clips().size(), 3, "três mortes: %d" % species)

	assert_eq(_body(Creature.Species.BANDIT).death_clips().size(), 2, "o bandido tem duas")
	assert_eq(_body(Creature.Species.GOBLIN_RAGGED).death_clips().size(), 3, "veste o goblin 2")


func test_the_deaths_of_a_species_are_different_falls() -> void:
	for species in SPECIES_WITH_THREE:
		var body: CreatureBody = _body(species)
		var player: AnimationPlayer = _player(body)
		var ends: Array[PackedVector3Array] = []

		for clip in body.death_clips():
			var skeleton: Skeleton3D = body.find_child("Skeleton3D", true, false)
			var standing: float = _top(skeleton)

			player.play(clip)
			player.seek(player.get_animation(clip).length * MIDDLE_SHARE, true)
			ends.append(_pose(skeleton))
			player.seek(player.get_animation(clip).length, true)
			assert_lt(_top(skeleton), standing * FALLEN_SHARE, "%s no chão: %d" % [clip, species])
			player.play(CreatureBody.IDLE_CLIP)
			player.seek(0.0, true)

		assert_ne(ends[0], ends[1], "A e B caem diferente: %d" % species)
		assert_ne(ends[1], ends[2], "B e C caem diferente: %d" % species)
		assert_ne(ends[0], ends[2], "A e C caem diferente: %d" % species)


func test_the_pick_chooses_the_death() -> void:
	for pick in 3:
		var body: CreatureBody = _body(Creature.Species.BOAR)

		body.die(pick, func() -> void: pass)
		assert_eq(_player(body).current_animation, String(CreatureBody.DEATH_CLIPS[pick]))


func test_a_dying_creature_falls_first_and_vanishes_after() -> void:
	var body: CreatureBody = _body(Creature.Species.WOLF)
	var calls: Array[int] = [0]
	var player: AnimationPlayer = _player(body)

	body.die(1, func() -> void: calls[0] += 1)

	assert_false(body.is_in_group(TargetLock.GROUP), "sai dos alvos da trava na hora")
	assert_false(body.is_bar_shown(), "a barra some na hora")
	assert_false(body.get_node(^"KarmaCrystal").visible, "o cristal também")
	assert_eq(player.current_animation, "Death_B")
	assert_eq(_vanishes(body), 0, "ainda não some: está caindo")

	body.follow(0.1, 0.0, 3.0, 1.0)
	assert_eq(player.current_animation, "Death_B", "andar não tira o bicho da queda")

	await wait_seconds(player.get_animation(&"Death_B").length + 0.2)

	assert_eq(_vanishes(body), 0, "caído, fica um pouco no chão")

	await wait_seconds(CreatureBody.CORPSE_SECONDS)

	assert_eq(_vanishes(body), 1, "caído, some no efeito")
	assert_eq(calls[0], 0, "o fim só vem depois do sumiço")

	await wait_seconds(CreatureVanish.HOLD_SECONDS + CreatureVanish.SPARK_SECONDS + 0.2)

	assert_eq(calls[0], 1, "avisou o fim uma vez")


## Morto pelo fogo, o bicho cai dentro da bola: a silhueta dele aparece por cima das chamas e some
## com elas. Morto de outro jeito, nada muda.
func test_a_burnt_creature_shows_over_the_flames_while_it_falls() -> void:
	var burnt: CreatureBody = _body(Creature.Species.BOAR)
	var cut: CreatureBody = _body(Creature.Species.BOAR)
	var overlay: ShaderMaterial

	# the sword's red streak still fading must not take the silhouette with it when it goes
	burnt.show_hit(false, BlowMark.new())
	burnt.die(0, func() -> void: pass, true)
	cut.die(0, func() -> void: pass)
	overlay = burnt._meshes[0].material_overlay as ShaderMaterial

	assert_not_null(overlay)
	assert_eq(overlay.shader, CreatureVanish.IN_FIRE_SHADER)
	assert_gt(overlay.render_priority, _highest_fire_priority(), "drawn after every flame")
	assert_gt(burnt._meshes[0].get_instance_shader_parameter(&"strength"), 0.5)
	assert_null(cut._meshes[0].material_overlay)

	await wait_seconds(BlowMark.SECONDS + BlowMark.flash_seconds() + 0.1)

	assert_eq(burnt._meshes[0].material_overlay, overlay)

	await wait_seconds(CreatureVanish.IN_FIRE_SECONDS + CreatureVanish.IN_FIRE_FADE_SECONDS)

	assert_null(burnt._meshes[0].material_overlay, "the body itself once the fire is smoke")


## Toda espécie tem modelo hoje: a cápsula de antes do modelo, montada à mão.
func test_a_creature_without_a_model_vanishes_at_once() -> void:
	var body: CreatureBody = CreatureBody.new()

	body._build_capsule(Creature.Species.GOBLIN_RAGGED, false)
	body._build_bar(1.0)
	body.add_to_group(TargetLock.GROUP)
	add_child_autofree(body)

	body.die(0, func() -> void: pass)

	assert_eq(_vanishes(body), 1)
	assert_false(body.is_in_group(TargetLock.GROUP))


func test_a_killed_creature_falls_before_it_is_freed() -> void:
	var creature: Creature = Creature.new()
	var died: Array[int] = [0]

	creature.species = Creature.Species.BOAR
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	add_child_autofree(creature)
	creature.died.connect(func(_who: Creature) -> void: died[0] += 1)
	creature.take_world_impact(
		Impact.new(Vector3.UP * 0.5, Vector3.FORWARD, 1.0, 100000.0),
		add_child_autofree(Node3D.new())
	)

	assert_eq(died[0], 1, "morreu na hora do golpe")
	assert_string_starts_with(_player(creature).current_animation, "Death")

	await wait_seconds(0.5)

	assert_true(is_instance_valid(creature), "o corpo fica enquanto cai")
	assert_eq(creature.find_children("*", "CreatureVanish", true, false).size(), 0)


## A maior prioridade de desenho entre os materiais da bola de fogo.
func _highest_fire_priority() -> int:
	var fireball: Node = autofree(
		(load("res://features/combat/fireball.tscn") as PackedScene).instantiate()
	)
	var highest: int = 0

	for node in fireball.find_children("*", "GeometryInstance3D", true, false):
		var particles: GPUParticles3D = node as GPUParticles3D
		var material: Material = (node as GeometryInstance3D).material_override

		if particles != null and particles.draw_pass_1 != null:
			material = particles.draw_pass_1.surface_get_material(0)

		if material != null:
			highest = maxi(highest, material.render_priority)

	return highest


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)

	return body


func _player(body: Node) -> AnimationPlayer:
	return body.find_child("AnimationPlayer", true, false) as AnimationPlayer


func _vanishes(body: CreatureBody) -> int:
	return body.find_children("*", "CreatureVanish", true, false).size()


func _pose(skeleton: Skeleton3D) -> PackedVector3Array:
	var pose: PackedVector3Array = []

	for bone in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_global_pose(bone).origin.snappedf(0.01))

	return pose


func _top(skeleton: Skeleton3D) -> float:
	var top: float = 0.0

	for bone in skeleton.get_bone_count():
		top = maxf(top, skeleton.get_bone_global_pose(bone).origin.y)

	return top
