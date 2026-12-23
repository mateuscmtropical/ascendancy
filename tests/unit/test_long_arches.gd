extends GutTest
## Os Arcos Longos: a linha vai da quebra ao lado de Glasshaven até a nascente na serra, nenhum
## pilar fica no meio de uma estrada nem no ar, o canal está livre de ponta a ponta e chega-se a
## ele a pé pela boca, e nenhuma árvore nasce debaixo.

const PLAYER_MASK: int = 1
const STEP: float = 1.0
const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 1.6
## Mais que isto o herói não sobe andando nem pulando.
const JUMP: float = 1.0

static var _terrain: WildsTerrain

var _arches: ArchesView
var _gate: float


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_gate = _terrain.height_at(GlasshavenSite.GATE.x, GlasshavenSite.GATE.y)
	_arches = ArchesView.new(_terrain.height_at, _gate)
	add_child(_arches)
	await wait_physics_frames(3)


func after_all() -> void:
	_arches.free()


func test_the_line_runs_from_the_break_to_the_spring() -> void:
	var piers: PackedVector2Array = _arches.piers
	var last: Vector2 = piers[-1]
	var widest: float = 0.0

	for index in piers.size() - 1:
		widest = maxf(widest, absf(piers[index].distance_to(piers[index + 1]) - LongArches.BAY))

	assert_gt(piers.size(), 60)
	assert_lt(piers.size(), LongArches.piers().size(), "a serra chega ao canal antes do fim")
	assert_lt(LongArches.piers().size() - piers.size(), 4, "sem corredor pelado depois do fim")
	assert_lt(widest, 0.05, "os vãos têm o tamanho da peça")
	assert_gt(_terrain.height_at(last.x, last.y), _arches.channel - LongArches.MOUTH_DROP)


func test_the_gorge_gets_two_tiers_and_the_hill_one() -> void:
	var low: int = 0

	for index in _arches.piers.size():
		low += int(_arches._has_low_tier(index))

	assert_gt(low, 20)
	assert_false(_arches._has_low_tier(_arches.piers.size() - 1))


func test_no_pier_stands_on_a_road() -> void:
	var blocked: Array[Vector2] = []

	for pier in _arches.piers:
		if _terrain.clearing.trails.edge_at(pier.x, pier.y) < 1.0:
			blocked.append(pier)

	assert_eq(str(blocked), "[]")


func test_the_channel_is_clear_and_reached_on_foot_at_the_spring() -> void:
	var last: int = _arches.piers.size() - 1
	var line: Array[Vector3] = []
	var beside: Vector3 = _arches._stand(last) * Vector3(1.0, 0.0, 3.4)

	for index in last:
		var from: Vector3 = _arches.deck_of(index)
		var to: Vector3 = _arches.deck_of(index + 1)

		for step in int(LongArches.BAY / STEP):
			line.append(from.lerp(to, step * STEP / LongArches.BAY))

	assert_eq(str(line.filter(_is_blocked)), "[]")
	assert_eq(str(line.filter(_has_no_floor)), "[]")
	assert_lt(
		_arches.channel - _terrain.height_at(beside.x, beside.z), JUMP * 2.0, "degraus até o chão"
	)


func test_no_tree_grows_under_the_arches() -> void:
	var middle: Vector2 = _arches.piers[20].lerp(_arches.piers[21], 0.5)

	assert_true(_terrain.is_road_at(middle.x, middle.y))
	assert_true(LongArches.is_under(middle.x + 4.0, middle.y, 3.0))
	assert_false(LongArches.is_under(middle.x + 30.0, middle.y, 3.0))
	assert_eq(_terrain.road_share_at(middle.x, middle.y), 0.0, "e o chão não vira estrada")


func _is_blocked(spot: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()

	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	query.shape = body
	query.collision_mask = PLAYER_MASK
	query.transform.origin = spot + Vector3.UP * (BODY_HEIGHT * 0.5 + 0.1)

	return not _space().intersect_shape(query, 1).is_empty()


func _has_no_floor(spot: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP, spot + Vector3.DOWN * 0.3, PLAYER_MASK
	)

	return _space().intersect_ray(query).is_empty()


func _space() -> PhysicsDirectSpaceState3D:
	return _arches.get_world_3d().direct_space_state
