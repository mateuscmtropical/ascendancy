extends GutTest
## Rastro preto da bola de fogo (FireballTrail, ScorchTrail): pedido do dono, "se estiver no terreno
## de grama ou que queima, fazer o rastro preto do queimado conforme ela vai passando".

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const FLOOR_LENGTH: float = 80.0
const FLIGHT_SECONDS: float = 0.5
const LOW_HEIGHT: float = 1.0
const FULL_RADIUS: float = Fireball.MAX_BALL_RADIUS
## Alto demais para a bola cheia do tamanho da mão queimar, baixo o bastante para a inchada.
const SWOLLEN_ONLY_HEIGHT: float = 3.5

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	for piece in get_tree().get_nodes_in_group(ScorchTrail.GROUP):
		piece.remove_from_group(ScorchTrail.GROUP)
		piece.free()


func test_a_big_ball_burns_closer_ground_wider_and_a_spark_at_hand_height_not_at_all() -> void:
	var low: float = FireballTrail.width_for(FULL_RADIUS, 0.3)
	var high: float = FireballTrail.width_for(FULL_RADIUS, 1.8)
	var spark: float = Fireball.ball_radius_for(0.0)

	assert_gt(low, high, "closer to the grass, wider")
	assert_gt(high, 0.0, "a full ball at chest height still scorches")
	assert_eq(FireballTrail.width_for(spark, 1.3), 0.0, "a spark at hand height leaves nothing")
	assert_eq(FireballTrail.width_for(FULL_RADIUS, 5.0), 0.0, "too high")


func test_only_grass_burns() -> void:
	var grass: StaticBody3D = autofree(StaticBody3D.new())
	var stone: StaticBody3D = autofree(StaticBody3D.new())

	grass.set_meta(GroundSurface.META_NAME, GroundSurface.Kind.GRASS)

	assert_true(FireballTrail.burns(grass))
	assert_false(FireballTrail.burns(stone), "no meta = stone")


func test_a_low_full_ball_leaves_a_continuous_black_trail_on_grass() -> void:
	var pieces: Array[Node]

	_add_floor(GroundSurface.Kind.GRASS)
	_throw(FireballSpell.MAX_ENERGY)
	await wait_seconds(FLIGHT_SECONDS)
	pieces = get_tree().get_nodes_in_group(ScorchTrail.GROUP)

	assert_gt(pieces.size(), 4, "one piece every few meters of flight")

	pieces.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.z < b.position.z)

	for index in pieces.size():
		var trail: ScorchTrail = pieces[index]

		assert_almost_eq(trail.global_position.y, 0.0, 0.01, "lies on the ground")
		assert_gt(
			absf(trail.global_basis.z.normalized().dot(Vector3.BACK)), 0.99, "along the flight"
		)

		if index > 0:
			var before: ScorchTrail = pieces[index - 1]
			var gap: float = trail.position.z - before.position.z

			assert_lt(gap, (trail.size.z + before.size.z) * 0.5, "no hole between pieces")


func test_only_a_ball_charged_past_seventy_percent_burns() -> void:
	var weak_energy: float = _energy_at_charge(FireballTrail.MIN_CHARGE - 0.05)

	_add_floor(GroundSurface.Kind.GRASS)
	_throw(weak_energy)
	await wait_seconds(FLIGHT_SECONDS)

	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0, "65% leaves no trail")

	_throw(_energy_at_charge(FireballTrail.MIN_CHARGE + 0.01))
	await wait_seconds(FLIGHT_SECONDS)

	assert_gt(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0, "71% burns")


## Pedido do dono: cheia, a bola sai da mão e incha no trajeto até ~3 vezes o tamanho da carga.
func test_a_full_ball_swells_three_times_in_flight_and_a_weak_one_does_not() -> void:
	var hand_radius: float = Fireball.ball_radius_for(1.0)
	var weak_radius: float = Fireball.ball_radius_for(0.5)
	var swollen: float = Fireball.flight_radius_for(1.0, Fireball.GROWTH_SECONDS)
	var ball: Fireball = _throw(FireballSpell.MAX_ENERGY)
	var orb: MeshInstance3D = ball.get_node("Orb")

	assert_almost_eq(Fireball.flight_radius_for(1.0, 0.0), hand_radius, 0.001, "leaves the hand")
	assert_almost_eq(swollen, hand_radius * Fireball.FLIGHT_GROWTH, 0.001)
	assert_almost_eq(Fireball.flight_radius_for(0.5, 1.0), weak_radius, 0.001, "half: no swell")

	await wait_seconds(Fireball.GROWTH_SECONDS + 0.1)

	assert_almost_eq(orb.scale.x, swollen * Fireball.ORB_QUAD_SHARE, 0.05, "the disc swelled")


func test_a_swollen_full_ball_burns_grass_from_higher_up() -> void:
	assert_lt(FireballTrail.reach_for(FULL_RADIUS), SWOLLEN_ONLY_HEIGHT, "hand size cannot reach")

	_add_floor(GroundSurface.Kind.GRASS)
	_throw(FireballSpell.MAX_ENERGY, SWOLLEN_ONLY_HEIGHT)
	await wait_seconds(Fireball.GROWTH_SECONDS + FLIGHT_SECONDS)

	assert_gt(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0, "the swollen ball burns")


## Owner's request (2026-12-13): the burst is a really round ball of fire, a sphere mesh that opens
## from the hit point, white-hot first, then cools away and stops drawing. Its size and its life are
## its level's (27/12).
func test_the_burst_opens_a_round_sphere_from_the_hit_point() -> void:
	var radius: float = Fireball.seen_radius_for(FireballSpell.MAX_ENERGY)
	var lives: float = Fireball.burst_seconds_for(FireballSpell.MAX_ENERGY)
	var ball: Fireball = _throw(FireballSpell.MAX_ENERGY)
	var sphere: MeshInstance3D = ball.get_node("Burst/Sphere")
	var hit: Vector3

	await wait_physics_frames(2)
	hit = ball.global_position
	ball.explode(hit, Vector3.UP, null)

	assert_true(sphere.visible)
	assert_lt(sphere.scale.x, 1.0, "starts small at the hit point")
	assert_gt(sphere.get_instance_shader_parameter(&"heat_boost"), 0.5, "white-hot first")

	await wait_seconds(Fireball.SPHERE_OPEN_SECONDS * Fireball.SLOWEST_OPENING + 0.05)

	assert_almost_eq(sphere.scale.x, radius, 0.2, "its whole radius once open")
	assert_gt(sphere.global_position.y, hit.y, "sits out of the surface it hit")

	await wait_seconds(lives - Fireball.SPHERE_OPEN_SECONDS)

	assert_false(sphere.visible, "cooled away: the sphere stops drawing")


## Pedido do dono: o rastro tira a grama (fica o chão carbonizado), não só pinta de preto.
func test_the_trail_burns_the_grass_away_in_few_long_strips() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var flight: float = Fireball.SPEED * FLIGHT_SECONDS

	grass.world_seed = 7
	add_child_autofree(grass)
	_add_floor(GroundSurface.Kind.GRASS)
	_throw(FireballSpell.MAX_ENERGY)
	await wait_seconds(FLIGHT_SECONDS)

	assert_gt(grass.cut_count(), 0, "the grass under the trail is gone")
	assert_lte(grass.cut_count(), ceili(flight / WildsGrass.BURN_MERGE_LENGTH) + 1, "strips merge")
	assert_lt(grass._cuts.half_widths[0], 0.0, "a burn, not a blade cut")


func test_a_burn_that_goes_on_stretches_the_last_strip_and_a_gap_starts_a_new_one() -> void:
	var grass: WildsGrass = WildsGrass.new()

	grass.world_seed = 7
	add_child_autofree(grass)
	grass.burn_along(Vector3.ZERO, Vector3.BACK * 2.5, 1.0)
	grass.burn_along(Vector3.BACK * 2.5, Vector3.BACK * 5.0, 1.4)

	assert_eq(grass.cut_count(), 1, "continues the same strip")
	assert_almost_eq(grass._cuts.half_widths[0], -1.4, 0.001, "as wide as its widest step")

	grass.burn_along(Vector3.BACK * 9.0, Vector3.BACK * 11.0, 1.0)

	assert_eq(grass.cut_count(), 2, "after a gap, a new strip")


func test_stone_ground_leaves_nothing() -> void:
	_add_floor(GroundSurface.Kind.STONE)
	_throw(FireballSpell.MAX_ENERGY)
	await wait_seconds(FLIGHT_SECONDS)

	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0, "stone does not burn")


func test_restore_clears_the_trail() -> void:
	var ball: Fireball

	_add_floor(GroundSurface.Kind.GRASS)
	ball = _throw(FireballSpell.MAX_ENERGY)
	await wait_seconds(FLIGHT_SECONDS)
	assert_gt(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0)
	# A bola ainda voando deixaria trecho novo depois do restore.
	ball.free()
	get_tree().call_group(Destruction.RESTORABLE_GROUP, &"restore")
	await wait_process_frames(2)

	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0)


func test_the_pieces_are_capped() -> void:
	for index in ScorchTrail.MAX_PIECES + 5:
		var from: Vector3 = Vector3(0.0, 0.0, index * 2.0)

		ScorchTrail.place(_stage, from, from + Vector3.BACK * 2.0, Vector3.UP, 1.0)

	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), ScorchTrail.MAX_PIECES)


func _throw(energy: float, height: float = LOW_HEIGHT) -> Fireball:
	var ball: Fireball = BALL_SCENE.instantiate()

	_stage.add_child(ball)
	ball.global_position = Vector3.UP * height
	ball.launch(Vector3.BACK, energy, null)

	return ball


## Energia de lançamento que dá essa carga (inverso de FireballSpell.charge_for).
func _energy_at_charge(charge_ratio: float) -> float:
	return lerpf(FireballSpell.MIN_ENERGY, FireballSpell.MAX_ENERGY, charge_ratio * charge_ratio)


func _add_floor(kind: GroundSurface.Kind) -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(20.0, 1.0, FLOOR_LENGTH)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, FLOOR_LENGTH * 0.5 - 5.0)
	floor_body.set_meta(GroundSurface.META_NAME, kind)
	_stage.add_child(floor_body)


## Regressão: o dono não ouvia o estouro longe; tem de soar cheio e sem abafar até o alcance.
func test_the_boom_carries_to_full_range_unmuffled() -> void:
	var ball: Fireball = _throw(FireballSpell.MAX_ENERGY)
	var booms: Array[Node] = []

	await wait_physics_frames(2)
	ball.explode(ball.global_position, Vector3.UP, null)
	booms = get_tree().root.get_children().filter(
		func(node: Node) -> bool:
			return node is AudioStreamPlayer3D and node.stream == FireballSounds.burst_for(1.0)
	)

	# Estouros de testes anteriores podem ainda estar tocando: o último é o deste.
	assert_gt(booms.size(), 0)
	assert_eq(booms[-1].attenuation_filter_db, 0.0, "no distance muffling")
	assert_gte(booms[-1].unit_size, Fireball.MAX_RANGE, "full volume out to the range")
	assert_almost_eq(
		booms[-1].volume_db,
		(
			lerpf(
				Destruction.QUIET_VOLUME_DB,
				Destruction.LOUD_VOLUME_DB,
				Destruction.loudness_of(ball.energy)
			)
			+ Fireball.BOOM_BOOST_DB
		),
		0.01,
		"owner: louder than the other blasts"
	)
	assert_gte(booms[-1].max_db, booms[-1].volume_db, "the ceiling does not cut it")


## Regressão: flores entre os pontos a cada STEP ficavam de pé; o trecho inteiro queima.
func test_plants_burn_all_along_the_segment() -> void:
	var burner: SpotBurner = autofree(SpotBurner.new())
	var trail: FireballTrail = FireballTrail.new(_stage, FULL_RADIUS, null)

	trail._burners = [burner]
	trail._last_point = Vector3.ZERO
	trail._burn_plants_along(Vector3.BACK * FireballTrail.STEP, 0.5)

	assert_gte(
		burner.spots.size(), int(FireballTrail.STEP / 0.5) + 1, "no gap wider than the reach"
	)
	assert_eq(burner.spots[-1], Vector3.BACK * FireballTrail.STEP)


## Regressão: o rastro dentro da cratera virava quadrado (caixa do decalque cortada por ela).
func test_the_crater_clears_the_trail_inside_it() -> void:
	var inside: ScorchTrail = ScorchTrail.place(_stage, Vector3.ZERO, Vector3.BACK, Vector3.UP, 1.0)
	var outside: ScorchTrail = ScorchTrail.place(
		_stage, Vector3.BACK * 20.0, Vector3.BACK * 21.0, Vector3.UP, 1.0
	)

	ScorchTrail.clear_around(get_tree(), Vector3.ZERO, 5.0)

	assert_true(inside.is_queued_for_deletion())
	assert_false(outside.is_queued_for_deletion())


class SpotBurner:
	extends WildsBreakables

	var spots: Array[Vector3] = []

	func burn_at(world_point: Vector3, _fire_cell: float = 1.0) -> void:
		spots.append(world_point)


class MarkProbe extends WildsSpellMarks:
	var trace: Array
	var marker: int

	func expect_fire(point: Vector3) -> void:
		trace.append([marker, point])


func test_trails_and_charging_find_the_last_mark_and_warm_all_marks_in_group_order() -> void:
	var trace: Array = []
	var first := MarkProbe.new()
	var second := MarkProbe.new()
	first.trace = trace
	second.trace = trace
	first.marker = 1
	second.marker = 2
	add_child_autofree(first)
	add_child_autofree(second)
	var emitter := Node3D.new()
	add_child_autofree(emitter)
	emitter.position = Vector3(2.5, 1.0, -3.2)

	var trail := FireballTrail.new(emitter, 0.5, null)
	assert_same(trail._marks, second)
	assert_true(trace.is_empty(), "a flight does not warm the marks before invoking its charge")
	var charging := FireballChargeBurn.new(emitter)
	assert_same(charging._marks, second)
	assert_eq(trace, [[1, emitter.global_position], [2, emitter.global_position]])

