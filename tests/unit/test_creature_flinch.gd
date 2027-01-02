extends GutTest
## O bicho que apanha mostra o golpe no corpo inteiro (A12 e A13 da comparação com os Souls): o
## modelo tomba para longe do golpe em volta dos pés e volta; o slime grande balança sem sair do
## lugar; e o goblin 2 é desenhado 30% maior sem mudar a cápsula de acerto.

const BLOW_ENERGY: float = 30.0
const WOBBLE_STEP: float = 0.02
const WOBBLE_STEPS: int = 40


func test_a_struck_goblin_leans_away_from_the_blow_and_stands_back_up() -> void:
	var goblin: Creature = _creature(Creature.Species.GOBLIN)
	var body: CreatureBody = goblin.find_children("*", "CreatureBody", true, false)[0]
	var rest: Transform3D = body._model.transform

	goblin.take_world_impact(_blow(goblin), add_child_autofree(Node3D.new()))
	body._flinch_tween.custom_step(CreatureFlinch.OUT_SECONDS)

	var up: Vector3 = body._model.transform.basis.y.normalized()

	assert_lt(up.z, -0.3, "the top goes the way the blow went (it came from +Z)")
	assert_almost_eq(up.x, 0.0, 0.01, "and not sideways")
	assert_almost_eq(body._model.position, rest.origin, Vector3.ONE * 0.001, "feet stay put")

	body._flinch_tween.custom_step(CreatureFlinch.BACK_SECONDS)

	assert_almost_eq(body._model.transform.basis.y, rest.basis.y, Vector3.ONE * 0.001)


func test_the_big_slime_wobbles_like_jelly_without_being_thrown() -> void:
	var brute: Creature = _creature(Creature.Species.SLIME_BRUTE)
	var body: CreatureBody = brute.find_children("*", "CreatureBody", true, false)[0]
	var rest_height: float = body._model.transform.basis.y.length()
	var tallest: float = 0.0

	brute.take_world_impact(_blow(brute), add_child_autofree(Node3D.new()))
	body._flinch_tween.custom_step(CreatureFlinch.OUT_SECONDS)

	var up: Vector3 = body._model.transform.basis.y

	assert_lt(up.length(), rest_height * 0.9, "squashed by the blow")
	assert_gt(up.normalized().z, -0.1, "but it barely leans: too big to be thrown")

	for step in WOBBLE_STEPS:
		body._flinch_tween.custom_step(WOBBLE_STEP)
		tallest = maxf(tallest, body._model.transform.basis.y.length())

	assert_gt(tallest, rest_height * 1.01, "springs back past its height before it settles")
	assert_almost_eq(body._model.transform.basis.y.length(), rest_height, 0.001, "settled")


func test_a_push_that_just_ended_is_not_played_again() -> void:
	var body: Node3D = add_child_autofree(Node3D.new())
	var push: Tween = CreatureFlinch.throw(body, null, Vector3.BACK, true)

	# Acabou, mas até o quadro seguinte ainda vale: é aí que a pausa do golpe solta o corpo.
	push.custom_step(CreatureFlinch.TUNING.push_seconds)
	assert_true(push.is_valid(), "ended and still at hand")

	CreatureFlinch.hold_throw(push, false)

	assert_false(push.is_running(), "stays ended (playing it again is an engine error)")
	assert_almost_eq(body.position, Vector3.ZERO, Vector3.ONE * 0.001, "where the push left it")


func test_the_tough_goblin_is_drawn_bigger_over_the_same_hit_capsule() -> void:
	var goblin: Creature = _creature(Creature.Species.GOBLIN)
	var ragged: Creature = _creature(Creature.Species.GOBLIN_RAGGED)
	var body: CreatureBody = goblin.find_children("*", "CreatureBody", true, false)[0]
	var ragged_body: CreatureBody = ragged.find_children("*", "CreatureBody", true, false)[0]

	assert_almost_eq(body._top, 1.55, 0.01, "30% over the 1.2 m model")
	assert_gt(body._top, ragged_body._top * 1.3, "reads as the stronger of the two goblins")
	assert_eq(goblin.body_size(), Vector2(0.3, 1.2), "the capsule blows are measured on")


func _creature(species: Creature.Species) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func _blow(creature: Creature) -> Impact:
	var lift: float = CreatureStats.BODY_BY_SPECIES[creature.species].x

	return Impact.new(
		creature.global_position + Vector3.UP * lift, Vector3.FORWARD, 1.0, BLOW_ENERGY
	)
