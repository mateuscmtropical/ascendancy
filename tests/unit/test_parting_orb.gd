extends GutTest
## O orbe que a maga solta fugindo (item 14, "enquanto correm lançar magias pra tentar nos
## atrasar"): ela não para de correr, atira de costas por cima do ombro em que o herói está, e quem
## é pego fica com os pés presos (ArcaneSnare).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP: float = 1.0 / 60.0
const PARTINGS: Array[StringName] = [ArmorTactics.PARTING_ORB, ArmorTactics.PARTING_STAFF]
## Já virada e no ritmo dela, a fuga não cai abaixo disto (m/s).
const STILL_RUNNING: float = 3.5

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_she_runs_all_through_the_cast() -> void:
	var mage: Creature = _spawn(Vector3(0.0, 0.0, 5.0), PI)
	var slowest: float = INF
	var busy_for: float = 0.0
	var cast: int = 0

	await wait_physics_frames(2)
	mage.alert()

	for step in ceili(1.6 / STEP):
		var stood: Vector3 = mage.global_position

		mage._physics_process(STEP)
		await get_tree().process_frame

		if not mage._artist.current() in PARTINGS:
			continue

		busy_for += STEP
		cast = maxi(cast, _orbs().size())
		assert_false(mage._body._is_busy, "the legs stay in the stride")

		if busy_for > 0.45:
			slowest = minf(slowest, mage.global_position.distance_to(stood) / STEP)

	assert_gt(busy_for, 0.6, "she casts as he comes near")
	assert_gt(slowest, STILL_RUNNING)
	assert_gt(cast, 0)
	assert_gt(mage.global_position.distance_to(_prey.global_position), 8.0)


func test_she_looks_over_the_shoulder_he_is_on() -> void:
	var mage: Creature = _spawn(Vector3.ZERO, 0.0)
	var skirmish: ArmorSkirmish

	await wait_physics_frames(2)
	mage.alert()
	mage._physics_process(STEP)
	skirmish = mage.tactics._skirmish

	# De costas para ele: o lado em que ele está. A esquerda de quem olha para +Z é +X.
	_prey.global_position = Vector3(1.5, 0.0, -4.0)
	skirmish.flee(mage, 1.0)
	assert_eq(skirmish.shoulder(mage), 1.0)
	_prey.global_position = Vector3(-1.5, 0.0, -4.0)
	skirmish.flee(mage, 1.0)
	assert_eq(skirmish.shoulder(mage), -1.0)

	# De frente para ele, virando para a direita dela (-X): ele passa pela esquerda.
	_prey.global_position = Vector3(0.0, 0.0, 4.0)
	skirmish.flee(mage, 1.0)
	skirmish._way_out = Vector3(-1.0, 0.0, -0.4)
	assert_eq(skirmish.shoulder(mage), 1.0)
	skirmish._way_out = Vector3(1.0, 0.0, -0.4)
	assert_eq(skirmish.shoulder(mage), -1.0)


func test_the_orb_leaves_the_hand_held_out_behind_her() -> void:
	for move: StringName in PARTINGS:
		var mage: Creature = _spawn(Vector3(0.0, 0.0, 5.0), 0.0)
		var arms: ArmorArms
		var hand: Vector3
		var orb: ArmorSpells

		await wait_physics_frames(2)
		mage.alert()
		mage._physics_process(STEP)
		mage._artist.drop()
		mage._cooldown = 9.0
		mage.tactics._skirmish.flee(mage, 3.0)
		mage._artist._chain = 0
		mage._artist._begin(move)
		arms = ArmorArms.of(mage._body)

		# No tempo de verdade: é nele que o clipe dos braços anda.
		while mage._artist.is_striking():
			mage._physics_process(STEP)
			await get_tree().physics_frame

			if _orbs().is_empty():
				hand = arms.spot_of(arms._grips.keys()[0], Vector3.ZERO)

		orb = _orbs()[-1]
		assert_not_null(arms, move)
		assert_lt(orb.position.z, mage.global_position.z - 0.35, "%s: on his side of her" % move)
		assert_between(orb.position.y, 0.8, 2.2, move)
		assert_lt((orb.target - orb.position).normalized().dot(Vector3.BACK), -0.8, move)
		assert_true(hand.is_finite())

		for shot: ArmorSpells in _orbs():
			shot.free()

		mage.free()


func test_only_the_flight_asks_for_it_and_no_more_than_two() -> void:
	var mage: Creature = _spawn(Vector3(0.0, 0.0, 7.0), PI)
	var longest: int = 0

	await wait_physics_frames(2)
	mage.alert()

	for draw in 60:
		assert_false(ArtChoice.of(mage._artist, mage._artist._moves.keys(), true) in PARTINGS)

	for step in ceili(6.0 / STEP):
		mage._physics_process(STEP)
		_prey.global_position = mage.global_position - mage.global_basis.z * 5.0

		if mage._artist.current() in PARTINGS:
			longest = maxi(longest, mage._artist.chain())

	assert_between(longest, 1, 2)


func test_it_holds_the_feet_of_whoever_it_hurts() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var mage: Creature
	var snare: ArcaneSnare

	add_child_autofree(hero)
	hero.set_physics_process(false)
	_prey.free()
	_prey = hero
	mage = _spawn(Vector3(0.0, 0.0, 6.0), 0.0)
	await wait_physics_frames(2)

	_throw(mage, 0.0)
	assert_null(hero.get_node_or_null(NodePath(ArcaneSnare.NODE)), "a common orb binds nobody")
	assert_eq(hero._gait.slow_scale(), 1.0)
	_throw(mage, 1.0)
	snare = hero.get_node_or_null(NodePath(ArcaneSnare.NODE)) as ArcaneSnare
	assert_not_null(snare)
	assert_eq(hero._gait.slow_scale(), ArmorSpells.BOUND_SHARE, "what is seen is what is felt")

	# Outro em cima: o mesmo laço, por mais tempo.
	snare._process(0.6)
	_throw(mage, 1.0)
	assert_eq(hero.find_children("ArcaneSnare*", "ArcaneSnare", false, false).size(), 1)
	assert_almost_eq(snare._left, 1.0, 0.05)
	snare._process(1.1)
	assert_true(snare._is_broken)
	await wait_seconds(ArcaneSnare.BREAKS_SECONDS + ArcaneSnare.GRAIN_SECONDS + 0.2)
	assert_false(is_instance_valid(snare))


func test_nobody_dodging_it_is_bound() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var mage: Creature

	add_child_autofree(hero)
	hero.set_physics_process(false)
	_prey.free()
	_prey = hero
	mage = _spawn(Vector3(0.0, 0.0, 6.0), 0.0)
	await wait_physics_frames(2)
	(hero.get_node(^"PlayerCombat") as PlayerCombat).dodge.start(Vector3.RIGHT)
	_throw(mage, 1.0)
	assert_null(hero.get_node_or_null(NodePath(ArcaneSnare.NODE)))
	assert_eq(hero._gait.slow_scale(), 1.0)


## Um orbe da fuga que já chegou nele.
func _throw(mage: Creature, binds: float) -> void:
	var chest: Vector3 = _prey.global_position + Vector3.UP
	var orb: ArmorSpells = ArmorSpells.loose(mage, 12.0, chest, chest + Vector3.BACK * 1.2)

	orb.binds = binds
	orb._physics_process(0.2)


func _orbs() -> Array:
	return get_children().filter(
		func(node: Node) -> bool: return node is ArmorSpells and not node.is_queued_for_deletion()
	)


func _spawn(spot: Vector3, yaw: float) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.LIVING_ARMOR
	creature.tactics = ArmorTactics.of_role(ArmorTactics.MAGE)
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.rotation.y = yaw
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
