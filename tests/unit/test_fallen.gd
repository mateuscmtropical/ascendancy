extends GutTest
## Os mortos da masmorra fechada (fallen_kit, HallsDressing). O dono: "algumas coisas ainda tem o 3D
## ruim de dentro da dungeon, tipo esqueletos": eram varetas e bolas de um branco só, na cripta.

const KITS: Array[String] = KeepHalls.KITS
const KIT: String = "res://art/dungeons/fallen_kit.glb"
const OLD_BONES: String = "bones"
const SEATED: String = "fallen_seated"
## Triângulos: o bastante para costela, dedo e dente, sem pesar mais que uma criatura.
const DETAIL: Vector2 = Vector2(20000.0, 42000.0)
const HANDS_ROOM: float = 0.5
const NEAR: float = 0.01
const LEANS: float = 0.3
const BEHIND: float = 0.5
const CLEAR: float = 2.0


func test_the_stick_bones_are_gone_from_the_halls() -> void:
	assert_eq(_placed(OLD_BONES).size(), 0)
	assert_gt(_placed("fallen").size(), 3)


func test_each_of_them_is_a_body_and_not_a_sketch() -> void:
	var kit: DungeonKit = DungeonKit.of(KIT)

	for piece in [SEATED, "fallen_lying", "fallen_heap"]:
		assert_true(kit.has_piece(piece), piece)
		assert_between(float(_triangles(kit.mesh_of(piece))), DETAIL.x, DETAIL.y, piece)


func test_they_lie_flat_on_the_floor_of_their_hall() -> void:
	var afloat: Array = _placed("fallen").filter(
		func(body: Array) -> bool: return _corners(body[1]).any(_is_off_the_floor)
	)

	assert_eq(afloat, [])


func test_who_sits_has_something_behind_him() -> void:
	for title in HallsPlan.ROOMS:
		var seats: Array = _pieces(title, SEATED)

		if seats.is_empty():
			continue

		var stones: StaticBody3D = _stones_of(title)

		add_child(stones)
		await wait_physics_frames(2)
		assert_eq(seats.filter(_has_his_back_free), [], title)
		stones.free()


func test_nobody_wakes_on_top_of_them() -> void:
	var trodden: Array = _placed("fallen").filter(
		func(body: Array) -> bool:
			var at: Vector2 = Vector2(body[1].origin.x, body[1].origin.z)

			return HallsDressing.GUARDS.any(
				func(guard: Array) -> bool: return at.distance_to(guard[3]) < CLEAR
			)
	)

	assert_eq(trodden, [])


static func _pieces(title: String, piece: String) -> Array:
	return HallsDressing.pieces_of(title).filter(
		func(one: Array) -> bool: return (one[0] as String).begins_with(piece)
	)


static func _placed(piece: String) -> Array:
	return HallsPlan.ROOMS.keys().reduce(
		func(found: Array, title: String) -> Array: return found + _pieces(title, piece), []
	)


## Só o que é sólido no cômodo, sem nada que se desenhe.
static func _stones_of(title: String) -> StaticBody3D:
	var kit: DungeonKit = DungeonKit.of_all(KITS)
	var body: StaticBody3D = StaticBody3D.new()

	for piece: Array in HallsPlan.pieces_of(title) + HallsDressing.pieces_of(title):
		DungeonGate.add_solids(
			body,
			kit.shapes_of(piece[0]).map(
				func(solid: Array) -> Array: return [solid[0], piece[1] * (solid[1] as Transform3D)]
			)
		)

	return body


static func _triangles(mesh: Mesh) -> int:
	return range(mesh.get_surface_count()).reduce(
		func(sum: int, surface: int) -> int:
			@warning_ignore("integer_division")
			return sum + (mesh as ArrayMesh).surface_get_array_index_len(surface) / 3,
		0
	)


static func _corners(where: Transform3D) -> Array:
	return [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK].map(
		func(way: Vector3) -> Vector3: return where * (way * HANDS_ROOM)
	)


static func _is_off_the_floor(spot: Vector3) -> bool:
	return not absf(HallsGround.height_at(spot.x, spot.z) - spot.y) < NEAR


## De dentro do corpo dele (o raio não vê a caixa em que nasce) até meio metro atrás.
func _has_his_back_free(body: Array) -> bool:
	var from: Vector3 = body[1] * Vector3(0.0, LEANS, 0.2)
	var back: Vector3 = body[1] * Vector3(0.0, LEANS, -BEHIND)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, back)

	return get_viewport().world_3d.direct_space_state.intersect_ray(query).is_empty()
