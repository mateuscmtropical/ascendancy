extends GutTest
## Anchorfoot e a Anchor Wall: a estrada passa livre pelo povoado e pelo portão, as casas assentam
## nos patamares, as escadas sobem do chão aos sinos e os sinos abrem a sala.

const PLAYER_MASK: int = Destruction.WORLD_LAYER
const BODY_RADIUS: float = 0.4
const BODY_HEIGHT: float = 1.8
const TALLEST_STEP: float = 0.6
const LEVEL: float = AnchorGround.LEVEL
const SAVE: String = "user://test_anchorfoot.cfg"

static var _terrain: WildsTerrain

var _place: Anchorfoot
var _path: String


func before_all() -> void:
	_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(SAVE)
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_place = Anchorfoot.new(_terrain.height_at, null, null)
	_place.folk.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_place)
	await wait_physics_frames(3)


func after_all() -> void:
	DirAccess.remove_absolute(SAVE)
	BossLedger.path = _path
	_place.free()
	_terrain = null


func test_the_axes_of_the_place_go_and_come_back() -> void:
	var there: Vector2 = AnchorGround.to_world(Vector2(21.0, 64.0))
	var frame: Vector3 = AnchorGround.frame() * Vector3(21.0, 0.0, 64.0)

	assert_almost_eq(
		AnchorGround.to_local(there.x, there.y), Vector2(21.0, 64.0), Vector2.ONE * 0.01
	)
	assert_almost_eq(Vector2(frame.x, frame.z), there, Vector2.ONE * 0.01)


func test_the_road_climbs_free_through_the_village_and_the_gate() -> void:
	var blocked: Array[float] = []
	var steps: Array[float] = []
	var last: float = _ground(AnchorGround.road_at(172.0).x, 172.0)

	for step in range(172 * 2, -60 * 2, -1):
		var z: float = step * 0.5
		var x: float = AnchorGround.road_at(z).x
		var high: float = _ground(x, z)

		if absf(high - last) > TALLEST_STEP * 0.5:
			steps.append(z)

		for side: float in [-3.0, 0.0, 3.0]:
			if _is_blocked(Vector3(x + side, high - LEVEL, z)):
				blocked.append(z)

		last = high

	assert_eq(str(steps), "[]", "a estrada sobe sem degrau")
	assert_eq(str(blocked), "[]", "nada no meio da estrada")


func test_every_house_sits_on_its_terrace() -> void:
	for index in Anchorfoot.HOUSES.size():
		var house: Node3D = _place.houses[index]

		for corner: Vector3 in [
			Vector3(-2.8, 0.0, 0.5),
			Vector3(2.8, 0.0, 0.5),
			Vector3(-2.8, 0.0, -5.0),
			Vector3(2.8, 0.0, -5.0)
		]:
			var at: Vector3 = house.transform * corner
			var name_here: String = "%s %d %s" % [Anchorfoot.HOUSES[index][0], index, corner]

			assert_almost_eq(_ground(at.x, at.z), at.y + LEVEL, 0.5, name_here)


func test_one_can_stand_in_front_of_every_door() -> void:
	for index in _place.houses.size():
		var at: Vector3 = _place.houses[index].transform * Vector3(0.0, 0.0, 1.4)

		assert_false(_is_blocked(at + Vector3.UP * 0.35), "%d em %s" % [index, at])


func test_the_long_stairs_join_two_terraces() -> void:
	for stair in Anchorfoot.STAIRS:
		var top: float = stair.y - Anchorfoot.STAIR_RUN
		var missing: Array[float] = []

		assert_almost_eq(_ground(stair.x, stair.y + 1.0), stair.z, 1.3, "pé")
		assert_almost_eq(
			maxf(
				_ground(stair.x, top - 1.0), _floor_under(Vector3(stair.x, 60.0, top - 1.0)) + LEVEL
			),
			stair.z + Anchorfoot.STAIR_CLIMB,
			0.45,
			"topo"
		)

		for part in 20:
			var share: float = (part + 0.5) / 20.0
			var at: Vector3 = Vector3(
				stair.x,
				stair.z - LEVEL + Anchorfoot.STAIR_CLIMB * share,
				stair.y - Anchorfoot.STAIR_RUN * share
			)

			if (
				absf(_floor_under(at + Vector3.UP) - at.y) > 0.4
				or _is_blocked(at + Vector3.UP * 0.5)
			):
				missing.append(share)

		assert_eq(str(missing), "[]", "escada em %s" % stair)


func test_the_towers_lead_from_the_square_to_the_bells() -> void:
	# x e z do meio, altura de baixo e de cima; as duas acabam viradas para a muralha.
	for tower: Array in [[-46.0, 6.5, 0.0, 34.0], [46.0, 2.2, 34.0, 90.0]]:
		var turn: float = (tower[3] - tower[2]) / 0.4 / 5.225
		var missing: Array[float] = []

		for part in range(1, 120):
			var share: float = part / 120.0
			var angle: float = PI * 0.5 - turn * (1.0 - share)
			var high: float = lerpf(tower[2], tower[3], share)
			var at: Vector3 = Vector3(
				tower[0] + cos(angle) * 5.2, high, tower[1] - sin(angle) * 5.2
			)

			if absf(_floor_under(at + Vector3.UP * 0.7) - at.y) > 0.4:
				missing.append(share)

		assert_eq(str(missing), "[]", str(tower))

	# Da torre da esquerda ao passeio, atrás da argola, até a da direita; e do alto dela aos sinos.
	var walk: Array[Vector3] = []

	for x in range(-45, 45):
		walk.append(Vector3(x, 34.0, -1.9 if absi(x) in range(20, 36) else -2.7))

	for x in range(-46, 46):
		walk.append(Vector3(x, 90.0, -10.6))

	assert_eq(str(walk.filter(_has_no_floor)), "[]", "sem buraco")
	assert_eq(
		str(walk.filter(func(at: Vector3) -> bool: return _is_blocked(at + Vector3.UP * 0.2))),
		"[]",
		"nada no caminho"
	)


func test_the_bells_open_the_room_only_in_order() -> void:
	var bells: AnchorBells = AnchorBells.new(Anchorfoot.MODELS)

	watch_signals(bells)

	for index: int in [0, 2, 1, 0, 1]:
		bells.ring(index)

	assert_signal_not_emitted(bells, "solved")
	assert_eq(bells.rung(), 2)
	bells.ring(2)
	assert_signal_emitted(bells, "solved")
	bells.free()

	# Noutra sessão a sala já está aberta.
	var later: Anchorfoot = Anchorfoot.new(_terrain.height_at, null, null)

	assert_true(later.bells.is_solved)
	assert_almost_eq(later.door.position.y, Anchorfoot.DOOR_AT.y - Anchorfoot.DOOR_SINKS, 0.01)
	later.free()
	DirAccess.remove_absolute(SAVE)


func test_the_banners_tell_the_order_of_the_bells() -> void:
	# tools_src/anchor_wall.py: BANNERS, o x de cada um e quantos elos ele mostra.
	var text: String = FileAccess.get_file_as_string("res://tools_src/anchor_wall.py")

	assert_string_contains(text, "BANNERS = ((-30.0, 2), (0.0, 3), (30.0, 1))")
	assert_eq(AnchorBells.ORDER, [30.0, -30.0, 0.0] as Array[float])


func test_the_chain_hangs_clear_over_the_roofs_and_each_link_holds_the_next() -> void:
	var links: Array[Transform3D] = Anchorfoot.links()

	for index in links.size() - 1:
		var away: Vector3 = links[index + 1].origin - links[index].origin

		assert_almost_eq(away.length(), Anchorfoot.LINK_STEP, 0.01)
		assert_almost_eq(absf(links[index].basis.x.dot(links[index + 1].basis.x)), 0.0, 0.01)

	assert_gt(links[0].origin.y - 43.5, 45.0)
	assert_gt(links[-1].origin.y, 700.0, "some no céu")


func test_no_tree_and_no_band_in_the_village() -> void:
	for spot: Vector2 in [Vector2(0.0, 20.0), Vector2(-30.0, 60.0), Vector2(20.0, 110.0)]:
		var there: Vector2 = AnchorGround.to_world(spot)

		assert_true(_terrain.is_road_at(there.x, there.y), str(spot))

	var away: Vector2 = AnchorGround.to_world(Vector2(0.0, 260.0))

	assert_false(AnchorGround.is_kept(away.x, away.y, 12.0))


func test_the_rocks_lean_on_the_ravine_and_leave_the_village_free() -> void:
	var rocks: Array[GorgeRocks.Rock] = AnchorRocks.rocks_on(_terrain.height_at)

	assert_gt(rocks.size(), 40, "os dois lados da ravina")

	for rock in rocks:
		var at: Vector3 = rock.where.origin
		var wide: float = GorgeRocks.WIDE[rock.kind] * rock.where.basis.get_scale().x

		assert_lt(at.y, _ground(at.x, at.z), "o pé enterrado")
		assert_gt(absf(at.x - AnchorGround.road_at(at.z).x), AnchorGround.ROAD_HALF, "estrada")

		for house in _place.houses:
			var near: float = Vector2(at.x - house.position.x, at.z - house.position.z).length()

			assert_gt(near, minf(wide, 5.0), "%s em %s" % [house.name, at])


func test_the_mist_fills_the_ravine_at_dawn_and_goes_with_the_sun() -> void:
	var sky: DayNightCycle = DayNightCycle.new()
	var mist: GroundMist = GroundMist.new(
		PackedVector3Array([Vector3.ZERO]), Vector2(40.0, 12.0), 0.4, sky
	)

	assert_eq(mist.amount_at(0.98), 1.0, "antes do sol")
	assert_eq(mist.amount_at(0.03), 1.0, "manhã")
	assert_between(mist.amount_at(0.09), 0.1, 0.9, "sumindo")
	assert_eq(mist.amount_at(0.2), 0.0, "dia")
	assert_eq(mist.amount_at(0.7), 0.0, "noite")
	mist.free()
	sky.free()


func _ground(right: float, front: float) -> float:
	var there: Vector2 = AnchorGround.to_world(Vector2(right, front))

	return _terrain.height_at(there.x, there.y)


## at nos eixos do lugar.
func _is_blocked(at: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()

	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	query.shape = body
	query.collision_mask = PLAYER_MASK
	query.transform.origin = _place.transform * (at + Vector3.UP * (BODY_HEIGHT * 0.5 + 0.15))

	return not _space().intersect_shape(query, 1).is_empty()


func _has_no_floor(at: Vector3) -> bool:
	return absf(_floor_under(at + Vector3.UP) - at.y) > 0.3


## A altura (nos eixos do lugar) do que há de sólido por baixo.
func _floor_under(at: Vector3) -> float:
	var from: Vector3 = _place.transform * at
	var hit: Dictionary = _space().intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, PLAYER_MASK)
	)

	return -INF if hit.is_empty() else (hit["position"] as Vector3).y - LEVEL


func _space() -> PhysicsDirectSpaceState3D:
	return _place.get_world_3d().direct_space_state
