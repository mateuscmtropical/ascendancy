extends GutTest

const SQUARE_ROUTE: PackedVector3Array = [
	Vector3(0.0, 0.0, 0.0),
	Vector3(10.0, 0.0, 0.0),
	Vector3(10.0, 0.0, 10.0),
	Vector3(0.0, 0.0, 10.0),
]


func test_route_length_closes_the_loop() -> void:
	assert_almost_eq(Carriage.route_length(SQUARE_ROUTE), 40.0, 0.001)


func test_point_along_walks_the_segments_in_order() -> void:
	var on_first: Vector3 = Carriage.point_along(SQUARE_ROUTE, 4.0)
	var on_second: Vector3 = Carriage.point_along(SQUARE_ROUTE, 15.0)
	var on_closing: Vector3 = Carriage.point_along(SQUARE_ROUTE, 35.0)

	assert_almost_eq(on_first.distance_to(Vector3(4.0, 0.0, 0.0)), 0.0, 0.001)
	assert_almost_eq(on_second.distance_to(Vector3(10.0, 0.0, 5.0)), 0.0, 0.001)
	assert_almost_eq(on_closing.distance_to(Vector3(0.0, 0.0, 5.0)), 0.0, 0.001)


func test_point_along_wraps_around_laps() -> void:
	var first_lap: Vector3 = Carriage.point_along(SQUARE_ROUTE, 7.0)
	var third_lap: Vector3 = Carriage.point_along(SQUARE_ROUTE, 87.0)
	var backwards: Vector3 = Carriage.point_along(SQUARE_ROUTE, -33.0)

	assert_almost_eq(first_lap.distance_to(third_lap), 0.0, 0.001)
	assert_almost_eq(first_lap.distance_to(backwards), 0.0, 0.001)


func test_wheels_roll_with_the_distance_travelled() -> void:
	var carriage: Carriage = _build_moving_carriage()
	var wheel: MeshInstance3D = carriage.find_child("WheelL", true, false) as MeshInstance3D
	var radius: float = wheel.get_aabb().size.y / 2.0

	await wait_physics_frames(30)

	assert_almost_eq(wheel.rotation.x, fposmod(carriage.get_travelled() / radius, TAU), 0.001)
	assert_gt(wheel.rotation.x, 0.0)


func test_horse_walks_in_step_with_the_carriage() -> void:
	var horse: CartHorse = _build_moving_carriage().horse()
	var player: AnimationPlayer = horse.find_child("AnimationPlayer", true, false)

	await wait_physics_frames(30)

	assert_eq(player.current_animation, String(CreatureBody.SLOW_WALK_CLIP))
	assert_gt(player.speed_scale, 1.0, "the cart goes faster than the slow walk")
	assert_eq(player.get_animation(CreatureBody.SLOW_WALK_CLIP).loop_mode, Animation.LOOP_LINEAR)


## The owner, 20/12: the cart horse was a prop, every other horse a creature.
func test_the_cart_horse_is_a_creature_like_the_others() -> void:
	var horse: CartHorse = _build_moving_carriage().horse()

	assert_eq(horse.species, Creature.Species.HORSE)
	assert_almost_eq(
		horse.vitals.value(Vitals.Pool.HEALTH),
		CreatureStats.HEALTH_BY_SPECIES[Creature.Species.HORSE],
		0.01
	)
	assert_true(horse.is_in_group(Destruction.WORLD_IMPACT_GROUP), "blows reach it")
	assert_eq(_bodies_to_lock(horse), 1, "the target lock finds it")


func test_a_struck_horse_bolts_with_the_cart_and_stays_in_the_shafts() -> void:
	var carriage: Carriage = _build_moving_carriage()
	var horse: CartHorse = carriage.horse()
	var before: float

	horse.take_world_impact(_blow_on(horse), carriage)
	before = carriage.get_travelled()
	assert_eq(horse._body.position, Vector3.ZERO, "the model does not jump at whoever struck it")
	await wait_physics_frames(60)

	assert_lt(horse.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_gt(carriage.get_travelled() - before, carriage.speed * 2.0, "bolting")
	assert_almost_eq(horse.position, Vector3(0.0, 0.0, carriage.horse_offset), Vector3.ONE * 0.01)


func test_the_cart_stops_when_the_horse_dies_and_gets_another_later() -> void:
	var carriage: Carriage = _build_moving_carriage()
	var stopped_at: float

	carriage.horse().vitals.take_damage(10000.0)
	stopped_at = carriage.get_travelled()
	await wait_physics_frames(10)

	assert_null(carriage.horse())
	assert_eq(carriage.get_travelled(), stopped_at)
	assert_true(carriage._horse_box.disabled, "no wall where the horse stood")

	carriage._next_horse_seconds = 0.0
	await wait_physics_frames(10)

	assert_not_null(carriage.horse(), "another horse, with nobody looking")
	assert_gt(carriage.get_travelled(), stopped_at)


## As duas carroças da cidade andam na mesma rota: a de trás atravessava a parada.
func test_a_carriage_waits_behind_the_one_stopped_ahead() -> void:
	var stopped: Carriage = _build_moving_carriage()
	var behind: Carriage = _build_moving_carriage()

	stopped._travelled = 20.0
	stopped.horse().vitals.take_damage(10000.0)
	await wait_physics_frames(10)
	assert_gt(behind.get_travelled(), 0.0, "20 m de folga: anda")

	behind._travelled = stopped.get_travelled() - Carriage.QUEUE_GAP + 0.1
	await wait_physics_frames(10)
	assert_almost_eq(stopped.get_travelled() - behind.get_travelled(), Carriage.QUEUE_GAP, 0.2)


func test_a_bolting_carriage_keeps_pace_behind_a_slower_one() -> void:
	var ahead: Carriage = _build_moving_carriage()
	var behind: Carriage = _build_moving_carriage()
	var paces: Array[float] = []

	ahead._travelled = 30.0
	behind._travelled = 30.0 - Carriage.QUEUE_GAP + 0.5
	behind.horse().take_world_impact(_blow_on(behind.horse()), behind)

	for frame in 20:
		await wait_physics_frames(1)
		paces.append(behind.speed_now)

	assert_eq(
		paces.slice(5).filter(func(pace: float) -> bool: return pace < 0.1), [] as Array[float]
	)
	assert_lt(paces.max(), ahead.speed * 1.01, "no faster than the one ahead")


func _bodies_to_lock(horse: CartHorse) -> int:
	return (
		horse
		. find_children("*", "CreatureBody", false, false)
		. filter(func(body: Node) -> bool: return body.is_in_group(TargetLock.GROUP))
		. size()
	)


func _blow_on(horse: CartHorse) -> Impact:
	return Impact.new(horse.global_position + Vector3.UP, Vector3.RIGHT, 1.0, 300.0)


func _build_moving_carriage() -> Carriage:
	var carriage: Carriage = Carriage.new()

	carriage.wagon_scene = load("res://art/town/farm/farm_wagon.gltf")
	carriage.horse_scene = load("res://art/town/farm/animals/horse_harness.gltf")
	carriage.route = SQUARE_ROUTE
	add_child_autofree(carriage)

	return carriage
