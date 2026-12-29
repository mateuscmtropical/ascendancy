extends CavePlaceCase
## A luta é na sala inteira do chefe (dono, 28/12: "a área de combate é um círculo, e não o
## ambiente em si"): em cada lugar o herói anda até encostar na rocha de verdade, só a porta o para,
## e o chefe alcança a sala toda sem sair do chão dela.

const CAVES: Array = [
	&"floor_boss",
	&"boss_3",
	&"mini_north",
	&"mini_south",
	&"mini_southwest",
	&"mini_east",
	&"mini_island",
]
const WAYS: int = 20
## O herói parou por causa de uma parede a isto dele, ou da névoa de uma porta.
const WALL_NEAR: float = 0.25
const DOOR_NEAR: float = 1.5
const LONGEST: float = 30.0


func after_each() -> void:
	if is_instance_valid(_cave):
		_cave.free()


func test_the_hero_only_stops_at_the_rock_or_at_the_door(
	id: StringName = use_parameters(CAVES)
) -> void:
	var room: BossRoom
	var stops: Array = []
	var wider: int = 0

	build_place(id)
	room = _cave.room()
	await add_hero(room.center())

	for index in WAYS:
		var way: Vector2 = Vector2.from_angle(TAU * (index + 0.5) / WAYS)

		put(room.center())
		_push(way, room)

		if not _is_stopped_by_rock(way) and not _is_at_a_door(room):
			stops.append([way, _hero.global_position])

		if _spot().distance_to(room.center()) > _cave.arena_radius:
			wider += 1

	assert_eq(stops, [], "nothing unseen stops him")
	gut.p("%s: %d of %d ways go past the old circle" % [id, wider, WAYS])
	# Pilar, poça e trono no caminho param antes; o resto vai mais longe que o círculo antigo.
	assert_gt(wider, WAYS / 3, "the room is wider than the circle was")


func test_the_boss_can_go_anywhere_there_is_floor(id: StringName = use_parameters(CAVES)) -> void:
	var room: BossRoom
	var lost: Array = []

	build_place(id)
	room = _cave.room()

	for index in 72:
		var way: Vector2 = Vector2.from_angle(TAU * index / 72.0)
		var far: Vector2 = room.center() + way * 60.0
		var held: Vector3 = room.held(Vector3(far.x, 0.0, far.y), 0.9)

		if is_nan(_cave.cave_floor.height_at(held.x, held.z)) or room.outside(held) > 0.0:
			lost.append(held)

		assert_between(room.reach(way), 12.0, 26.0, "%s to %s" % [id, way])

	assert_eq(lost, [], "always on the floor of the room")


func test_every_door_is_shut_from_rock_to_rock(id: StringName = use_parameters(CAVES)) -> void:
	var room: BossRoom

	build_place(id)
	room = _cave.room()
	await add_hero(room.center())
	assert_gt(room.doors.size(), 0)

	for door in room.doors:
		var half_way: Vector2 = (door.from + door.to) * 0.5
		var out: Vector2 = -door.inward(room.center())

		assert_eq(room.outside(_at(half_way - out * 1.5)), 0.0, "inside")
		assert_gt(room.outside(_at(half_way + out * 1.5)), 0.5, "past the door it is not the room")
		assert_almost_eq(
			door.depth(_flat_of(room.barred(_at(half_way + out * 0.5), 0.7)), room.center()),
			0.7,
			0.01
		)
		_try_to_slip_out(room, door, out)


func test_the_fight_starts_past_the_door_and_not_before() -> void:
	var fight: BossFight
	var door: BossRoom.Doorway
	var into: Vector2

	build_place(&"mini_south")
	await add_hero(Vector2(0, 90))
	fight = station()
	door = fight.room.doors[0]
	into = door.inward(fight.room.center())
	put((door.from + door.to) * 0.5 + into * (BossFight.START_IN - 0.4))
	await wait_physics_frames(3)
	assert_false(fight.is_fighting(), "the fog would close on him")
	put((door.from + door.to) * 0.5 + into * (BossFight.START_IN + 0.4))
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())
	assert_eq(fight._fog._motes.size(), fight.room.doors.size(), "a curtain on each door")
	# Encostado na parede do fundo, longe do círculo antigo, ele continua na luta e onde está.
	put(fight.room.center() + Vector2(0.0, 17.4))
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())
	assert_almost_eq(_spot().distance_to(fight.room.center()), 17.4, 0.3, "nobody drags him back")
	await leave(fight)


## Contra a névoa em toda a largura do vão, com o corpo de verdade: por canto nenhum se sai.
func _try_to_slip_out(room: BossRoom, door: BossRoom.Doorway, out: Vector2) -> void:
	for share: float in [0.1, 0.25, 0.4, 0.5, 0.6, 0.75, 0.9]:
		var start: Vector2 = door.from.lerp(door.to, share) - out * 2.0

		if is_nan(_floor_at(start)):
			continue

		put(start)

		for tick in 90:
			_step(Vector3(out.x, 0.0, out.y))
			_hero.global_position = room.barred(_hero.global_position, BossFight.EDGE)

		assert_gt(door.depth(_spot(), room.center()), BossFight.EDGE - 0.05, "held at %s" % share)


func _push(way: Vector2, room: BossRoom) -> void:
	var best: float = 0.0
	var stalled: int = 0

	while stalled < 20 and best < LONGEST:
		_step(Vector3(way.x, 0.0, way.y))
		_hero.global_position = room.barred(_hero.global_position, BossFight.EDGE)

		var gone: float = (_spot() - room.center()).dot(way)

		stalled = 0 if gone > best + 0.02 else stalled + 1
		best = maxf(best, gone)


func _is_stopped_by_rock(way: Vector2) -> bool:
	return _hero.test_move(
		_hero.global_transform.translated(Vector3.UP * 0.05), Vector3(way.x, 0.0, way.y) * WALL_NEAR
	)


func _is_at_a_door(room: BossRoom) -> bool:
	for door in room.doors:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(_spot(), door.from, door.to)

		if near.distance_to(_spot()) < DOOR_NEAR:
			return true

	return false


func _spot() -> Vector2:
	return _flat_of(_hero.global_position)


func _flat_of(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _at(spot: Vector2) -> Vector3:
	return Vector3(spot.x, 0.0, spot.y)


func _floor_at(spot: Vector2) -> float:
	return _cave.cave_floor.height_at(spot.x, spot.y)
