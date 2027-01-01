extends GutTest
## Quem atira: o tiro sai da ponta da flecha, da cabeça do cajado, da boca ou da mão (ShotCharge),
## junta antes de sair, e o corpo inteiro vai com ele.

const STEP: float = 1.0 / 60.0
const AWAY: float = 8.0

var _prey: Node3D
## A boca do tiro depois de cada passo do golpe, antes de o corpo seguir.
var _muzzle: Vector3


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_each_shot_leaves_from_where_the_body_throws_it() -> void:
	for thrower: Array in _throwers():
		var creature: Creature = thrower[0]
		var called: String = thrower[2]
		var shot: Node3D = await _fire(creature, thrower[1])
		var plain: Vector3 = _chest_of(creature)

		assert_not_null(shot, called)

		if shot != null:
			var from: Vector3 = shot.get_meta(&"left_from")

			assert_almost_eq(from.distance_to(_muzzle), 0.0, 0.05, called)
			assert_gt(from.distance_to(plain), 0.12, called + ": not from the middle of the body")


func test_face_to_face_the_shot_never_starts_behind_the_hero() -> void:
	var archer: Creature = _spawn(Creature.Species.GOBLIN, "", true)

	_prey.global_position = archer.global_position + archer.global_basis.z * 0.7

	var plain: Vector3 = archer.global_position + Vector3.UP
	var move: Dictionary = archer._artist._moves[&"hop_shot"]

	assert_eq(ShotCharge.muzzle_of(archer, move, plain), plain)


func test_the_orb_grows_before_it_leaves_and_is_gone_after() -> void:
	var mage: Creature = _spawn(Creature.Species.LIVING_ARMOR, ArmorTactics.MAGE)
	var charge: ShotCharge = _charge_of(mage)

	assert_not_null(charge)
	mage._artist._begin(&"orb")
	mage._artist._pace = 1.0
	await _run(mage, 0.45)
	assert_true(charge._shown.visible)
	assert_gt(charge._shown.scale.x, 0.6)
	await _run(mage, 0.52)

	for frame in 12:
		charge._process(STEP)

	assert_false(charge._shown.visible)


func test_who_only_strikes_carries_no_charge() -> void:
	assert_null(_charge_of(_spawn(Creature.Species.GOBLIN)))
	assert_null(_charge_of(_spawn(Creature.Species.WOLF)))


## Antes, a mão andava uns 3 cm no tiro inteiro.
func test_the_armors_shoot_with_the_whole_body() -> void:
	for role: String in [ArmorTactics.ARCHER, ArmorTactics.MAGE]:
		var armor: Creature = _spawn(Creature.Species.LIVING_ARMOR, role)
		var skeleton: Skeleton3D = _skeleton_of(armor)
		var player: AnimationPlayer = armor._body._animation_player

		for move: StringName in armor._artist._moves:
			if not armor._artist._moves[move].has("shoots"):
				continue

			var hand: AABB = AABB()
			var hips: AABB = AABB()
			var bone: String = armor._artist._moves[move]["leaves"][0]
			var clip: String = "arts/" + String(armor._artist._moves[move]["clip"]).get_file()

			player.active = true
			player.play(clip)

			for frame in int(player.get_animation(clip).length / STEP):
				player.seek(frame * STEP, true)

				var at: Vector3 = _spot(skeleton, bone)
				var low: Vector3 = _spot(skeleton, "pelvis")

				hand = AABB(at, Vector3.ZERO) if frame == 0 else hand.expand(at)
				hips = AABB(low, Vector3.ZERO) if frame == 0 else hips.expand(low)

			assert_gt(hand.size.length(), 0.35, "%s %s: the hand" % [role, move])

			# O quadril de quem atira correndo é o do passo.
			if not armor._artist._moves[move].has("roams"):
				assert_gt(hips.size.length(), 0.1, "%s %s: the hips" % [role, move])


func _throwers() -> Array:
	return [
		[_spawn(Creature.Species.GOBLIN, "", true), &"shot", "goblin archer"],
		[_spawn(Creature.Species.LIVING_ARMOR, ArmorTactics.ARCHER, true), &"bolt", "armor archer"],
		[_spawn(Creature.Species.LIVING_ARMOR, ArmorTactics.MAGE), &"orb", "armor mage"],
		[_spawn(Creature.Species.LIVING_ARMOR, ArmorTactics.MAGE), &"palm_orb", "armor palm"],
		[_spawn(Creature.Species.HOARSKULL), &"volley", "hoarskull"],
		[_spawn(Creature.Species.BRINEBELL), &"spit", "brinebell"],
		[_spawn(Creature.Species.DELVEMAW), &"spew", "delvemaw"],
		[_spawn(Creature.Species.MURKCAP), &"lob", "murkcap"],
		[_spawn(Creature.Species.SLIME_BRUTE), &"glob_throw", "slime brute"],
	]


## Leva o golpe até o primeiro tiro e devolve o que saiu, com o lugar de onde saiu guardado.
func _fire(creature: Creature, move: StringName) -> Node3D:
	var before: Array = get_children()

	creature._artist._begin(move)
	creature._artist._pace = 1.0

	# Um passo por vez, e nenhum depois do tiro.
	while creature._artist._done == 0:
		await _run(creature, creature._artist._clock + STEP * 0.5)

	for one: Node in get_children():
		if one in before or not (one is CreatureArrow or one is ArmorSpells or one is BogGlob):
			continue

		var from: Vector3 = one._from if one is BogGlob else (one as Node3D).global_position

		one.set_meta(&"left_from", from)

		return one

	return null


func _run(creature: Creature, second: float) -> void:
	var player: AnimationPlayer = creature._body._animation_player
	var charge: ShotCharge = _charge_of(creature)

	if player != null:
		player.active = true
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	while creature._artist.is_busy() and creature._artist._clock < second:
		# Os ossos chegam às peças presas neles; e quem acabou de sair ainda não voou.
		await get_tree().process_frame
		creature._artist.act(STEP)
		_muzzle = ShotCharge.muzzle_of(creature, creature._artist._move, _chest_of(creature))

		if player != null:
			player.advance(STEP)

		if creature._body._model is ArtModel:
			(creature._body._model as ArtModel).pose(STEP)

		if charge != null:
			charge._process(STEP)


func _chest_of(creature: Creature) -> Vector3:
	return creature.global_position + Vector3.UP + creature.global_basis.z * 0.5


func _charge_of(creature: Creature) -> ShotCharge:
	for one: Node in creature.get_children():
		if one is ShotCharge:
			return one

	return null


func _skeleton_of(creature: Creature) -> Skeleton3D:
	return creature._body._model.find_children("*", "Skeleton3D", true, false)[0]


func _spot(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _spawn(species: Creature.Species, role: String = "", is_archer: bool = false) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.is_archer = is_archer

	if not role.is_empty():
		creature.tactics = ArmorTactics.of_role(role)

	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = Vector3(0.0, 0.0, -AWAY)
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)
	creature._mood = Creature.Mood.HUNT

	return creature


func test_brute_throws_overhead_and_keeps_his_hand_above_ground() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE)
	var rig: Skeleton3D = _skeleton_of(brute)
	var player: AnimationPlayer = brute._body._animation_player
	var arm: int = rig.find_bone(SlimeArts.GLOB_LEAVES[0])
	var palm: Vector3 = rig.get_bone_global_rest(arm).affine_inverse() * SlimeArts.GLOB_LEAVES[1]
	var lowest: float = INF
	var clip: StringName = &"arts/glob_throw"

	player.active = true
	player.play(clip, 0.0)
	for frame in ceili(player.get_animation(clip).length / STEP):
		player.seek(frame * STEP, true)
		var at: Vector3 = rig.get_bone_global_pose(arm) * palm
		lowest = minf(lowest, at.y)
		if frame == 51:
			assert_gt(at.y, 1.0, "above the shoulder before release")
		if frame == 56:
			assert_gt(at.z, 0.78, "forward on release")

	assert_gt(lowest, 0.2, "clearance throughout the follow-through")
