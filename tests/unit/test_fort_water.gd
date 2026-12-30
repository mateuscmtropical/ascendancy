extends GutTest
## The water the bandits hold behind their fort: chained until Varric falls, then it runs along the
## channel, falls at the break and inside the wall, and stays that way.

const LEDGER: String = "user://test_fort_water.cfg"
const HEAD_ROOM: float = 1.9

static var _terrain: WildsTerrain

var _kept_path: String


func before_all() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = LEDGER
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func after_all() -> void:
	BossLedger.path = _kept_path


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))


func _new_water() -> FortWater:
	var water: FortWater = FortWater.new(LongArches.line_of("fort"), _terrain.height_at)

	add_child_autofree(water)
	water.set_process(false)

	return water


func test_only_the_captains_key_opens_it_and_it_stays_open() -> void:
	var water: FortWater = _new_water()

	water.sluice.give.use()
	water.flow(60.0)
	assert_false(water.sluice.is_open, "chained while Varric lives")
	assert_false(water.sluice.give.is_used, "it can be tried again")
	assert_eq(water.front, 0.0)
	BossLedger.record(FortWater.KEEPER)
	water.sluice.give.use()
	assert_true(water.sluice.is_open)
	water.flow(FortWater.SECONDS * 0.5)
	assert_between(water.front, 1.0, water.length - 1.0, "it takes its time")
	water.flow(FortWater.SECONDS)
	assert_true(water.has_arrived())

	var again: FortWater = _new_water()

	assert_true(again.has_arrived(), "kept for the next session")
	assert_gt(again.sluice.gate.position.y, HEAD_ROOM)


func test_it_does_not_count_for_the_water_of_eastwater() -> void:
	var log: QuestLog = QuestLog.new()

	add_child_autofree(log)
	log.accept(QuestCatalog.Quest.WATER)
	BossLedger.record(FortWater.KEEPER)
	_new_water().sluice.open()
	assert_eq(log.progress_of(QuestCatalog.Quest.WATER), 0)


func test_the_water_falls_on_the_ground_the_last_time_inside_the_wall() -> void:
	var water: FortWater = _new_water()
	var fort: WildsFortLayout

	for place in _terrain.clearing.pads.places:
		if place.layout is WildsFortLayout:
			fort = place.layout

	assert_eq(water.falls.size(), 2)

	for foot in water.falls:
		assert_almost_eq(foot.y, _terrain.height_at(foot.x, foot.z), 0.6)

	var last: Vector2 = Vector2(water.falls[1].x, water.falls[1].z)

	assert_lt(
		last.distance_to(fort.place.center), Vector2(4252.5, 775.0).distance_to(fort.place.center)
	)


func test_the_tank_leaves_the_mouth_of_the_channel_open() -> void:
	var water: FortWater = _new_water()
	var mouth: Vector3 = LongArches.line_of("fort").piers[0]
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

	body.radius = 0.35
	body.height = 1.8
	query.shape = body
	await wait_physics_frames(2)

	for step in 9:
		var spot: Vector3 = mouth + Vector3(4.0 - step * 0.5, 0.0, 1.1)

		spot.y = maxf(_terrain.height_at(spot.x, spot.z), mouth.y) + 1.05
		query.transform.origin = spot
		assert_eq(
			water.get_world_3d().direct_space_state.intersect_shape(query).size(), 0, str(spot)
		)
