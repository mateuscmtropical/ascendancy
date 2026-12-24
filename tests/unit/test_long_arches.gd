extends GutTest
## Os Arcos Longos: a linha alta vai do canal quebrado de Glasshaven até a torre da queda, a baixa
## dali até Eastwater e o ramo até o posto do meio; nenhum pilar fica numa estrada; anda-se no
## canal, nas pontes de corda e nas escadas; o pulo entre pontas cabe no do herói; e nada de planta
## alta debaixo.

const PLAYER_MASK: int = 1
const STEP: float = 1.0
const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 1.6
## O pulo correndo do herói: 8,2 m/s por 0,59 s (PlayerController).
const RUNNING_JUMP: float = 4.8
const EASTWATER: Vector2 = Vector2(3170.0, 2390.0)
const MIDDLE_POST: Vector2 = Vector2(1860.0, -1785.0)

static var _terrain: WildsTerrain

var _arches: ArchesView
var _upper: LongArches.Line


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_arches = ArchesView.new(_terrain.height_at, null, null)
	_upper = LongArches.line_of("upper")
	add_child(_arches)


func after_all() -> void:
	_arches.free()


func test_the_lines_join_the_city_the_towers_eastwater_and_the_post() -> void:
	var gate: float = _terrain.height_at(GlasshavenSite.GATE.x, GlasshavenSite.GATE.y)
	var low: LongArches.Line = LongArches.line_of("low")
	var branch: LongArches.Line = LongArches.line_of("branch")
	var widest: float = 0.0

	for line in LongArches.lines:
		assert_eq(line.bays.length(), line.piers.size() - 1, line.name)

		for index in line.piers.size() - 1:
			var way: Vector3 = line.piers[index + 1] - line.piers[index]

			widest = maxf(widest, absf(Vector2(way.x, way.z).length() - LongArches.BAY))

	assert_almost_eq(_upper.piers[0].y, gate + LongArches.CHANNEL, 0.1, "na altura do da cidade")
	assert_almost_eq(
		_flat(_upper.piers[0]).distance_to(ArchesView.CITY_END),
		ArchesView.FOOTBRIDGE + ArchesView.TORN - 0.5,
		0.1,
		"a passarela chega à ponta rasgada"
	)
	assert_lt(widest, 0.08, "os vãos têm o tamanho da peça")
	assert_lt(_flat(low.piers[0]).distance_to(_flat(_upper.piers[-1])), 0.1)
	assert_lt(_flat(branch.piers[0]).distance_to(_flat(_upper.piers[LongArches.beacon])), 0.1)
	assert_lt(_flat(low.piers[-1]).distance_to(EASTWATER), 220.0)
	assert_lt(_flat(branch.piers[-1]).distance_to(MIDDLE_POST), 200.0)


func test_no_pier_stands_on_a_road() -> void:
	var blocked: Array[String] = []

	for line in LongArches.lines:
		for index in line.piers.size():
			var beside: String = (
				(line.bays[index - 1] if index > 0 else "x")
				+ (line.bays[index] if index < line.bays.length() else "x")
			)
			var pier: Vector3 = line.piers[index]

			if beside == "xx" or beside == "W-" or beside[1] == "-":
				continue

			if _terrain.clearing.trails.edge_at(pier.x, pier.z) < 1.0:
				blocked.append("%s %d" % [line.name, index])

	assert_eq(str(blocked), "[]")


func test_a_leap_is_shorter_than_a_running_jump() -> void:
	assert_lt(LongArches.BAY - ArchesSection.LEAP * 2.0, RUNNING_JUMP - 0.5)

	for line in LongArches.lines:
		for index in line.bays.length():
			if line.bays[index] == "S":
				assert_true(
					Array(line.stairs).any(
						func(stair: int) -> bool: return absi(stair - index) < 24
					),
					"%s %d: quem cai tem escada perto" % [line.name, index]
				)


func test_one_walks_from_the_city_over_the_gorge_and_through_the_cut() -> void:
	var line: Array[Vector3] = []
	var start: Vector3 = Vector3(ArchesView.CITY_END.x, _upper.piers[0].y, ArchesView.CITY_END.y)
	var end: int = mini(_upper.bays.find("S"), LongArches.beacon - 1)

	for step in range(1, int(start.distance_to(_upper.piers[0]))):
		line.append(start.move_toward(_upper.piers[0], step))

	# O trecho caído (F) desce ao chão: tem o teste dele.
	for index in end:
		if not _is_fallen(_upper, index):
			line.append_array(_channel_from(_upper, index, index + 1))

	assert_gt(end, 150, "a primeira quebra que pede pulo fica depois da serra")
	await _open_along(line)
	assert_eq(str(line.filter(_has_no_floor)), "[]")
	assert_eq(str(line.filter(_is_blocked)), "[]")


func test_the_fallen_stretch_goes_down_to_the_ground_and_up_again() -> void:
	var from: int = _upper.bays.find("F")
	var line: Array[Vector3] = _channel_from(_upper, from, from + 4)

	assert_gt(from, 0)
	await _open_along(line)

	var last: float = _floor_under(line[0] + Vector3.UP)

	for spot in line:
		var high: float = maxf(
			_floor_under(spot + Vector3.UP * 2.0), _terrain.height_at(spot.x, spot.z)
		)

		assert_lt(absf(high - last), 1.35, "sem degrau de mais de um pulo em %s" % spot)
		last = high


func test_the_stairs_climb_from_the_ground_into_the_channel() -> void:
	for line in LongArches.lines:
		for index in line.stairs:
			var here: Transform3D = ArchesSection.stand(line, index)
			var ground: float = _terrain.height_at(here.origin.x, here.origin.z)
			var turns: int = ceili((here.origin.y + 1.0 - ground) / ArchesSection.FLIGHT)

			await _open_along([here.origin])

			for turn in turns:
				var low: Vector3 = here * Vector3(1.85, 0.0, -3.8)

				low.y = (
					here.origin.y + ArchesSection.STAIR_TOP - ArchesSection.FLIGHT * (turn + 0.5)
				)

				if low.y > ground + 0.5:
					assert_almost_eq(_floor_under(low + Vector3.UP * 0.6), low.y, 0.1)


func test_the_towers_have_a_way_up() -> void:
	_arches.open_all(_arches.beacon.position)
	_arches.open_all(_arches.fall.position)
	await wait_physics_frames(3)

	for tower: Array in [[_arches.beacon, 24.0, 0.0, 15.0], [_arches.fall, 32.0, -18.0, 0.0]]:
		var body: Node3D = tower[0]
		var turn: float = rad_to_deg((tower[3] - tower[2]) / 0.4 / 5.225)
		var missing: Array[float] = []

		for part in range(2, 39):
			var share: float = part / 40.0
			var angle: float = deg_to_rad(tower[1] + turn * share)
			var high: float = lerpf(tower[2], tower[3], share)
			var spot: Vector3 = body.transform * Vector3(cos(angle) * 5.2, high, -sin(angle) * 5.2)

			if absf(_floor_under(spot + Vector3.UP * 0.7) - spot.y) > 0.4:
				missing.append(share)

		assert_eq(str(missing), "[]", str(body.name))


func test_every_chest_stands_on_a_floor_and_can_be_reached_from_the_front() -> void:
	for chest in _arches.finds.chests:
		_arches.open_all(chest.position)

	await wait_physics_frames(3)

	for chest in _arches.finds.chests:
		var front: Vector3 = chest.position + chest.basis.z * 1.1
		var is_spring: bool = absf(chest.position.y - ArchesGround.CUT_FLOOR) < 0.01

		if not is_spring:
			assert_almost_eq(_floor_under(front + Vector3.UP), chest.position.y, 0.2, str(chest))


func test_the_rocks_leave_the_arches_the_bridge_and_the_path_free() -> void:
	var rocks: Array[GorgeRocks.Rock] = GorgeRocks.rocks_on(_terrain.height_at)
	var on_path: int = 0
	var in_cut: int = 0

	for rock in rocks:
		var at: Vector3 = rock.where.origin
		var size: float = rock.where.basis.get_scale().x

		if at.y > ArchesGround.CUT_FLOOR - 8.0:
			var gap: float = absf(at.x - ArchesGround.cut_at(at.z).x) - 3.0 * size

			in_cut += 1
			on_path += int(gap < ArchesGround.PATH)

	assert_gt(rocks.size() - in_cut, 60, "a garganta tem rocha")
	assert_gt(in_cut, 20, "o corte tem rocha")
	assert_eq(on_path, 0, "a trilha do corte está livre")


func test_the_watch_road_crosses_the_gorge_on_its_bridge() -> void:
	var start: Vector3 = ArchesGround.BRIDGE[0]
	var end: Vector3 = ArchesGround.BRIDGE[1]
	var deepest: float = 0.0
	var steps: int = int(start.distance_to(end))

	await wait_physics_frames(3)

	for step in range(2, steps - 1):
		var spot: Vector3 = start.lerp(end, float(step) / steps)
		var ground: float = _terrain.height_at(spot.x, spot.z)

		deepest = maxf(deepest, spot.y - ground)
		assert_lt(ground, spot.y, "o chão não fura a pista em %s" % spot)
		assert_almost_eq(_floor_under(spot + Vector3.UP), spot.y, 0.15)

	assert_gt(deepest, 14.0)

	for head: Vector3 in ArchesGround.BRIDGE:
		var out: Vector3 = (head - (start + end) * 0.5).normalized()
		var before: Vector3 = head + Vector3(out.x, 0.0, out.z)

		assert_almost_eq(
			_terrain.height_at(before.x, before.z), head.y, 0.25, "sem degrau na cabeceira"
		)


func test_the_river_runs_in_the_gorge_down_to_the_lake() -> void:
	var last: float = INF

	for spot in ArchesGround.RIVER:
		var water: float = _terrain.water_level_at(spot.x, spot.y)

		assert_almost_eq(water, spot.z, 0.7, "água em %s" % spot)
		assert_lt(_terrain.height_at(spot.x, spot.y), water)
		last = water

	assert_gt(last, 7.0, "nasce no fundo da garganta")
	assert_eq(_terrain.road_share_at(3976.0, -2904.0), 0.0, "sem estrada pintada no rio")


func test_no_tree_grows_under_the_arches() -> void:
	var middle: Vector3 = _upper.piers[20].lerp(_upper.piers[21], 0.5)

	assert_true(_terrain.is_road_at(middle.x, middle.z))
	assert_true(LongArches.is_under(middle.x + 4.0, middle.z, 3.0))
	assert_false(LongArches.is_under(middle.x + 30.0, middle.z, 3.0))
	assert_eq(_terrain.road_share_at(middle.x, middle.z), 0.0, "e o chão não vira estrada")


## O meio do canal, de STEP em STEP metros, do pilar from ao pilar to; a ponte de corda cede.
func _channel_from(line: LongArches.Line, from: int, to: int) -> Array[Vector3]:
	var found: Array[Vector3] = []

	for index in range(from, to):
		for step in int(LongArches.BAY / STEP):
			found.append(
				line.piers[index].lerp(line.piers[index + 1], step * STEP / LongArches.BAY)
			)

	return found


## O vão é parte de um trecho de quatro com os dois lados em rampa até o chão.
func _is_fallen(line: LongArches.Line, index: int) -> bool:
	return line.bays.rfind("F", index) >= maxi(index - 3, 0) and line.bays.rfind("F", index) >= 0


func _open_along(line: Array[Vector3]) -> void:
	for index in range(0, line.size(), 60):
		_arches.open_all(line[index], 120.0)

	await wait_physics_frames(3)


func _flat(spot: Vector3) -> Vector2:
	return Vector2(spot.x, spot.z)


## O corpo do herói não cabe ali, já no chão que houver.
func _is_blocked(spot: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var foot: float = _floor_under(spot + Vector3.UP)

	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	query.shape = body
	query.collision_mask = PLAYER_MASK
	query.transform.origin = Vector3(spot.x, foot + BODY_HEIGHT * 0.5 + 0.15, spot.z)

	return not _space().intersect_shape(query, 1).is_empty()


func _has_no_floor(spot: Vector3) -> bool:
	return _floor_under(spot + Vector3.UP) < spot.y - ArchesView.FOOTBRIDGE_SAG - 0.6


func _floor_under(spot: Vector3) -> float:
	var hit: Dictionary = _space().intersect_ray(
		PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 40.0, PLAYER_MASK)
	)

	return -INF if hit.is_empty() else (hit["position"] as Vector3).y


func _space() -> PhysicsDirectSpaceState3D:
	return _arches.get_world_3d().direct_space_state


## Quem viajava pela Watch Road andava no ar ao lado da ponte e descia ao fundo da garganta.
func test_travellers_cross_the_gorge_on_the_deck() -> void:
	var points: PackedVector2Array = _terrain.clearing.trails.points_of("Watch Road")
	var ground: Callable = func(_x: float, _z: float) -> float: return -50.0
	var on_deck: int = 0
	var length: float = ArchesGround._along_bridge(Vector2.ZERO).z

	for index in points.size() - 1:
		for share in 8:
			var spot: Vector2 = points[index].lerp(points[index + 1], share / 8.0)
			var along: Vector3 = ArchesGround._along_bridge(spot)

			if along.x < 0.0 or along.x > length or along.y > 60.0:
				continue

			on_deck += 1
			assert_lt(along.y, ArchesGround.BRIDGE_HALF - 1.5, "in the middle of the deck")
			assert_between(ArchesGround.footing(spot.x, spot.y, ground), 18.0, 21.5)

	assert_gt(on_deck, 40)
	assert_eq(ArchesGround.footing(0.0, 0.0, ground), -50.0, "elsewhere, the ground")


func test_the_dry_branch_leads_over_the_bandits_wall() -> void:
	var fort: LongArches.Line = LongArches.line_of("fort")
	var walk: Array[Vector3] = _channel_from(fort, 0, fort.bays.length() - 1)
	var stronghold: WildsPlace
	var tip: Vector2 = _flat(fort.piers[-2]) + Vector2.UP * (ArchesSection.TORN + 1.6)

	for place in _terrain.clearing.pads.places:
		if place.layout is WildsFortLayout:
			stronghold = place

	assert_almost_eq(
		fort.piers[0].y, _terrain.height_at(fort.piers[0].x, fort.piers[0].z), 0.5, "from the slope"
	)
	await _open_along(walk)
	assert_eq(str(walk.filter(_has_no_floor)), "[]")
	assert_eq(str(walk.filter(_is_blocked)), "[]")
	assert_almost_eq(
		(stronghold.layout as WildsFortLayout).wall_distance(tip),
		0.0,
		1.5,
		"torn off over the wall"
	)
	assert_gt(fort.piers[-2].y, stronghold.floor_at(tip.x, tip.y) + 6.0, "above the palisade")
