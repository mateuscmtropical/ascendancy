extends GutTest
## The picture of a blow changes and its numbers do not: the trunk behind each cut (StrikeShape),
## the way the body gives to a blow taken (HitBend) and the ribbon of each kind of cut.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP_SECONDS: float = 1.0 / 60.0


func test_the_same_combo_twice_leans_another_way() -> void:
	for cut in 4:
		assert_ne(StrikeShape.slant_of(cut), StrikeShape.slant_of(cut + 4))


func test_the_trunk_coils_against_the_cut_and_follows_it_past() -> void:
	var before: Vector3 = StrikeShape.shape(-0.09, 0.0, false, false)
	var after: Vector3 = StrikeShape.shape(0.05, 0.0, false, false)

	assert_lt(before.y, -0.15)
	assert_gt(after.y, 0.15)
	assert_lt(StrikeShape.shape(0.05, 0.0, false, true).y, -0.15, "the other way for the return")
	assert_gt(StrikeShape.shape(0.05, 0.0, true, false).x, 0.15, "down with a cut from above")
	assert_eq(StrikeShape.shape(0.5, 0.2, false, false), Vector3.ZERO, "and forgets it")


func test_a_blow_taken_bends_and_lets_go() -> void:
	assert_almost_eq(HitBend.share_at(0.0), 0.0, 0.001)
	assert_almost_eq(HitBend.share_at(HitBend.PEAK_SECONDS), 1.0, 0.01)
	assert_almost_eq(HitBend.share_at(HitBend.BACK_SECONDS), 0.0, 0.001)


func test_the_body_goes_the_way_of_the_blow() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var leans: Array[float] = []

	add_child_autofree(player)
	await wait_process_frames(3)

	var model: CharacterModel = player.get_node("CharacterModel")
	var skeleton: Skeleton3D = model.skeleton()
	var hit: HitBend = HeroFeet.of(model).hit
	var left: Vector3 = model.global_basis.x

	for way: Vector3 in [left, -left]:
		hit.take(way, 1.0, model.global_basis)
		hit._process_modification_with_delta(HitBend.PEAK_SECONDS)
		leans.append(
			(
				skeleton.get_bone_global_pose(skeleton.find_bone("neck_01")).origin.x
				- skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.x
			)
		)
		hit._process_modification_with_delta(1.0)
		await wait_process_frames(2)

	assert_gt(leans[0], leans[1] + 0.05, "pushed to the left, then to the right")


func test_the_last_cut_leaves_the_widest_ribbon() -> void:
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var looks: Array[Vector3] = []

	add_child_autofree(fighter)
	fighter.move_started.connect(
		func(_move: int) -> void: looks.append(CarriedWeapons.ribbon_of(fighter))
	)

	for step in 400:
		if step % 10 == 0:
			fighter.request_attack(UnarmedFighter.Attack.SLASH)

		fighter.advance(STEP_SECONDS)

	assert_gt(looks.size(), 4)
	assert_eq(looks[0], CarriedWeapons.TRAIL_QUICK)
	assert_eq(looks[3], CarriedWeapons.TRAIL_LAST)
