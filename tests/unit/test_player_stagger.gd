extends GutTest
## PlayerStagger: a blow that gets through bends the whole body, pushes it back along the blow and
## holds strike and roll for an instant; heavy blows hold longer; the shield keeps its own flinch.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP: float = 1.0 / 60.0
const LIGHT_ENERGY: float = 20.0
## 25% of the 200 of health or more.
const HEAVY_ENERGY: float = 60.0

var _player: PlayerController
var _combat: PlayerCombat
var _stagger: PlayerStagger
var _fighter: UnarmedFighter
var _dodge: PlayerDodge
var _vitals: Vitals
var _flash: HurtFlash
var _model: CharacterModel
var _attacker: Node3D
var _heavy_marks: Array[bool] = []


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_attacker = Node3D.new()
	add_child_autofree(_attacker)
	_combat = _player.get_node("PlayerCombat")
	_stagger = _player.get_node("PlayerStagger")
	_fighter = _player.get_node("UnarmedFighter")
	_dodge = _player.get_node("PlayerDodge")
	_vitals = _player.get_node("Vitals")
	_flash = _player.get_node("HurtFlash")
	_model = _player.get_node("CharacterModel")
	_heavy_marks.clear()
	_stagger.staggered.connect(_heavy_marks.append)
	await wait_physics_frames(2)


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


# What stays as it was.


func test_a_scratch_does_not_stagger_but_shows() -> void:
	_hit(PlayerCombat.HIT_FLINCH_DAMAGE - 1.0)

	assert_lt(_vitals.value(Vitals.Pool.HEALTH), 200.0, "it still hurts")
	assert_false(_stagger.is_staggered())
	assert_eq(_heavy_marks, [])
	assert_gt(_flash.strength(), 0.0, "but the red edges show it")


func test_a_blow_inside_the_untouchable_start_of_a_roll_does_nothing() -> void:
	_dodge.start(Vector3.FORWARD)
	_hit(HEAVY_ENERGY)

	assert_eq(_vitals.value(Vitals.Pool.HEALTH), 200.0)
	assert_eq(_heavy_marks, [])


func test_a_blow_held_on_the_shield_slides_the_feet_back_and_keeps_the_guard() -> void:
	var start: Vector3 = _player.global_position
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var slid: Vector3

	(_player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	_fighter.set_blocking(true)
	_hit(HEAVY_ENERGY)

	assert_true(HitFreeze.is_held(_player), "the player pauses for an instant")
	assert_true(camera.impulse.is_running(), "the camera is thrown")
	assert_eq(_player.get_parent().get_children().filter(_is_sparks).size(), 1, "sparks")

	HitStop.release()
	_run(PlayerStagger.HEAVY_SECONDS)
	slid = _player.global_position - start

	assert_lt(_vitals.value(Vitals.Pool.HEALTH), 200.0, "a part passes the shield")
	assert_eq(_heavy_marks, [], "the shield took it: no stagger")
	assert_false(_stagger.is_staggered())
	assert_true(_fighter.is_blocking())
	assert_true(_player.is_physics_processing(), "the body is the player's again")
	assert_almost_eq(slid.length(), PlayerStagger.GUARD_RECOIL, 0.05, "pushed back a little")


## The press waits 0.12 s and the slide lasts 0.15 s: pressed at the start, it used to be lost.
func test_an_attack_pressed_behind_the_shield_comes_out_before_the_slide_ends() -> void:
	(_player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	_fighter.set_blocking(true)
	_hit(HEAVY_ENERGY)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_run(PlayerStagger.GUARD_SECONDS * 0.5)

	assert_false(_player.is_physics_processing(), "the slide goes first")

	_run(PlayerStagger.GUARD_SECONDS * 0.25)

	assert_true(_player.is_physics_processing(), "the body is the player's again")
	assert_false(_fighter.is_attacking())

	_fighter.advance(STEP)

	assert_true(_fighter.is_attacking(), "and the press answers")


## Walking behind the shield the body used to play the open hit, which pulls the buckler down.
func test_the_shield_arm_gives_on_the_held_blow_and_comes_back_to_the_guard(
	legs: StringName = use_parameters([WeaponPoses.BLOCK_ANIMATION, &"melee/Block_Walk"])
) -> void:
	var clip: StringName = ShieldPoses.HIT_BY_TWO_HAND[false]

	(_player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	_fighter.set_blocking(true)
	_model.play_animation(legs, 1.0, 0.0)
	_hit(HEAVY_ENERGY)

	assert_true(_model.is_upper_body_playing(clip), "the arm gives")

	HitStop.release()
	await wait_seconds(PlayerCombat.GUARD_HIT_SECONDS + 0.1)

	assert_false(_model.is_upper_body_playing(clip), "back to the guard")
	# The body stands still in the test: the stance may already have brought its legs to the halt.
	assert_has(
		[legs, WeaponPoses.BLOCK_ANIMATION], _model.current_animation(), "the legs kept the guard"
	)


func test_the_killing_blow_falls_instead_of_staggering() -> void:
	_vitals.take_damage(190.0)
	_hit(HEAVY_ENERGY)

	assert_true(_vitals.is_dead())
	assert_false(_stagger.is_staggered())


# The new reaction.


func test_a_light_blow_holds_a_quarter_second_and_pushes_back_along_the_blow() -> void:
	var start: Vector3 = _player.global_position
	var blow: Vector3 = -_model.global_basis.z

	_hit(LIGHT_ENERGY)

	assert_eq(_heavy_marks, [false])
	assert_true(_stagger.is_staggered())

	_run(PlayerStagger.LIGHT_SECONDS - 2.0 * STEP)

	assert_true(_stagger.is_staggered(), "still held just before the quarter second")

	_run(4.0 * STEP)

	assert_false(_stagger.is_staggered())
	assert_almost_eq((_player.global_position - start).dot(blow), PlayerStagger.LIGHT_RECOIL, 0.05)


func test_a_heavy_blow_holds_half_a_second_and_pushes_twice_as_far() -> void:
	var start: Vector3 = _player.global_position
	var blow: Vector3 = -_model.global_basis.z

	_hit(HEAVY_ENERGY)

	assert_eq(_heavy_marks, [true])

	_run(PlayerStagger.HEAVY_SECONDS - 2.0 * STEP)

	assert_true(_stagger.is_staggered())

	_run(4.0 * STEP)

	assert_false(_stagger.is_staggered())
	assert_almost_eq((_player.global_position - start).dot(blow), PlayerStagger.HEAVY_RECOIL, 0.05)


func test_most_of_the_push_comes_at_the_start() -> void:
	assert_gt(PlayerStagger.covered_at(0.5), 0.7)
	assert_eq(PlayerStagger.covered_at(1.0), 1.0)
	assert_eq(PlayerStagger.covered_at(0.0), 0.0)


func test_the_whole_body_plays_the_hit_clip_of_the_hold() -> void:
	_hit(LIGHT_ENERGY)

	assert_eq(_model.current_animation(), PlayerStagger.UNARMED_CLIP, "legs included")


func test_the_strike_under_way_is_cut_and_none_starts_until_the_body_recovers() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	_hit(LIGHT_ENERGY)

	assert_false(_fighter.is_attacking(), "the blow cut the punch")

	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)

	assert_false(_fighter.is_attacking(), "held")

	_run(PlayerStagger.LIGHT_SECONDS + 2.0 * STEP)
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)

	assert_true(_fighter.is_attacking(), "free again")


func test_no_roll_starts_until_the_body_recovers() -> void:
	_hit(LIGHT_ENERGY)
	_dodge.start(Vector3.FORWARD)

	assert_false(_dodge.is_rolling())

	_run(PlayerStagger.LIGHT_SECONDS + 2.0 * STEP)
	_dodge.start(Vector3.FORWARD)

	assert_true(_dodge.is_rolling())


func test_the_blow_pauses_the_player_throws_the_camera_and_reddens_the_edges() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")

	_hit(LIGHT_ENERGY)

	assert_true(HitFreeze.is_held(_player))
	assert_almost_eq(
		camera.impulse.offset().length(), PlayerStagger.TUNING.throw_hurt, 0.001, "thrown at once"
	)
	assert_almost_eq(_flash.strength(), HurtFlash.LIGHT_ALPHA, 0.05)

	# Not by a timer: on a busy machine one long frame ends it before the fade takes a step.
	await wait_until(func() -> bool: return _flash.strength() == 0.0, 5.0)

	assert_eq(_flash.strength(), 0.0, "the red leaves by itself")
	assert_false(HitFreeze.is_held(_player), "and so does the stop")


func test_reduce_flashes_makes_the_red_fainter() -> void:
	assert_lt(HurtFlash.alpha_for(true, true), HurtFlash.alpha_for(false, false))
	assert_gt(HurtFlash.alpha_for(true, false), HurtFlash.alpha_for(false, false))


func test_a_blow_late_in_a_roll_is_felt_but_the_roll_keeps_the_body() -> void:
	_dodge.start(Vector3.FORWARD)
	_run(PlayerDodge.INVULNERABLE_SECONDS + 4.0 * STEP, _dodge)
	_hit(LIGHT_ENERGY)

	assert_eq(_heavy_marks, [false], "stop, throw and red")
	assert_false(_stagger.is_staggered(), "the roll goes on")
	assert_true(_dodge.is_rolling())


func test_a_killing_blow_during_the_stagger_leaves_the_body_to_the_fall() -> void:
	_hit(LIGHT_ENERGY)
	_vitals.take_damage(500.0)
	_run(PlayerStagger.LIGHT_SECONDS + 2.0 * STEP)

	assert_false(_stagger.is_staggered())
	assert_false(_fighter.is_staggered)
	assert_eq(_model.current_animation(), PlayerCombat.FALL_ANIMATION, "the fall was not replaced")


func _hit(energy: float) -> void:
	var front: Vector3 = _player.global_position + _model.global_basis.z * 0.4 + Vector3.UP

	_combat.take_world_impact(Impact.new(front, -_model.global_basis.z, 1.2, energy), _attacker)


func _run(seconds: float, node: Node = _stagger) -> void:
	if HitFreeze.is_held(_player):
		var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
		timer.timeout.emit()
	for step in ceili(seconds / STEP):
		node._physics_process(STEP)


func _is_sparks(node: Node) -> bool:
	return node is HitSparks


## A press at impact must not gain a second lifetime during the subsequent guard slide.
func test_attack_buffer_counts_both_the_block_freeze_and_the_shield_recoil() -> void:
	(_player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	_fighter.set_blocking(true)
	var before := get_children()
	_hit(HEAVY_ENERGY)
	for child in get_children():
		if not before.has(child):
			autofree(child)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	assert_true(HitFreeze.is_held(_player))
	_stagger._physics_process(0.080)
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	_stagger._physics_process(0.041)
	assert_false(_fighter.windows.has_attack_waiting(_fighter), "121 ms across freeze and slide")
	for tick in 12:
		if _stagger.is_physics_processing():
			_stagger._physics_process(STEP)
		if _player.is_physics_processing():
			_player._physics_process(STEP)
	assert_false(_fighter.is_attacking(), "the stale counterattack must not fire")
