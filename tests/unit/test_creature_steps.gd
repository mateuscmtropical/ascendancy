extends GutTest
## No creature slides (owner, 2026-12-26): whatever moves it, the legs step or the reaction to the
## blow carries it, and walking the body turns to where it goes or steps aside for real.

const STEP: float = 1.0 / 60.0
const GOBLIN: Creature.Species = Creature.Species.GOBLIN
const BOAR: Creature.Species = Creature.Species.BOAR
const WOLF: Creature.Species = Creature.Species.WOLF


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


func test_the_push_waits_for_the_held_pose() -> void:
	var goblin: Creature = _spawn(GOBLIN)
	var left: Vector3

	goblin.global_position += goblin._body.slid(Vector3.FORWARD)
	left = goblin._body.position
	# Long on purpose: a frame of a busy machine must not end it.
	HitFreeze.hold(goblin, goblin.pose_player(), 5000)
	assert_false(goblin._body._push_tween.is_running(), "held with the pose")

	await wait_physics_frames(3)
	assert_almost_eq(goblin._body.position, left, Vector3.ONE * 0.001, "it does not glide frozen")

	(goblin.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left = 0.01
	await wait_seconds(0.5)
	assert_almost_eq(goblin._body.position, Vector3.ZERO, Vector3.ONE * 0.01, "then it goes")


func test_a_second_blow_in_the_stop_holds_its_push_too() -> void:
	var goblin: Creature = _spawn(GOBLIN)

	HitFreeze.hold(goblin, goblin.pose_player(), 140)
	goblin._body.slid(Vector3.FORWARD)
	HitFreeze.hold(goblin, goblin.pose_player(), 140)

	assert_false(goblin._body._push_tween.is_running())


func test_two_legs_step_back_under_the_push() -> void:
	var goblin: Creature = _spawn(GOBLIN)
	var feet: Footwork = goblin._artist._feet._feet

	goblin._body.show_hit()
	goblin.global_position += goblin._body.slid(Vector3.FORWARD * 0.8)
	goblin._stun = 0.35
	goblin._physics_process(STEP)

	assert_true(feet.is_held(), "the feet stand where they are and step after the body")
	assert_eq(goblin._body._lift.position.y, 0.0)

	goblin._body._push_tween.custom_step(CreatureBody.TUNING.push_seconds * 0.3)
	assert_eq(goblin._body.position.y, 0.0, "on the ground all the way")

	goblin._body._animation_player.stop()
	goblin._physics_process(STEP)
	assert_false(feet.is_held(), "the legs are the clip's again")


func test_who_has_no_feet_to_step_is_thrown_off_the_ground() -> void:
	var boar: Creature = _spawn(BOAR)
	var body: CreatureBody = boar._body

	body.slid(Vector3.FORWARD)
	body._push_tween.custom_step(CreatureBody.TUNING.push_seconds * 0.2)
	assert_gt(body.position.y, 0.05, "through the air")

	body._push_tween.custom_step(CreatureBody.TUNING.push_seconds)
	assert_almost_eq(body.position, Vector3.ZERO, Vector3.ONE * 0.001, "and lands")


func test_who_walks_on_after_a_blow_gets_its_legs_back() -> void:
	var goblin: Creature = _spawn(GOBLIN)
	var body: CreatureBody = goblin._body

	goblin._stun_guard = 1.0
	body.show_hit()
	body.follow(STEP, 1.0, 3.0, 1.3)
	assert_true(CreatureFlinch.is_reacting(body._animation_player), "the blow shows first")

	body._animation_player.advance(CreatureFlinch.KEPT_SECONDS + STEP)
	body.follow(STEP, 1.0, 0.0, 1.3)
	assert_true(CreatureFlinch.is_reacting(body._animation_player), "standing, it plays to the end")

	body.follow(STEP, 1.0, 3.0, 1.3)
	assert_eq(body._animation_player.current_animation, "Run", "walking, the legs walk")


func test_it_turns_before_it_runs() -> void:
	for species: Creature.Species in [GOBLIN, BOAR, WOLF, Creature.Species.SLIME]:
		var creature: Creature = _spawn(species)
		var travelled: float = 0.0

		for _frame in 60:
			var before: Vector3 = creature.global_position
			var speed: float

			creature._move_along(Vector3.BACK * -1.0, 5.0, STEP)
			speed = (creature.global_position - before).length() / STEP
			travelled += speed * STEP

			if creature.global_basis.z.angle_to(Vector3.FORWARD) > CreatureStride.TURNED.y:
				assert_lt(speed, 1.0, "still turned away: hardly moves")

		assert_almost_eq(creature.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.05)
		assert_gt(travelled, 3.8, "and the turn costs it little of the second")


func test_shoved_out_of_its_place_it_walks() -> void:
	var first: Creature = _spawn(GOBLIN)
	var second: Creature = _spawn(GOBLIN)
	var has_walked: bool = false

	first.group = [first, second]
	first._mood = Creature.Mood.ERRAND
	first._act_by_mood[Creature.Mood.ERRAND] = func(_delta: float) -> void: pass

	for _frame in 20:
		second.global_position = first.global_position + Vector3(0.05, 0.0, 0.0)
		first._physics_process(STEP)
		has_walked = has_walked or first._body._animation_player.current_animation != "Idle"

	assert_true(has_walked, "pushed aside, it steps aside")


func test_the_pack_goes_round_on_its_own_legs() -> void:
	for species: Creature.Species in [WOLF, Creature.Species.BANDIT]:
		var prey: Node3D = add_child_autofree(Node3D.new())
		var hunter: Creature = _spawn(species)
		var slid: float = 0.0
		var travelled: float = 0.0

		hunter.prey = prey
		hunter.global_position = Vector3(0.0, 0.0, 5.0)

		for _frame in 240:
			var before: Vector3 = hunter.global_position
			var moved: Vector3
			var legs: float = hunter.global_rotation.y

			hunter._pack.hunt(STEP)
			hunter._cooldown = 1.0
			moved = hunter.global_position - before
			hunter._body._feet.walk(STEP, moved.length() / STEP)
			hunter._body._feet._stride._shown = lerpf(
				hunter._body._feet._stride._shown, hunter._body._feet._stride._wanted, 0.21
			)
			legs = hunter.global_rotation.y + hunter._body._feet._stride._shown
			legs += PI if hunter._body._feet._stride.is_backward else 0.0
			travelled += moved.length()

			if moved.length() > 0.3 * STEP:
				var off: float = absf(angle_difference(legs, atan2(moved.x, moved.z)))

				slid += moved.length() if off > deg_to_rad(35.0) else 0.0

		assert_gt(travelled, 4.0, "it does go round")
		assert_lt(slid / travelled, 0.12, "the legs go where the body goes")


func _spawn(species: Creature.Species) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.seed_random(7)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
