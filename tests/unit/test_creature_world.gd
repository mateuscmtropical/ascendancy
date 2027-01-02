extends GutTest
## Bichos e o cenário: a parede barra o passo (e o bicho corre ao longo dela) e o golpe do bicho
## passa por Destruction.strike como todo golpe, quebrando o que estiver no caminho.

const STEPS_PER_SECOND: int = 60

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


## O bicho anda pelo chão por altura: sem olhar a parede ele a atravessava atrás do jogador. Agora
## para nela.
func test_a_wall_between_the_slime_and_the_player_stops_it() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(60.0, 0.0, 0.0))

	_prey.position = Vector3(60.0, 0.0, 6.0)
	_wall_at(Vector3(60.0, 1.0, 3.0), Vector3(8.0, 2.0, 0.4))
	await wait_physics_frames(2)

	_step(slime, 4.0)

	assert_eq(slime.mood(), Creature.Mood.HUNT)
	assert_lt(slime.global_position.z, 3.0 - 0.2, "ficou do lado de cá da parede")


## As cercas da beira da estrada: atrás delas o jogador ficava a salvo de todo bicho.
func test_a_hunting_wolf_leaps_a_low_fence_and_a_strolling_one_goes_round_it() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(80.0, 0.0, 0.0))
	var highest: float = 0.0

	_prey.position = Vector3(80.0, 0.0, 9.0)
	_wall_at(Vector3(80.0, 0.55, 3.0), Vector3(12.0, 1.1, 0.2)).add_to_group(
		CreatureShape.LOW_FENCE
	)
	await wait_physics_frames(2)

	assert_almost_eq(
		CreatureShape.slide_past_walls(wolf, Vector3(0.0, 0.0, 4.0)).z, 0.0, 0.001, "strolling"
	)

	wolf.alert()

	for tick in STEPS_PER_SECOND * 5:
		wolf._physics_process(1.0 / STEPS_PER_SECOND)
		highest = maxf(highest, wolf.global_position.y)

	assert_gt(wolf.global_position.z, 3.6, "on the hero's side")
	assert_gt(highest, 1.0, "over it, not through it")
	assert_almost_eq(wolf.global_position.y, 0.0, 0.01, "and down again")


## De frente para a pedra não sobrava passo de lado: o bicho ficava ali para sempre.
func test_a_hunter_goes_round_the_rock_it_meets_dead_on() -> void:
	for species: Creature.Species in [Creature.Species.WOLF, Creature.Species.BANDIT]:
		var spot: Vector3 = Vector3(90.0 + species * 20.0, 0.0, 0.0)
		var hunter: Creature = _spawn(species, spot)

		_prey.position = spot + Vector3.BACK * 9.0
		_rock_at(spot + Vector3.BACK * 4.0, 1.6)
		await wait_physics_frames(2)
		hunter.alert()

		var took: float = _seconds_to_reach(hunter, 4.5)

		assert_lt(
			took,
			6.0,
			(
				"%s passou da pedra (o lobo rodeia antes de morder)"
				% Creature.Species.find_key(species)
			)
		)


## As três arqueiras chegavam lado a lado à estátua, cada uma tentava o lado onde estava a vizinha,
## e de lá não saíam mais. Quem andou, não: segue o lado que escolheu.
func test_the_one_held_in_its_place_tries_the_other_side() -> void:
	var spot: Vector3 = Vector3(20.0, 0.0, 200.0)
	var armor: Creature = _spawn(Creature.Species.LIVING_ARMOR, spot)
	var ahead: Vector3 = Vector3(0.003, 0.0, 0.06)
	var sides: Array = []

	_rock_at(spot + Vector3.BACK * 1.9, 1.6)
	await wait_physics_frames(2)
	armor.alert()

	for moves in [0.0, 0.0, 0.0, CreatureShape.STUCK * 1.2, 0.0]:
		armor.global_position.x = spot.x + moves
		sides.append(signf(CreatureShape.slide_past_walls(armor, ahead).x))
		armor._seconds += CreatureShape.ROUND_SECONDS * 1.1

	assert_eq(sides, [1.0, -1.0, 1.0, 1.0, 1.0], "held twice, then it walked, then walked back")


func test_a_creature_slides_along_a_wall_it_meets_at_an_angle() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(70.0, 0.0, 0.0))
	var step: Vector3

	_wall_at(Vector3(70.0, 1.0, 1.0), Vector3(8.0, 2.0, 0.4))
	await wait_physics_frames(2)

	step = CreatureShape.slide_past_walls(slime, Vector3(0.6, 0.0, 0.6))

	assert_almost_eq(step.z, 0.0, 0.001, "nada para dentro da parede")
	assert_almost_eq(step.x, 0.6, 0.001, "o que corre ao longo dela fica")


## A investida passa por Destruction.strike como todo golpe: o javali que arremete arromba a caixa
## de madeira no caminho (antes o golpe ia só ao grupo world_impact e a caixa nem sentia).
func test_a_boar_charge_breaks_the_wooden_crate_in_its_way() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, Vector3(50.0, 0.0, 0.0))
	var crate: BreakablePiece = BreakablePiece.make_box(
		Vector3(0.4, 0.4, 0.4), Destruction.Substance.WOOD, StandardMaterial3D.new()
	)
	var provoke: Impact = Impact.new(
		boar.global_position + Vector3.UP * 0.4, Vector3.BACK, 1.0, 10.0
	)

	_prey.position = Vector3(50.0, 0.0, 1.6)
	crate.position = Vector3(50.0, 0.9, 1.2)
	add_child_autofree(crate)
	await wait_physics_frames(2)

	boar.take_world_impact(provoke, _prey)
	_step_until_recovering(boar)

	assert_true(boar.is_recovering(), "a investida saiu")
	assert_true(crate.is_loose, "a caixa no caminho quebrou")


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _wall_at(spot: Vector3, size: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()

	shape.size = size
	collision.shape = shape
	wall.add_child(collision)
	wall.position = spot

	return add_child_autofree(wall)


func _rock_at(spot: Vector3, radius: float) -> void:
	var rock: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()

	shape.radius = radius
	collision.shape = shape
	rock.add_child(collision)
	rock.position = spot
	add_child_autofree(rock)


func _step(creature: Creature, seconds: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		creature._physics_process(1.0 / STEPS_PER_SECOND)


## Quanto (s) ele leva até chegar a near (m) da presa: lá, ele anda em volta dela.
func _seconds_to_reach(creature: Creature, near: float) -> float:
	for tick in STEPS_PER_SECOND * 10:
		if creature.global_position.distance_to(_prey.position) < near:
			return float(tick) / STEPS_PER_SECOND

		creature._physics_process(1.0 / STEPS_PER_SECOND)

	return INF


func _step_until_recovering(creature: Creature) -> void:
	for tick in STEPS_PER_SECOND * 5:
		if creature.is_recovering():
			return

		creature._physics_process(1.0 / STEPS_PER_SECOND)
