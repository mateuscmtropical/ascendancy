extends GutTest
## Spirewick: a planta redonda em roda da Agulha (world/wilds_spire_plan.gd), a escada que se sobe
## por fora dela, as janelas que acendem em ordem e a chama levada da Primeira Vela ao Pavio
## (features/town/spire_flame.gd), que fica guardada.

const SEED: int = Wilds.DEFAULT_SEED
const SAVE: String = "user://test_spirewick.cfg"
## Do começo da escada em voltas (START e TURNS de tools_src/spire_tower.py).
const START: float = 288.0
const TURNS: float = 4.5

static var _terrain: WildsTerrain

var _place: WildsPlace
var _layout: WildsSpireLayout
var _kept_path: String
var _hero: Node3D


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)


func before_each() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	_place = WildsSpirePlan.place_among(_terrain.clearing.pads.places)
	_layout = _place.layout as WildsSpireLayout
	_hero = Node3D.new()
	add_child_autofree(_hero)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	BossLedger.path = _kept_path


func test_the_city_is_full_and_nothing_stands_on_anything() -> void:
	assert_gt(_layout.houses.size(), 150)
	assert_eq(_place.levels.size(), 1, "one flat floor round the Spire")

	for index in _layout.houses.size():
		var lot: WildsPlaceLot = _layout.houses[index]

		for other in range(index + 1, _layout.houses.size()):
			if lot.center.distance_to(_layout.houses[other].center) < 20.0:
				assert_false(lot.overlaps(_layout.houses[other]), "%d on %d" % [index, other])

		for point in lot.outline():
			if _layout.street_distance(point) < 0.0:
				fail_test("house %d stands in the street" % index)


func test_every_kind_of_house_is_used_and_has_its_far_shape() -> void:
	for part: int in WildsSpireParts.HOMES:
		var spec: Dictionary = WildsPlaceParts.spec_of(part)

		assert_true(_layout.house_parts.has(part), WildsPlaceParts.name_of(part))
		assert_true(ResourceLoader.exists(spec["model"]))
		assert_true(ResourceLoader.exists(spec["close"]))
		assert_gt(WildsPlaceModels.far_mesh_of(part).get_faces().size(), 60)


func test_the_round_wall_is_closed_except_for_its_gates() -> void:
	var runs: Array = _layout.pieces.filter(
		func(piece: Array) -> bool: return piece[0] == WildsSpireParts.Part.WALL_RUN
	)
	var open: int = 0

	for degree in 720:
		var spot: Vector2 = (
			_place.center + Vector2.from_angle(TAU * degree / 720.0) * WildsSpirePlan.WALL
		)

		if not runs.any(
			func(run: Array) -> bool: return (run[1] as Vector2).distance_to(spot) < 6.4
		):
			open += 1

	assert_between(open, 24, 48, "four gaps of 19 m, a step is 1.8 m")


func test_the_road_goes_through_every_gate_to_the_plaza() -> void:
	for quarter in 4:
		var way: Vector2 = Vector2.from_angle(PI * 0.5 * quarter)

		for out in range(24, 230, 3):
			assert_lt(_layout.street_distance(_place.center + way * out), 0.0, "at %d m" % out)


func test_the_chunks_get_the_pieces_of_the_plan() -> void:
	var spot: Vector2 = _place.center + Vector2(70.0, 20.0)
	var chunk: WildsChunk = WildsChunkBuilder.build(
		_terrain, Vector2i((spot / WildsChunk.SIZE).floor())
	)
	var parts: Array = chunk.places.keys()

	assert_not_null(chunk.street_map)
	assert_true(parts.any(func(part: int) -> bool: return WildsSpireParts.HOMES.has(part)))
	assert_true(parts.has(WildsPlaceParts.Part.LAMP_POST))


func test_the_stair_can_be_walked_from_the_square_to_the_bells() -> void:
	var spire: Node3D = BuiltPiece.raise(Spirewick.MODELS, "spire")
	var space: PhysicsDirectSpaceState3D
	var holes: PackedStringArray = PackedStringArray()

	add_child_autofree(spire)
	await wait_physics_frames(3)
	space = spire.get_world_3d().direct_space_state

	for step in range(4, 200):
		var share: float = step / 200.0
		var height: float = SpireFlame.TOP * share
		var turn: float = deg_to_rad(START + 360.0 * TURNS * share)
		var out: float = Spirewick.radius_at(height) + 1.35
		var above: Vector3 = Vector3(cos(turn) * out, height + 1.9, -sin(turn) * out)
		var hit: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 2.6)
		)

		if hit.is_empty() or absf(hit["position"].y - height) > 0.35:
			holes.append("%.2f" % share)

	assert_eq(holes.size(), 0, "no floor at " + ", ".join(holes))


func test_the_windows_wake_in_order_and_the_wick_waits_for_its_flame() -> void:
	var lights: SpireLights = SpireLights.new(null)

	add_child_autofree(lights)
	assert_eq(lights.wanted(0.0), 0.0)
	assert_between(lights.wanted(0.5), 0.3, 0.7)
	assert_lt(lights.wanted(1.0), 1.0, "the last window stays dark")
	lights.carry_to(0.4)
	assert_gt(lights.wanted(0.0), 0.35, "lit by whoever walks by with the flame, even by day")
	lights.is_wick_lit = true
	assert_gt(lights.wanted(1.0), 1.0)


func test_the_flame_goes_out_off_the_stair() -> void:
	var flame: SpireFlame = SpireFlame.new(_hero)

	add_child_autofree(flame)
	flame.take.use()
	assert_true(flame.is_carried)
	_hero.position = Vector3(Spirewick.radius_at(30.0) + 1.4, 30.0, 0.0)
	flame._process(0.5)
	flame._process(0.5)
	assert_true(flame.is_carried, "on the stair it holds")
	_hero.position = Vector3(30.0, 30.0, 0.0)
	flame._process(0.5)
	flame._process(0.5)
	assert_false(flame.is_carried, "in the air the wind takes it")
	assert_false(flame.take.is_used, "and another can be taken")


func test_the_wick_once_lit_stays_lit() -> void:
	var flame: SpireFlame = SpireFlame.new(_hero)

	add_child_autofree(flame)
	flame.light_the_wick()
	assert_false(flame.is_lit, "not without a flame")
	watch_signals(flame)
	flame.take.use()
	flame.give.use()
	assert_true(flame.is_lit)
	assert_signal_emitted(flame, "lit")
	assert_true(SpireFlame.was_lit(), "kept on disk")


func test_the_people_work_inside_the_walls_and_wake_near_the_hero() -> void:
	var folk: SpireFolk
	var market: Vector2 = _place.center + WildsSpirePlan.square_at(WildsSpirePlan.MARKET)

	_hero.position = Vector3(market.x, _place.floor_at(market.x, market.y), market.y)
	folk = SpireFolk.new(_place, _hero)
	add_child_autofree(folk)
	assert_gt(folk.jobs.size(), 20)

	for _frame in 60:
		if folk.is_processing():
			folk._process(0.0)

	assert_gt(folk.members().size(), 12, "sellers, buyers and passers-by")

	for person: Node3D in folk.members():
		var away: float = Vector2(person.position.x, person.position.z).distance_to(_place.center)

		assert_lt(away, 226.0)


func test_the_wolves_answer_the_evening_bell() -> void:
	var strokes: Array[int] = []
	var vespers: SpireVespers = SpireVespers.new(
		null,
		_hero,
		func(count: int) -> float:
			strokes.append(count)
			return 0.0
	)

	add_child_autofree(vespers)
	watch_signals(vespers)
	vespers.pass_to(0.2)
	vespers.pass_to(0.7)
	assert_eq(strokes.size(), 0, "a jump of the clock tolls nothing")
	vespers.pass_to(0.749)
	vespers.pass_to(0.751)
	assert_eq(strokes, [SpireVespers.STROKES] as Array[int])
	await wait_for_signal(vespers.answered, 20.0)
	assert_signal_emitted(vespers, "answered")
	_hero.global_position = Vector3(900.0, 0.0, 0.0)
	vespers.pass_to(0.53)
	vespers.pass_to(0.545)
	assert_eq(strokes.size(), 1, "nobody near: no bell")
