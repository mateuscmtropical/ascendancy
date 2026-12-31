extends GutTest
## O Grande Lago: os trapiches saem da margem e chegam à água funda, a barca leva o herói de um ao
## outro e volta quando o sino chama, a que dorme abre o olho para quem passa, e a garça foge.

const STEP: float = 0.6
const SLACK: float = 0.4
const GAP: float = 0.45
const HANGS: float = 0.6

static var _terrain: WildsTerrain

var _hero: Node3D
var _lake: DrownedLink


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func after_all() -> void:
	_terrain = null


func before_each() -> void:
	_hero = add_child_autofree(Node3D.new())
	_hero.global_position = Vector3(0.0, 0.0, 3000.0)
	_lake = add_child_autofree(DrownedLink.new(_terrain, null, _hero))
	await wait_physics_frames(3)


func test_the_jetties_start_on_the_shore_and_end_over_deep_water() -> void:
	for jetty: Vector4 in [DrownedLink.NORTH, DrownedLink.SOUTH]:
		var foot: float = _lake._ground(jetty.x, jetty.y)
		var berth: Vector3 = DrownedLink.berth_of(jetty)

		assert_almost_eq(foot, DrownedLink.DECK, STEP, "one steps from the shore onto the planks")
		assert_lt(_lake._ground(berth.x, berth.z), -0.9, "the ferry floats")


func test_no_river_hangs_over_the_shore_and_none_cuts_the_island() -> void:
	var shore: Rect2 = Rect2(WildsGreatLake.CENTER - Vector2.ONE * 960.0, Vector2.ONE * 1920.0)
	var strips: PackedFloat32Array = _terrain.rivers.water_strips_in(shore)
	var hanging: Array[Vector2] = []
	var seen: int = 0
	var ponds: Array[Vector3] = _ponds_among(strips)

	for first in range(0, strips.size(), WildsRivers.STRIP_FLOATS):
		var spot: Vector2 = Vector2(strips[first], strips[first + 1])
		var out: float = spot.distance_to(WildsGreatLake.CENTER)

		if out < WildsGreatLake.RADIUS:
			assert_lt(strips[first + 6], _terrain.great_lake.water, "hidden under the lake")
		elif out < 960.0 and not ponds.any(_holds.bind(spot)):
			var aside: Vector2 = Vector2(strips[first + 8], strips[first + 9])
			var reach: float = strips[first + 4] * WildsRivers.BANK_REACH + 1.5
			var bank: float = maxf(
				_height_at(spot + aside * reach), _height_at(spot - aside * reach)
			)

			seen += 1

			if strips[first + 6] > bank + HANGS:
				hanging.append(spot)

	assert_gt(seen, 100)
	assert_eq(hanging.size(), 0, str(hanging))


func test_the_footbridge_goes_over_the_stream_from_bank_to_bank() -> void:
	var from: Vector2 = DrownedLink.BRIDGE_FROM
	var to: Vector2 = DrownedLink.BRIDGE_TO
	var last: float = _lake._ground(from.x, from.y)

	for step in 60:
		var spot: Vector2 = from.lerp(to, step / 59.0)
		var height: float = _floor_under(
			Vector3(spot.x, _lake._ground(from.x, from.y) + 1.0, spot.y)
		)
		var world: Vector2 = spot + WildsGreatLake.CENTER

		assert_between(height - last, -SLACK, SLACK)
		assert_gt(height + _lake.position.y, _terrain.water_level_at(world.x, world.y))
		last = height


func test_the_ferry_carries_the_hero_across_and_waits_for_him_to_leave() -> void:
	var ferry: LakeFerry = _lake.ferry
	var start: Vector3 = ferry.global_position

	_hero.global_position = ferry.to_global(Vector3(0.0, 0.7, 0.0))
	assert_true(ferry.is_aboard(_hero))
	_run(ferry, LakeFerry.BOARDING_SECONDS + 1.0)
	assert_true(ferry.is_moving)
	_run(ferry, 200.0)
	assert_false(ferry.is_moving)
	assert_eq(ferry.side, 1)
	assert_gt(ferry.global_position.distance_to(start), 400.0)
	_hero.global_position = ferry.to_global(Vector3(0.0, 0.7, 0.0))
	_run(ferry, 10.0)
	assert_false(ferry.is_moving, "he was not taken back")
	_hero.global_position = start + Vector3.UP * 5.0
	_run(ferry, 1.0)
	_lake.bells[0].used.emit()
	assert_true(ferry.is_moving, "the bell calls it back")
	_run(ferry, 200.0)
	assert_eq(ferry.side, 0)


func test_a_body_standing_on_the_deck_is_carried_by_the_physics() -> void:
	var ferry: LakeFerry = _lake.ferry
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	body.add_child(shape)
	add_child_autofree(body)
	body.global_position = ferry.to_global(Vector3(0.6, 0.8, 0.5))
	_lake.bells[1].used.emit()
	assert_true(ferry.is_moving)

	for frame in 480:
		await get_tree().physics_frame
		body.velocity = Vector3(0.0, body.velocity.y - 9.8 / 60.0, 0.0)
		body.move_and_slide()

	assert_gt(ferry.global_position.distance_to(ferry.stops[0]), 3.0, "well on its way")
	assert_true(ferry.is_aboard(body), "%s" % ferry.to_local(body.global_position))
	assert_almost_eq(ferry.to_local(body.global_position).z, 0.5, 0.8)


func test_one_walks_from_the_shore_to_the_deck_of_the_ferry() -> void:
	var jetty: Vector4 = DrownedLink.NORTH
	var berth: Vector3 = DrownedLink.berth_of(jetty)
	var last: float = _lake._ground(jetty.x, jetty.y)
	var z: float = jetty.y + 0.2

	while z < berth.z:
		var height: float = _floor_under(Vector3(jetty.x, 2.6, z))

		# A fresta entre o trapiche e a barca é menor que um passo.
		if height == -INF:
			height = _floor_under(Vector3(jetty.x, 2.6, z + GAP))

		assert_between(height - last, -SLACK, STEP, "z %.1f" % z)
		last = height
		z += 0.25


func test_the_sleeper_opens_an_eye_only_for_who_stands_before_her() -> void:
	var sleeper: LakeSleeper = _lake.sleeper

	_hero.global_position = sleeper.to_global(Vector3(0.0, 0.0, -9.0))
	sleeper._process(0.1)
	assert_false(sleeper.is_stirring, "not from behind")
	_hero.global_position = sleeper.to_global(Vector3(1.0, 0.0, 9.0))
	sleeper._process(0.1)
	assert_true(sleeper.is_stirring)


func test_the_heron_flies_off_when_the_hero_comes_near() -> void:
	var heron: LanternHeron = _lake.herons[0]

	assert_false(heron.is_away)
	_hero.global_position = heron.global_position + Vector3.RIGHT * 4.0
	await wait_process_frames(2)
	assert_true(heron.is_away)


func test_the_link_stands_sixty_meters_over_the_water_and_leaves_the_middle_free() -> void:
	var box: AABB = AABB(_lake.link.position, Vector3.ZERO)

	for mesh: MeshInstance3D in _lake.link.find_children("Far", "MeshInstance3D", true, false):
		box = _lake.link.transform * mesh.get_aabb()

	assert_between(box.end.y, 55.0, 66.0)
	assert_lt(box.position.y, -10.0, "its foot is deep in the island")
	assert_gt(DrownedLink.CHEST_AT.length(), 35.0, "the boss has the middle of the island")


static func _run(ferry: LakeFerry, seconds: float) -> void:
	for step in int(seconds * 10.0):
		var before: Transform3D = ferry.global_transform
		var is_carried: bool = ferry.is_aboard(ferry._listener)

		ferry._physics_process(0.1)

		if is_carried:
			ferry._listener.global_position = (
				ferry.global_transform * (before.affine_inverse() * ferry._listener.global_position)
			)


func _floor_under(at: Vector3) -> float:
	var top: Vector3 = _lake.to_global(at)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		top, top + Vector3.DOWN * 9.0
	)
	var hit: Dictionary = _lake.get_world_3d().direct_space_state.intersect_ray(query)

	return -INF if hit.is_empty() else _lake.to_local(hit["position"]).y


static func _height_at(spot: Vector2) -> float:
	return _terrain.height_at(spot.x, spot.y)


## Os laguinhos em que os rios acabam (meio e alcance): neles o chão dos lados também é fundo.
static func _ponds_among(strips: PackedFloat32Array) -> Array[Vector3]:
	var found: Array[Vector3] = []

	for first in range(0, strips.size(), WildsRivers.STRIP_FLOATS):
		if strips[first] == strips[first + 2] and strips[first + 1] == strips[first + 3]:
			var reach: float = strips[first + 4] * WildsRivers.BANK_REACH

			found.append(Vector3(strips[first], strips[first + 1], reach))

	return found


static func _holds(pond: Vector3, spot: Vector2) -> bool:
	return Vector2(pond.x, pond.y).distance_to(spot) < pond.z + 4.0


func test_call_lifts_the_muzzle_and_releases_to_the_original_pose() -> void:
	var sleeper := _lake.sleeper
	sleeper.risen = 1.0
	var quiet := sleeper.head.transform
	sleeper._jaw.rotation.x = LakeSleeper.JAW_OPEN
	sleeper._pose()
	assert_gt(sleeper.head.position.y, quiet.origin.y)
	assert_gt(sleeper.head.basis.z.y, quiet.basis.z.y)
	sleeper._jaw.rotation.x = LakeSleeper.JAW_SHUT
	sleeper._pose()
	assert_true(sleeper.head.transform.is_equal_approx(quiet))
	sleeper.risen = 0.0
	for index in sleeper.rings.size():
		assert_eq(sleeper.rings[index].position, LakeSleeper._laid_at(index))
