extends GutTest
## Bandido (docs/combate_bandidos.md): o broquel segura o golpe de frente, mas não pelas costas nem
## na abertura depois do corte; o corpo é um morador com espada curta e broquel nas mãos e os
## clipes que o CreatureBody toca; os acampamentos ficam na faixa deles, com três cada.

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60
const ENERGY: float = 40.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_the_buckler_holds_a_blow_from_the_front_but_not_from_behind() -> void:
	var front: Creature = _spawn(Vector3(30.0, 0.0, 0.0))
	var back: Creature = _spawn(Vector3(40.0, 0.0, 0.0))
	var full: float = CreatureStats.HEALTH_BY_SPECIES[Creature.Species.BANDIT]

	front.take_world_impact(_blow_toward(front, -front.global_basis.z), _prey)
	back.take_world_impact(_blow_toward(back, back.global_basis.z), _prey)

	assert_almost_eq(
		full - front.vitals.value(Vitals.Pool.HEALTH),
		ENERGY * CreatureBlows.GUARD_SHARE_BY_SPECIES[Creature.Species.BANDIT],
		0.5,
		"de frente passa só a parte do broquel"
	)
	assert_almost_eq(
		full - back.vitals.value(Vitals.Pool.HEALTH), ENERGY, 0.5, "pelas costas entra inteiro"
	)


func test_the_buckler_does_not_hold_a_spell() -> void:
	var bandit: Creature = _spawn(Vector3(60.0, 0.0, 0.0))
	var spell: Impact = _blow_toward(bandit, -bandit.global_basis.z)

	spell.energy = CleaveSpell.MIN_ENERGY

	assert_false(CreatureBlows.is_guarded(bandit, spell), "magia passa por cima do broquel")
	assert_true(CreatureBlows.is_guarded(bandit, _blow_toward(bandit, -bandit.global_basis.z)))


func test_his_heavy_blow_has_its_own_pose_and_lands_when_the_warning_ends() -> void:
	var bandit: Creature = _spawn(Vector3(50.0, 0.0, 0.0))
	var player: AnimationPlayer = bandit._body._animation_player
	var light: float = CreatureStats.WINDUP_BY_SPECIES[Creature.Species.BANDIT]

	bandit._body.wind_up(light)
	assert_eq(player.current_animation, String(CreatureBody.ATTACK_CLIP))

	bandit._body.wind_up(0.8, light / 0.8, true)
	assert_eq(player.current_animation, String(CreatureBody.HEAVY_CLIP))
	assert_almost_eq(player.get_playing_speed() * 0.8, CreatureBody.HEAVY_CLIP_HIT_SECONDS, 0.001)


func test_after_his_cut_the_bandit_is_open_from_the_front() -> void:
	var bandit: Creature = _spawn(Vector3(1.5, 0.0, 0.0))
	var full: float = CreatureStats.HEALTH_BY_SPECIES[Creature.Species.BANDIT]

	bandit.alert()
	_step_until_recovering(bandit)

	assert_true(bandit.is_recovering(), "cortou e ficou parado")

	bandit.take_world_impact(_blow_toward(bandit, -bandit.global_basis.z), _prey)

	assert_almost_eq(
		full - bandit.vitals.value(Vitals.Pool.HEALTH), ENERGY, 0.5, "a abertura deixa entrar"
	)


func test_the_bandit_wears_the_starting_sword_and_buckler_and_has_his_clips() -> void:
	var bandit: Creature = _spawn(Vector3(50.0, 0.0, 0.0))
	var model: BanditModel = bandit.find_child("BanditModel", true, false)
	var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var held: Array[Node] = model.find_children("*", "BoneAttachment3D", true, false)
	var bones: Array[StringName] = []

	for attachment: BoneAttachment3D in held:
		bones.append(attachment.bone_name)

	assert_eq(bones.size(), 2, "espada e broquel")
	assert_has(bones, WeaponHands.MAIN_BONE)
	assert_has(bones, WeaponHands.OFF_BONE)

	for clip in BanditModel.CLIP_SOURCES:
		assert_true(player.has_animation(clip), "clipe %s" % clip)


func test_the_bandit_runs_in_to_cut_and_backs_off_with_his_buckler_up() -> void:
	var bandit: Creature = _spawn(Vector3(8.0, 0.0, 0.0))
	var player: AnimationPlayer = bandit.find_child("AnimationPlayer", true, false)
	var clips: Array[String] = []

	bandit.alert()

	# Ele escolhe ao acaso quando corta: às vezes só no fim dos 8 s, sem tempo de recuar.
	for tick in STEPS_PER_SECOND * 24:
		bandit._physics_process(1.0 / STEPS_PER_SECOND)
		player.advance(1.0 / STEPS_PER_SECOND)

		if clips.is_empty() or clips[-1] != player.current_animation:
			clips.append(player.current_animation)

		if clips.any(_is_blow) and clips.rfind("Guard_Run") > clips.find_custom(_is_blow):
			break

	assert_has(clips, "Run", "fecha no jogador correndo, de espada na mão")
	assert_true(clips.any(_is_blow), "golpeia: %s" % [clips])
	assert_gt(
		clips.rfind("Guard_Run"), clips.find_custom(_is_blow), "depois dos cortes, recua em guarda"
	)


func test_bandit_camps_wake_with_three_bandits_each() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var camps: Array[CreatureRings.Site] = []

	rings.clearing = WildsClearing.hub_default()
	rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	rings.prey = _prey
	rings.place_sites(7)
	add_child_autofree(rings)
	camps.assign(rings.ring_sites().filter(_is_bandit_site))

	assert_eq(camps.size(), CreatureRings.SITES_BY_SPECIES[Creature.Species.BANDIT])

	_prey.global_position = camps[0].spot
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)

	assert_eq(camps[0].members.size(), 3, "acampamento de três")


func _is_bandit_site(site: CreatureRings.Site) -> bool:
	return site.species == Creature.Species.BANDIT


func _spawn(spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.BANDIT
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _step_until_recovering(creature: Creature) -> void:
	for tick in STEPS_PER_SECOND * 5:
		if creature.is_recovering():
			return

		creature._physics_process(1.0 / STEPS_PER_SECOND)


func _blow_toward(creature: Creature, direction: Vector3) -> Impact:
	var height: float = CreatureStats.BODY_BY_SPECIES[creature.species].y
	var center: Vector3 = creature.global_position + Vector3.UP * height * 0.5

	return Impact.new(center, direction, 1.0, ENERGY)


## Um clipe de golpe: o da espécie ou um do repertório (ArtBody).
func _is_blow(clip: String) -> bool:
	return clip.begins_with("Attack") or clip.begins_with("arts/")
