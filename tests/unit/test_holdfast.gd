extends GutTest
## Holdfast: da estrada à praça o caminho é livre, as casas assentam no patamar e abrem para algum
## lugar, a escada leva da vila ao mirante sem buraco nem trava, a raiz atravessa a garganta, os
## barcos têm água debaixo deles e nenhum bando nasce ali.

const PLAYER_MASK: int = Destruction.WORLD_LAYER
const BODY_RADIUS: float = 0.4
const BODY_HEIGHT: float = 1.8
const LEVEL: float = HoldfastGround.TOP
const STEEPEST: float = 0.8

static var _terrain: WildsTerrain

var _place: Holdfast
var _plan: Dictionary


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_place = Holdfast.new(_terrain.height_at, null, null)
	_plan = JSON.parse_string(FileAccess.get_file_as_string(Holdfast.PLAN_PATH))
	add_child(_place)
	await wait_physics_frames(3)


func after_all() -> void:
	_place.free()
	_terrain = null


func test_every_path_is_a_walk_free_and_dry() -> void:
	for path in HoldfastGround.paths:
		var steep: Array[Vector2] = []
		var blocked: Array[Vector2] = []
		var wet: Array[Vector2] = []

		for step in path.size() - 1:
			var parts: int = ceili(path[step].distance_to(path[step + 1]))

			for part in parts:
				var here: Vector2 = path[step].lerp(path[step + 1], float(part) / parts)
				var ahead: Vector2 = here + (path[step + 1] - path[step]).normalized()

				if absf(_ground(ahead) - _ground(here)) > STEEPEST:
					steep.append(here.snapped(Vector2.ONE * 0.1))

				if _is_blocked(_place.spot(here.x, here.y) + Vector3.UP * 0.25):
					blocked.append(here.snapped(Vector2.ONE * 0.1))

				if _terrain.is_water_at(_place.position.x + here.x, _place.position.z + here.y):
					wet.append(here.snapped(Vector2.ONE * 0.1))

		assert_eq(str(steep), "[]", "íngreme")
		assert_eq(str(blocked), "[]", "no meio do caminho")
		assert_eq(str(wet), "[]", "molhado")


func test_the_houses_sit_on_the_ground_and_open_onto_somewhere() -> void:
	for index in _place.houses.size():
		var house: Node3D = _place.houses[index]
		var named: String = "%s %d" % [Holdfast.HOUSES[index][0], index]
		var door: Vector3 = house.transform * Vector3(0.0, 0.0, 1.7)

		for corner: Vector3 in [Vector3(-2.6, 0.0, 0.3), Vector3(2.6, 0.0, 0.3)]:
			var at: Vector3 = house.transform * corner

			assert_almost_eq(_ground(Vector2(at.x, at.z)), at.y + LEVEL, 0.5, named)

		assert_false(_is_blocked(door + Vector3.UP * 0.35), "%s em %s" % [named, door])


func test_the_stair_climbs_from_the_village_to_the_iron() -> void:
	var way: Array[Vector3] = _marks("climb", "way")
	var holes: Array[Vector3] = []
	var blocked: Array[Vector3] = []

	assert_almost_eq(way[0].y + LEVEL, _ground(Vector2(way[0].x, way[0].z)), 0.5, "pé")
	assert_gt(way[-1].y, 58.0, "alto")

	for at in way:
		if absf(_floor_under(at + Vector3.UP) - at.y) > 0.35:
			holes.append(at)

		if _is_blocked(at + Vector3.UP * 0.3):
			blocked.append(at)

	assert_eq(str(holes), "[]", "sem chão")
	assert_eq(str(blocked), "[]", "sem passagem")

	for kind: String in ["landings", "lookout"]:
		for at in _marks("climb", kind):
			assert_almost_eq(_floor_under(at + Vector3.UP), at.y, 0.35, kind)
			assert_false(_is_blocked(at + Vector3.UP * 0.3), kind)


func test_the_root_bridges_the_gorge() -> void:
	var way: Array[Vector3] = _marks("root_bridge", "way")

	for at in way:
		assert_almost_eq(_floor_under(at + Vector3.UP), at.y, 0.4)
		assert_false(_is_blocked(at + Vector3.UP * 0.35))

	assert_gt(way[1].y + LEVEL - _ground(Vector2(way[1].x, way[1].z)), 18.0, "o vão")

	for end: Vector3 in [way[0], way[-1]]:
		assert_almost_eq(_ground(Vector2(end.x, end.z)), end.y + LEVEL, 1.0, "da terra à raiz")


func test_the_hollow_is_open_and_the_iron_answers() -> void:
	for south: float in [-12.0, -9.6]:
		assert_false(_is_blocked(Vector3(0.0, 0.3, south)), "a boca do oco: %s" % south)

	_place.ear.used.emit()
	assert_true(_place.words.visible)

	var first: String = _place.words.text

	_place._hush()
	_place.ear.used.emit()
	assert_ne(_place.words.text, first, "cada vez diz outra coisa")
	_place._hush()


func test_the_water_runs_from_the_spring_to_the_lagoon() -> void:
	var rivers: WildsRivers = _terrain.rivers
	var last: float = INF

	for node in HoldfastGround.BROOK:
		var level: float = rivers.water_level(_world(Vector2(node.x, node.y)))

		assert_almost_eq(level, node.z, 0.35, "córrego em %s" % node)
		assert_lte(level, last + 0.01, "nunca sobe")
		last = level

	assert_almost_eq(rivers.water_level(_world(HoldfastGround.LAGOON)), HoldfastGround.WATER, 0.01)
	assert_almost_eq(
		_place.water.foot.y + LEVEL, HoldfastGround.WATER, 0.3, "a queda acaba na água"
	)
	assert_lt(
		_ground(Vector2(_place.water.foot.x, _place.water.foot.z)),
		HoldfastGround.WATER - 0.5,
		"e não na pedra"
	)


func test_the_boats_always_have_water_under_them() -> void:
	var shallow: Array[Vector3] = []

	for _step in 120:
		_place.boats._run[0] += _place.boats._round.get_baked_length() / 120.0
		_place.boats._run[0] = fposmod(_place.boats._run[0], _place.boats._round.get_baked_length())
		_place.boats._sail(0)

		var at: Vector3 = _place.boats.boats[0].position

		if _ground(Vector2(at.x, at.z)) > HoldfastGround.WATER - 0.6:
			shallow.append(at.snapped(Vector3.ONE * 0.1))

	assert_eq(str(shallow), "[]")


func test_no_band_and_no_tree_in_the_village() -> void:
	for spot: Vector2 in [Vector2.ZERO, Vector2(0.0, -55.0), Vector2(-57.0, 12.0)]:
		var there: Vector2 = HoldfastGround.TREE + spot

		assert_true(HoldfastGround.is_kept(there.x, there.y, 0.0), str(spot))

	# Da ponte e do píer ninguém acorda bicho (a foto de 24/12 tinha dois).
	for spot: Vector2 in [Vector2(96.0, 17.0), Vector2(150.0, 40.0), Vector2(118.0, -118.0)]:
		var there: Vector2 = HoldfastGround.TREE + spot

		assert_true(HoldfastGround.is_lived_in(there.x, there.y), str(spot))

	assert_false(HoldfastGround.is_kept(HoldfastGround.TREE.x - 200.0, HoldfastGround.TREE.y, 0.0))


func test_the_tree_grew_through_the_link() -> void:
	var frame: Transform3D = HoldfastTree.link_frame()
	var trunk: Vector3 = frame.affine_inverse() * Vector3(0.0, 27.0, 0.0)

	assert_almost_eq(frame.basis.determinant(), 1.0, 0.001, "sem espelho")
	assert_lt(absf(trunk.x), 5.0, "o tronco passa no meio do elo")
	assert_gt((frame * Vector3(0.0, 40.0, 0.0)).y, 52.0, "a ponta alta sobre a praça")
	assert_lt((frame * Vector3(0.0, 40.0, 0.0)).z, -20.0, "ao norte")


func _marks(piece: String, kind: String) -> Array[Vector3]:
	var found: Array[Vector3] = []

	for at: Array in _plan[piece][kind]:
		found.append(Vector3(at[0], at[1], at[2]))

	return found


func _world(spot: Vector2) -> Vector2:
	return HoldfastGround.TREE + spot


func _ground(spot: Vector2) -> float:
	return _terrain.height_at(_place.position.x + spot.x, _place.position.z + spot.y)


func _is_blocked(at: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()

	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	query.shape = body
	query.collision_mask = PLAYER_MASK
	query.transform.origin = _place.transform * (at + Vector3.UP * (BODY_HEIGHT * 0.5 + 0.1))

	return not _space().intersect_shape(query, 1).is_empty()


func _floor_under(at: Vector3) -> float:
	var from: Vector3 = _place.transform * at
	var hit: Dictionary = _space().intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, PLAYER_MASK)
	)

	return -INF if hit.is_empty() else (hit["position"] as Vector3).y - LEVEL


func _space() -> PhysicsDirectSpaceState3D:
	return _place.get_world_3d().direct_space_state
