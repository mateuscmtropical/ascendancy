extends GutTest
## A bola de fogo estoura no bicho que ela encosta no voo, com a grossura dela, não só no que cruza
## o centro (o bicho não tem corpo de física: FireballPath testa a cápsula de CreatureShape).

const FLAT_GROUND: float = 0.0
## A linha do voo passa a esta distância do eixo do goblin (raio do corpo 0,3 m).
const SIDE_GAP: float = 0.7
const BIG_BALL: float = 0.5
const SMALL_BALL: float = 0.2


func test_a_ball_as_thick_as_the_gap_hits_a_goblin_beside_its_line() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN)
	var line: PackedVector3Array = _line_beside(goblin)
	var hit: Dictionary = CreatureShape.swept_hit(goblin, line[0], line[1], BIG_BALL)

	assert_false(hit.is_empty(), "encosta pelo lado")
	assert_eq(hit.collider, goblin)
	assert_true(
		CreatureShape.swept_hit(goblin, line[0], line[1], SMALL_BALL).is_empty(),
		"a bola fina passa sem encostar"
	)


func test_the_flight_step_finds_the_goblin_and_not_the_thrower() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN)
	var line: PackedVector3Array = _line_beside(goblin)
	var space: PhysicsDirectSpaceState3D

	await wait_physics_frames(2)
	space = get_tree().root.world_3d.direct_space_state

	assert_eq(
		FireballPath.first_hit(space, get_tree(), line[0], line[1], BIG_BALL, null).get("collider"),
		goblin,
		"o passo do voo estoura no goblin"
	)
	assert_true(
		FireballPath.first_hit(space, get_tree(), line[0], line[1], BIG_BALL, goblin).is_empty(),
		"quem arremessou fica de fora"
	)


func test_a_long_rotated_quadruped_is_hit_at_its_distant_tip() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR)
	boar.scale = Vector3(1.0, 1.0, 12.0)
	boar.rotation.y = PI / 3.0
	var axis := CreatureShape._axis(boar, boar.body_size())
	var side := boar.global_basis.x.normalized()
	var hit := CreatureShape.swept_hit(boar, axis[1] - side, axis[1] + side, SMALL_BALL)
	assert_eq(hit.get("collider"), boar)
	assert_true((hit.normal as Vector3).is_normalized())
	var far := boar.global_position + Vector3(200.0, 0.0, 300.0)
	assert_true(CreatureShape.swept_hit(boar, far, far + side, SMALL_BALL).is_empty())


func _spawn(species: Creature.Species) -> Creature:
	var creature: Creature = Creature.new()
	var prey: Node3D = Node3D.new()

	prey.position = Vector3(40.0, 0.0, 0.0)
	add_child_autofree(prey)
	creature.species = species
	creature.prey = prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _line_beside(creature: Creature) -> PackedVector3Array:
	var height: float = CreatureStats.BODY_BY_SPECIES[creature.species].y * 0.5
	var side: Vector3 = creature.global_position + Vector3(0.0, height, SIDE_GAP)

	return PackedVector3Array([side + Vector3.LEFT * 3.0, side + Vector3.RIGHT * 3.0])
