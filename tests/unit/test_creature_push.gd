extends GutTest
## O recuo do golpe não teleporta o bicho (F09 da comparação com os Souls): o lugar dele muda na
## hora, como antes (alcance e dano não mudam), mas o corpo desliza até lá em 0,25 s, freando. E
## parede nenhuma se atravessa assim.

const BLOW_ENERGY: float = 30.0


func test_the_body_slides_to_where_the_blow_pushed_the_creature() -> void:
	var boar: Creature = _boar()
	var body: CreatureBody = boar.find_children("*", "CreatureBody", true, false)[0]
	var start: Vector3 = body.global_position

	boar.set_physics_process(false)  # parado: o javali solto vira para passear
	boar.take_world_impact(_blow(boar), add_child_autofree(Node3D.new()))

	var pushed: float = start.z - boar.global_position.z

	assert_gt(pushed, 0.3, "o bicho recuou na hora")
	assert_almost_eq(body.global_position.z, start.z, 0.001, "o corpo ainda está onde estava")

	body._push_tween.custom_step(CreatureBody.TUNING.push_seconds * 0.4)

	var covered: float = (start.z - body.global_position.z) / pushed

	assert_between(covered, 0.6, 0.99, "rápido no começo: mais da metade em 40% do tempo")

	body._push_tween.custom_step(CreatureBody.TUNING.push_seconds)

	assert_almost_eq(body.position, Vector3.ZERO, Vector3.ONE * 0.001, "chegou")


func test_the_slide_follows_the_world_whatever_way_the_creature_faces() -> void:
	var boar: Creature = _boar()
	var body: CreatureBody = boar.find_children("*", "CreatureBody", true, false)[0]

	boar.rotation.y = PI / 2.0

	var start: Vector3 = body.global_position

	body.slid(Vector3(0.0, 0.0, -1.0))
	boar.global_position += Vector3(0.0, 0.0, -1.0)

	assert_almost_eq(body.global_position, start, Vector3.ONE * 0.001)


func test_a_second_push_starts_from_where_the_body_is() -> void:
	var boar: Creature = _boar()
	var body: CreatureBody = boar.find_children("*", "CreatureBody", true, false)[0]

	boar.set_physics_process(false)  # parado: o javali solto vira para passear
	body.slid(Vector3(0.0, 0.0, -1.0))
	body._push_tween.custom_step(CreatureBody.TUNING.push_seconds * 0.5)

	var left: float = body.position.z

	body.slid(Vector3(0.0, 0.0, -1.0))

	assert_almost_eq(body.position.z, left + 1.0, 0.001, "soma o que faltava, sem pulo")

	body._push_tween.custom_step(CreatureBody.TUNING.push_seconds)

	assert_almost_eq(body.position, Vector3.ZERO, Vector3.ONE * 0.001)


## A explosão do herói deixava a armadura dentro do pedestal de uma estátua do museu, e o golpe
## comum passava o bicho encostado para o outro lado da parede.
func test_a_push_stops_at_the_wall_behind_it() -> void:
	var armor: Creature = _armor(Vector3(120.0, 0.0, 0.0))
	var front: float = armor.body_size().x
	var body: CreatureBody = armor._body

	_wall_at(Vector3(120.0, 1.0, -1.4), Vector3(8.0, 2.0, 0.4))
	await wait_physics_frames(2)

	armor.global_position += body.slid(Vector3.FORWARD * 3.0)

	assert_almost_eq(armor.global_position.z, -1.2 + front, 0.01, "its back on the wall")
	assert_almost_eq(body.global_position.z, 0.0, 0.01, "and the body slides there from here")
	assert_almost_eq(body.slid(Vector3.FORWARD).z, 0.0, 0.01, "there it goes no further")
	assert_gt(body.slid(Vector3.BACK * 2.0).z, 1.99, "away from the wall it does")


func test_along_the_wall_the_push_goes_on() -> void:
	var armor: Creature = _armor(Vector3(140.0, 0.0, 0.0))
	var pushed: Vector3

	_wall_at(Vector3(140.0, 1.0, -0.8), Vector3(12.0, 2.0, 0.4))
	await wait_physics_frames(2)

	pushed = armor._body.slid(Vector3(1.0, 0.0, -1.0))

	assert_gt(pushed.x, 0.9, "along it")
	assert_gt(armor.global_position.z + pushed.z, -0.6, "and never into it")


## O vizinho que sai de dentro dele o empurrava parede adentro, um pouco por quadro.
func test_a_neighbour_does_not_press_it_into_the_wall() -> void:
	var armor: Creature = _armor(Vector3(160.0, 0.0, 0.0))
	var other: Creature = _armor(Vector3(160.0, 0.0, 0.3))
	var front: float = armor.body_size().x

	_wall_at(Vector3(160.0, 1.0, -front - 0.2), Vector3(8.0, 2.0, 0.4))
	await wait_physics_frames(2)
	armor.group = [armor, other]
	other.group = armor.group

	for _step in 30:
		armor._keep_apart()
		other._keep_apart()

	assert_almost_eq(armor.global_position.z, 0.0, 0.02, "the wall holds it")
	assert_almost_eq(
		other.global_position.z, front + other.body_size().x, 0.05, "so the other gives way"
	)


## Rente ao pedestal a armadura que caça andava com meio corpo na pedra: o raio do passo só olha
## para onde ela vai. A que dorme encostada no túmulo fica como foi posta.
func test_hunting_it_keeps_its_shoulders_out_of_the_stone() -> void:
	var armor: Creature = _armor(Vector3(180.0, 0.0, 0.0))
	var half: float = armor.body_size().x

	_wall_at(Vector3(180.0, 0.4, -half * 0.3 - 0.5), Vector3(8.0, 0.8, 1.0))
	await wait_physics_frames(2)

	armor._keep_apart()
	assert_eq(armor.global_position.z, 0.0, "asleep it stays as it was put")

	armor._mood = Creature.Mood.HUNT
	armor._keep_apart()
	assert_almost_eq(armor.global_position.z, CreatureShape.LEAVES, 0.001, "a little at a time")

	for _step in 20:
		armor._keep_apart()

	assert_almost_eq(armor.global_position.z, half * 0.6, 0.02, "until it only brushes the stone")


func _armor(spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.LIVING_ARMOR
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	creature.position = spot
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func _wall_at(center: Vector3, size: Vector3) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var solid: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	solid.shape = box
	wall.add_child(solid)
	wall.position = center
	wall.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(wall)


func _boar() -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.BOAR
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _blow(creature: Creature) -> Impact:
	var lift: float = CreatureStats.BODY_BY_SPECIES[creature.species].x

	return Impact.new(
		creature.global_position + Vector3.UP * lift, Vector3.FORWARD, 1.0, BLOW_ENERGY
	)
