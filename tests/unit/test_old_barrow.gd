extends GutTest
## A Old Barrow: o horário é contínuo e chega em casa logo no começo do jogo, a pata plantada não
## escorrega, quem está em cima vai junto, o cesto sobe quem pula dentro, e de noite os goblins
## embarcam.

const DAY_SECONDS: float = 1440.0
const START: float = 0.18 * DAY_SECONDS
const TICK: float = 1.0 / 60.0

var _clock: float = START
var _barrow: OldBarrow
var _rider: CharacterBody3D


class DeckMarker:
	extends Node3D

	var updates: int = 0

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			updates += 1


func before_each() -> void:
	_clock = START
	_rider = CharacterBody3D.new()
	_rider.collision_mask = 21
	_rider.collision_layer = 2
	_rider.add_child(_capsule())
	add_child_autofree(_rider)
	_barrow = OldBarrow.new(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED), DAY_SECONDS)
	_barrow.clock = func() -> float: return _clock
	_barrow.ground = func(_x: float, _z: float) -> float: return 0.0
	_barrow.listener = _rider
	add_child_autofree(_barrow)


func test_she_reaches_home_shortly_after_a_new_game_starts() -> void:
	var walking: BarrowTimetable.Moment = _barrow.timetable.moment_at(START)
	var home: BarrowTimetable.Moment = _barrow.timetable.moment_at(START + 40.0)

	assert_eq(walking.halt, -1)
	assert_between(walking.seconds_left, 5.0, 40.0)
	assert_eq(home.halt, 0)
	assert_eq(_barrow.road.halts[0]["name"], "Home Halt")
	assert_almost_eq(home.sit, 1.0, 0.01, "deitada para embarcar")


## A feira inteira não deve receber um novo lugar a cada quadro de uma parada.
func test_settled_deck_stays_clean_until_the_ground_or_pose_moves() -> void:
	var mark: DeckMarker = DeckMarker.new()
	var hull: BarrowHide = _barrow.body.hull

	_clock = START + 60.0
	_barrow.settle()
	mark.set_notify_transform(true)
	hull.add_child(mark)
	mark.force_update_transform()
	mark.updates = 0

	for _frame in 20:
		_clock += TICK
		_barrow.settle()
		mark.force_update_transform()

	assert_eq(mark.updates, 0, "a feira imóvel não é reenviada")

	var height: float = hull.global_position.y
	_barrow.ground = func(_x: float, _z: float) -> float: return -0.01
	_barrow.settle()
	mark.force_update_transform()
	assert_gt(mark.updates, 0, "o terreno mudou durante a parada")
	assert_almost_eq(hull.global_position.y, height - 0.01, 0.00001)
	_clock = START + 300.0
	var asleep: Transform3D = hull.global_transform
	_barrow.settle()
	assert_ne(hull.global_transform, asleep, "saiu da parada")


func test_the_lap_has_no_jump_and_she_outruns_a_run_but_not_a_sprint() -> void:
	var table: BarrowTimetable = _barrow.timetable
	var worst: float = 0.0
	var before: Vector2 = _barrow.road.point_at(table.moment_at(0.0).travelled)

	for second in int(table.lap_seconds) + 5:
		var here: Vector2 = _barrow.road.point_at(table.moment_at(second + 1.0).travelled)

		worst = maxf(worst, here.distance_to(before))
		before = here

	assert_lt(worst, table.walk_speed + 0.2)
	assert_between(table.walk_speed, 5.2, 8.2)


func test_a_planted_foot_never_slides() -> void:
	var planted: Dictionary[BarrowGait.Leg, Vector3] = {}
	var worst: float = 0.0
	var landings: int = 0

	_clock = START + 260.0
	watch_signals(_barrow)

	for _tick in 600:
		_clock += TICK
		_come_near()
		_barrow._physics_process(TICK)

		for leg: BarrowGait.Leg in BarrowGait.HIPS:
			var step: Vector2 = BarrowGait.step_at(
				leg, _barrow.moment.travelled, _barrow.body.stride
			)
			var sole: Vector3 = _barrow.body.soles[leg]

			if step.y > 0.0:
				planted.erase(leg)
			elif planted.has(leg):
				worst = maxf(worst, sole.distance_to(planted[leg]))
			else:
				planted[leg] = sole
				landings += 1

	assert_gt(landings, 8, "as quatro patas deram passos")
	assert_almost_eq(worst, 0.0, 0.001)


## A costura da volta: a passada cabe um número inteiro de vezes no laço.
func test_the_feet_are_in_the_same_place_at_the_end_and_at_the_start_of_the_lap() -> void:
	var length: float = _barrow.road.length
	var stride: float = _barrow.body.stride

	for leg: BarrowGait.Leg in BarrowGait.HIPS:
		assert_almost_eq(
			_foot_spot(leg, length - 0.001, stride).distance_to(_foot_spot(leg, 0.001, stride)),
			0.0,
			0.1
		)


func test_the_legs_reach_the_ground() -> void:
	_clock = START + 260.0

	for _tick in 300:
		_clock += TICK * 2.0
		_barrow._physics_process(TICK)

		for leg: BarrowGait.Leg in BarrowGait.HIPS:
			var ankle: Vector3 = _barrow.body.soles[leg] + Vector3.UP * BarrowGait.ANKLE_HEIGHT
			var hip: Vector3 = BarrowGait.slid_hip(
				_barrow.body.hull.global_transform * BarrowGait.HIPS[leg], ankle
			)

			if hip.distance_to(ankle) > BarrowGait.REACH + 0.35:
				fail_test("pata %s esticada %.2f m" % [leg, hip.distance_to(ankle)])
				return

	pass_test("nenhuma pata soltou do corpo")


## Em pé no convés com ela andando: o corpo do herói vai junto sem ninguém segurar.
func test_rider_settles_with_the_hull_and_travels_again_on_departure() -> void:
	var arrival: float = BarrowTimetable.HOME_TIME * DAY_SECONDS
	_clock = arrival - 3.0
	_barrow.settle()
	await wait_physics_frames(2)
	_rider.global_position = _barrow.body.hull.global_transform * Vector3(2.5, 17.3, 2.0)
	await _ride(13 * 60)
	assert_true(_rider.is_on_floor())
	assert_eq(_barrow.moment.sit, 1.0)

	var settled: Vector3 = _rider.global_position
	var worst_speed: float = 0.0
	var worst_drift: float = 0.0
	for _tick in 60:
		await _ride(1)
		worst_speed = maxf(worst_speed, _rider.get_platform_velocity().length())
		worst_drift = maxf(worst_drift, settled.distance_to(_rider.global_position))

	assert_lt(worst_speed, 0.01, "sem velocidade residual da plataforma")
	assert_lt(worst_drift, 0.02, "não escorrega no convés imóvel")
	# Salta só o meio da longa parada, enquanto o casco continua na mesma pose.
	_clock = arrival + BarrowTimetable.HOME_REST_SECONDS - BarrowTimetable.SIT_SECONDS - 0.5
	var deck: Vector3 = _on_her(_rider.global_position)
	await _ride(14 * 60)
	assert_eq(_barrow.moment.halt, -1, "voltou a andar")
	assert_true(_rider.is_on_floor())
	assert_lt(_on_her(_rider.global_position).distance_to(deck), 0.6, "levou o passageiro")


func test_whoever_stands_on_her_back_is_carried() -> void:
	var start: Vector3

	_clock = START + 300.0
	_barrow.settle()
	await wait_physics_frames(2)
	_rider.global_position = _barrow.body.hull.global_transform * Vector3(2.5, 17.3, 2.0)
	await _ride(60)
	start = _on_her(_rider.global_position)
	await _ride(240)

	assert_true(_rider.is_on_floor(), "de pé no convés")
	assert_lt(_on_her(_rider.global_position).distance_to(start), 0.6, "não escorregou")
	assert_true(_barrow.is_aboard(_rider.global_position))


## Quem espera no meio da pista não fica preso: ela o empurra para o lado enquanto deita.
func test_whoever_waits_under_her_is_pushed_out_as_she_lies_down() -> void:
	var on_her: Vector3

	add_child_autofree(_floor())
	_clock = BarrowTimetable.HOME_TIME * DAY_SECONDS + 0.1
	_barrow.settle()
	_rider.global_position = _barrow.body.hull.global_transform * Vector3(0.6, 0.0, 1.0)
	_rider.global_position.y = 0.05
	await wait_physics_frames(2)
	await _ride(int(BarrowTimetable.SIT_SECONDS * 60.0) + 30)
	on_her = _on_her(_rider.global_position)

	assert_almost_eq(_barrow.moment.sit, 1.0, 0.01, "deitada")
	assert_gt(absf(on_her.x), BarrowRoom.UNDER.x - 0.6, "saiu de baixo")
	assert_almost_eq(_rider.global_position.y, 0.0, 0.1, "em pé no chão")
	assert_false(_rider.test_move(_rider.global_transform, Vector3.UP * 0.5), "com espaço")


func test_a_landing_foot_shoves_whoever_is_in_its_way() -> void:
	var worst: float = INF

	add_child_autofree(_floor())
	_clock = START + 260.0
	_barrow.settle()
	_rider.global_position = _foot_ahead(BarrowGait.Leg.LEFT_FRONT)
	await wait_physics_frames(2)

	for _tick in 240:
		await _ride(1)

		for leg: BarrowGait.Leg in BarrowGait.HIPS:
			var away: Vector3 = _rider.global_position - _barrow.body.soles[leg]

			worst = minf(worst, Vector2(away.x, away.z).length())

	assert_gt(worst, 1.7, "nunca dentro de uma pata")
	assert_almost_eq(_rider.global_position.y, 0.0, 0.1, "em pé no chão")


func test_the_tail_is_a_ramp_only_while_she_lies_down() -> void:
	var ramp: CollisionShape3D = _barrow.body._ramp

	_clock = START + 60.0
	_come_near()
	_barrow._physics_process(TICK)
	assert_false(ramp.disabled)
	_clock = START + 400.0
	_come_near()
	_barrow._physics_process(TICK)
	assert_true(ramp.disabled)


func test_the_basket_lifts_whoever_jumps_in() -> void:
	_clock = START + 300.0
	_barrow.settle()
	await wait_physics_frames(2)
	# Quem pula dentro vem correndo; parado no ar, o cesto sairia de baixo dele.
	_rider.global_position = _barrow.basket.global_position + Vector3.UP * 0.05
	_rider.velocity = Vector3.DOWN * 3.0
	await _ride(60 * 11)

	assert_almost_eq(_barrow.basket.share, 1.0, 0.01)
	assert_gt(_rider.global_position.y, 11.0, "subiu com o cesto")
	assert_true(_barrow.basket.is_inside(_rider.global_position))


func test_the_goblins_board_at_night_and_only_with_someone_aboard() -> void:
	var tail: Vector3

	# Meia-noite do primeiro dia, no meio de um trecho.
	_clock = 0.72 * DAY_SECONDS
	_barrow.settle()
	assert_lt(_barrow.moment.halt, 0, "andando")
	_run_raid(20.0, false)
	assert_eq(_barrow.raid.raiders().size(), 0, "ninguém a bordo, ninguém ataca")
	_run_raid(34.0, true)
	assert_eq(_barrow.raid.raiders().size(), BarrowRaid.RAIDERS)

	tail = _on_her(_barrow.raid.raiders()[0].global_position)
	assert_between(tail.y, 7.0, 17.5, "em cima dela, não no chão")
	_rider.global_position = _barrow.body.hull.global_transform * Vector3(0.0, 17.1, -3.0)
	await _ride(90)
	assert_eq(_barrow.raid.raiders().size(), BarrowRaid.RAIDERS, "seguem vivos em cima dela")


func test_the_halt_sign_tells_when_she_comes() -> void:
	var halts: BarrowHalts = _barrow.get_node("Halts")

	_clock = START
	assert_string_contains(halts.text_of(0), "in 0:")
	_clock = START + 60.0
	assert_string_contains(halts.text_of(0), "is here")
	assert_string_contains(halts.text_of(1), "Eastwater Halt")
	assert_eq(BarrowHalts.clock_text(75.2), "1:16")


func test_the_halt_signs_stay_when_she_is_too_far_to_see() -> void:
	var halts: BarrowHalts = _barrow.get_node("Halts")

	_rider.global_position = _barrow.body.hull.global_position + Vector3(9000.0, 0.0, 0.0)
	_barrow._physics_process(TICK)

	assert_false(_barrow.body.is_visible_in_tree())
	assert_true(halts.is_visible_in_tree())


func test_out_of_sight_she_leaves_no_solid_body_on_the_road() -> void:
	var hull: BarrowHide = _barrow.body.hull
	var at: Vector3 = hull.global_transform * Vector3(0.0, 30.0, 0.0)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		at, at + Vector3.DOWN * 60.0
	)

	await wait_physics_frames(3)
	assert_false(_barrow.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	_rider.global_position = hull.global_position + Vector3(9000.0, 0.0, 0.0)
	await wait_physics_frames(3)
	assert_true(_barrow.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())


func test_the_stalls_of_her_fair_stop_the_hero() -> void:
	var stall: Vector3 = _barrow.fair.to_global(Vector3(3.7, 18.0, -1.6))
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()

	query.position = stall
	query.collision_mask = _rider.collision_mask
	await wait_physics_frames(2)
	query.position = _barrow.fair.to_global(Vector3(3.7, 18.0, -1.6))
	assert_false(_barrow.get_world_3d().direct_space_state.intersect_point(query).is_empty())


func test_the_peddler_and_the_keeper_ride_with_her() -> void:
	var keeper: String = QuestCatalog.QUESTS[QuestCatalog.Quest.STOWAWAYS]["npc"]
	var peddler: String = ShopCatalog.SHOPS[ShopCatalog.Shop.PEDDLER]["keeper"]

	assert_not_null(_barrow.fair.get_node_or_null(keeper))
	assert_not_null(_barrow.fair.get_node_or_null(peddler))


func test_a_blow_on_her_side_makes_her_groan_once() -> void:
	var hull: BarrowHide = _barrow.body.hull
	var side: Vector3 = hull.global_transform * Vector3(10.0, 5.0, 0.0)

	watch_signals(hull)
	Destruction.strike(Impact.new(side, Vector3.LEFT, 1.0, 60.0), _rider)
	assert_signal_emitted(hull, "struck")
	assert_gt(_barrow._groan_wait, 0.0)


## O herói vai junto, de longe do casco: ela só muda de pose a cada quadro com ele perto.
func _come_near() -> void:
	var here: Vector2 = _barrow.whereabouts()

	_rider.global_position = Vector3(here.x + 60.0, 0.0, here.y)


func _foot_spot(leg: BarrowGait.Leg, travelled: float, stride: float) -> Vector2:
	var step: Vector2 = BarrowGait.step_at(leg, travelled, stride)
	var here: Vector2 = _barrow.road.point_at(BarrowGait.plant_at(leg, step.x, stride))

	return here.lerp(_barrow.road.point_at(BarrowGait.plant_at(leg, step.x + 1.0, stride)), step.y)


## Onde a pata vai pousar a seguir.
func _foot_ahead(leg: BarrowGait.Leg) -> Vector3:
	var step: float = BarrowGait.step_at(leg, _barrow.moment.travelled, _barrow.body.stride).x

	return (_barrow._sole_at(leg, step + 1.0) as Transform3D).origin + Vector3.UP * 0.05


static func _floor() -> StaticBody3D:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)

	return ground


func _run_raid(seconds: float, is_aboard: bool) -> void:
	for _tick in int(seconds * 10.0):
		_barrow.raid.follow(0.1, _barrow.moment, 1.0, true, is_aboard)


func _ride(ticks: int) -> void:
	for _tick in ticks:
		_clock += TICK
		await get_tree().physics_frame
		_rider.velocity = Vector3(0.0, _rider.velocity.y - 9.8 * TICK, 0.0)
		_rider.move_and_slide()


func _on_her(at: Vector3) -> Vector3:
	return _barrow.body.hull.global_transform.affine_inverse() * at


static func _capsule() -> CollisionShape3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()

	capsule.radius = 0.3
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3.UP * 0.85

	return shape


func test_ticks_hang_from_her_belly_while_she_walks_and_drop_on_who_goes_under() -> void:
	var tick: Creature
	var mind: ShelltickTactics
	var hull: Transform3D

	_clock = START + 260.0
	_come_near()
	_barrow._physics_process(TICK)
	assert_not_null(_barrow.ticks.riders, "ela pegou os do trecho")
	tick = _barrow.ticks.riders.ticks()[0]
	mind = tick.tactics as ShelltickTactics
	_barrow.ticks.riders._physics_process(TICK)
	hull = _barrow.body.hull.global_transform
	assert_almost_eq(
		tick.global_position.distance_to(hull * BarrowTicks.SEATS[0] * Vector3(1, 0, 1)), 0.0, 0.3
	)
	assert_gt(mind.perch, ShelltickTactics.CEILING.x, "alto o bastante para se passar embaixo")
	_rider.global_position = tick.global_position + Vector3(0.8, 0.0, 0.0)
	await wait_seconds(0.3)
	assert_eq(mind.step, ShelltickTactics.Step.DROP)
