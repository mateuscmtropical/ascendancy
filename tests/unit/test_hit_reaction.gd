extends GutTest
## Every blow that lands (owner, 2026-12-26): white, a push along the blow and the flinch, all in
## the frame of the blow; the clip comes in blended and starts again on the next blow.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
## A frame of a busy machine.
const LONG_FRAME: float = 0.1
const STEP: float = 0.005


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


func test_white_push_and_flinch_come_in_the_frame_of_the_blow() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN)
	var body: CreatureBody = _body_of(goblin)
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)

	_strike(goblin, 120.0)

	assert_true(body._is_flash_shown, "white")
	assert_true(body._push_tween != null and body._push_tween.is_running(), "push")
	assert_true(CreatureFlinch.is_reacting(player), "flinch")


func test_the_push_goes_along_the_blow_and_the_weakest_still_shows() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN)
	var start: Vector3 = goblin.global_position
	var moved: Vector3

	_strike(goblin, 3.0)
	moved = goblin.global_position - start

	assert_lt(goblin.vitals.share(Vitals.Pool.HEALTH), 1.0, "it did hurt")
	assert_almost_eq(moved.z, TUNING.push_least, 0.05, "away from the blow")
	assert_eq(TUNING.push_of(1.0), TUNING.push_least)
	assert_eq(TUNING.push_of(500.0), TUNING.push_most)


func test_the_white_lasts_what_the_owner_asked() -> void:
	var body: CreatureBody = CreatureBody.new()
	var shown: float = 0.0

	body.build(Creature.Species.WOLF, false)
	add_child_autofree(body)
	# Building it makes a long frame, which would count as time of the white.
	await wait_process_frames(2)
	body.show_hit()

	# Nobody calls follow(): the white ends by itself even on a body held still by the blow.
	while body._is_flash_shown and shown < 1.0:
		await get_tree().process_frame
		shown += get_process_delta_time()

	assert_between(TUNING.flash_seconds, 0.05, 0.08)
	assert_between(shown, 0.05, TUNING.flash_seconds + LONG_FRAME)


func test_the_flinch_blends_in_and_starts_again_on_the_next_blow() -> void:
	var body: CreatureBody = CreatureBody.new()
	var player: AnimationPlayer

	body.build(Creature.Species.GOBLIN, false)
	add_child_autofree(body)
	player = body.find_child("AnimationPlayer", true, false)
	body.show_hit()
	player.advance(0.15)

	assert_between(TUNING.flinch_blend_seconds, 0.08, 0.15)
	assert_gt(player.current_animation_position, 0.1)

	body.show_hit()

	assert_true(CreatureFlinch.is_reacting(player))
	assert_lt(player.current_animation_position, 0.02, "from its start, not where it was")


func test_a_slime_is_squashed_more_than_a_boar_and_comes_back() -> void:
	var slime: float = _flattest(Creature.Species.SLIME)
	var boar: float = _flattest(Creature.Species.BOAR)

	assert_lt(slime, 0.75, "visibly squashed")
	assert_gt(boar, slime)


## The lowest the model got (share of its height) in the reaction, checked to end where it began.
func _flattest(species: Creature.Species) -> float:
	var body: CreatureBody = CreatureBody.new()
	var model: Node3D
	var rest: float
	var least: float = 1.0
	var seconds: float = 0.0
	var ground: Node3D = Node3D.new()

	add_child_autofree(ground)
	body.build(species, false)
	ground.add_child(body)
	model = body._model
	rest = model.transform.basis.y.length()
	body.slid(Vector3.BACK * TUNING.push_least)

	body._flinch_tween.pause()

	while seconds < 1.2:
		body._flinch_tween.custom_step(STEP)
		seconds += STEP
		least = minf(least, model.transform.basis.y.length() / rest)

	assert_almost_eq(model.transform.basis.y.length() / rest, 1.0, 0.01, "back as it was")

	return least


func _strike(foe: Creature, energy: float) -> void:
	var striker: Node3D = Node3D.new()
	var there: Vector3 = foe.global_position + Vector3.UP * 0.6

	add_child_autofree(striker)
	foe.take_world_impact(Impact.new(there, Vector3.BACK, 2.0, energy), striker)


func _body_of(foe: Creature) -> CreatureBody:
	return foe.find_children("*", "CreatureBody", true, false)[0]


func _spawn(species: Creature.Species) -> Creature:
	var foe: Creature = Creature.new()

	foe.species = species
	foe.ground = func(_x: float, _z: float) -> float: return 0.0
	foe.group = [foe]
	add_child_autofree(foe)

	return foe


func after_all() -> void:
	CombatStep.clear_effects(self)
