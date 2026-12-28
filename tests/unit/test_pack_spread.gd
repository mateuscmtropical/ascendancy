extends GutTest
## The small slimes open out round the hero instead of coming in one heap (PackSpread).

const STEP: float = 1.0 / 30.0
const SLIME: Creature.Species = Creature.Species.SLIME


func test_a_pack_coming_by_one_side_ends_up_round_the_hero() -> void:
	var pack: Array[Creature] = _pack(SLIME, [-0.4, -0.2, 0.0, 0.2, 0.4], 6.0)
	var bearings: Array = []

	for step in 150:
		for slime in pack:
			var to_prey: Vector3 = slime.prey.global_position - slime.global_position

			if to_prey.length() > 1.3:
				slime.global_position += PackSpread.way_in(slime, to_prey).normalized() * 3.0 * STEP

	for slime in pack:
		assert_lt(slime.global_position.length(), 1.4, "every one of them gets there")
		bearings.append(atan2(slime.global_position.x, slime.global_position.z))

	assert_gt(bearings.max() - bearings.min(), PI * 0.6, "more than one shield can cover")


func test_alone_or_far_away_it_comes_straight() -> void:
	var lone: Creature = _pack(SLIME, [0.0], 6.0)[0]
	var far: Array[Creature] = _pack(SLIME, [0.0, 0.1], PackSpread.NEAR + 1.0)

	for slime: Creature in [lone, far[0]]:
		assert_almost_eq(
			PackSpread.way_in(slime, -slime.global_position),
			-slime.global_position.normalized(),
			Vector3.ONE * 0.001
		)


func test_between_blows_it_steps_to_the_side_with_room() -> void:
	var pack: Array[Creature] = _pack(SLIME, [0.0, 0.5], 1.3)
	var before: float = pack[1].global_position.distance_to(pack[0].global_position)

	pack[1]._strafe_side = -1.0
	pack[1]._strafe(-pack[1].global_position, 0.2)
	assert_gt(pack[1].global_position.distance_to(pack[0].global_position), before)

	pack[0].vitals.take_damage(10000.0)
	assert_eq(PackSpread.side(pack[1]), -1.0, "a dead friend takes no room")


func test_the_other_species_keep_their_own_way() -> void:
	var boars: Array[Creature] = _pack(Creature.Species.BOAR, [0.0, 0.2], 4.0)

	assert_eq(PackSpread.crowding(boars[0]), 0.0)


## One creature at each bearing, that far from the hero (at the origin), all of one group.
func _pack(species: Creature.Species, bearings: Array, away: float) -> Array[Creature]:
	var pack: Array[Creature] = []
	var prey: Node3D = Node3D.new()

	add_child_autofree(prey)

	for bearing: float in bearings:
		var creature: Creature = Creature.new()

		creature.species = species
		creature.prey = prey
		creature.group = pack
		creature.position = Vector3(sin(bearing), 0.0, cos(bearing)) * away
		pack.append(creature)
		add_child_autofree(creature)
		creature.set_physics_process(false)

	return pack
