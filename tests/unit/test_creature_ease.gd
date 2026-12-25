extends GutTest
## O bicho calmo e longe pensa menos (CreatureEase), e ninguém percebe: anda o mesmo tanto, liso, e
## acorda na hora em que alguém o chama.

const STEP: float = 1.0 / 60.0
const STEPS: int = 120

var _hero: Node3D
var _camera: Camera3D


func before_each() -> void:
	_hero = Node3D.new()
	add_child_autofree(_hero)
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.make_current()


func test_far_away_it_thinks_a_ninth_of_the_steps() -> void:
	var wolf: Creature = _wolf(100.0)

	assert_almost_eq(_thoughts_of(wolf), STEPS / 9.0, 2.0)


func test_near_the_hero_it_thinks_every_step() -> void:
	assert_eq(_thoughts_of(_wolf(26.0)), STEPS)


func test_far_away_it_walks_as_far_and_as_smoothly() -> void:
	var far: Creature = _wolf(100.0)
	var near: Creature = _wolf(26.0)
	var speed: float = CreatureStats.SPEED_BY_SPECIES[Creature.Species.WOLF].x
	var far_from: Vector3 = far.global_position
	var near_from: Vector3 = near.global_position
	var longest: float = 0.0

	for wolf: Creature in [far, near]:
		wolf._wander_target = wolf.global_position + Vector3(0.0, 0.0, 50.0)

	for step in STEPS:
		var was: Vector3 = far.global_position

		far._physics_process(STEP)
		near._physics_process(STEP)
		longest = maxf(longest, far.global_position.distance_to(was))

	assert_lt(longest, speed * STEP * 1.6, "nenhum quadro pula")
	assert_almost_eq(
		far.global_position.distance_to(far_from), near.global_position.distance_to(near_from), 0.2
	)


func test_far_away_it_still_follows_the_ground_that_sinks() -> void:
	var wolf: Creature = _wolf(100.0)

	wolf.ground = func(_x: float, _z: float) -> float: return -3.5
	_thoughts_of(wolf)

	assert_almost_eq(wolf.global_position.y, -3.5, 0.001)


func test_called_to_hunt_it_wakes_at_once() -> void:
	var wolf: Creature = _wolf(60.0)

	_thoughts_of(wolf)
	wolf.alert()

	assert_eq(_thoughts_of(wolf), STEPS)


func test_behind_the_camera_it_keeps_still_and_catches_up_when_seen() -> void:
	var wolf: Creature = _wolf(-60.0)
	var player: AnimationPlayer = wolf._body._animation_player
	var was: float

	_thoughts_of(wolf)
	was = player.current_animation_position
	_thoughts_of(wolf)
	assert_eq(player.current_animation_position, was, "ninguém vê, ninguém anima")
	_camera.look_at(wolf.global_position)
	await wait_physics_frames(3)

	for step in 6:
		wolf._physics_process(STEP)

	assert_ne(player.current_animation_position, was, "à vista, a pose é a de agora")


func test_only_who_is_seen_from_near_is_watched() -> void:
	await wait_physics_frames(1)

	assert_true(_wolf(10.0)._ease.is_watched())
	assert_false(_wolf(-10.0)._ease.is_watched(), "atrás da câmera")
	assert_false(_wolf(60.0)._ease.is_watched(), "longe")


func test_killed_out_of_sight_it_still_falls() -> void:
	var wolf: Creature = _wolf(-60.0)
	var player: AnimationPlayer = wolf._body._animation_player

	_thoughts_of(wolf)
	wolf.vitals.take_damage(9999.0)

	assert_eq(player.callback_mode_process, AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE)


func test_no_body_is_wider_than_the_quick_look_allows() -> void:
	for species in CreatureStats.BODY_BY_SPECIES:
		var size: float = (
			1.0 if species in CreatureStats.ONE_SIZE else 1.0 + CreatureRings.SIZE_SPREAD
		)

		assert_lt(CreatureStats.BODY_BY_SPECIES[species].x * size, CreatureShape.WIDEST)


func _wolf(ahead: float) -> Creature:
	var wolf: Creature = Creature.new()

	wolf.species = Creature.Species.WOLF
	wolf.prey = _hero
	wolf.seed_random(3)
	wolf.position = Vector3(0.0, 0.0, -ahead)
	add_child_autofree(wolf)
	wolf.set_physics_process(false)

	return wolf


func _thoughts_of(wolf: Creature) -> int:
	var before: int = CreatureEase.thoughts()

	for step in STEPS:
		wolf._physics_process(STEP)

	return CreatureEase.thoughts() - before
