extends GutTest
## Os salões nobres da masmorra fechada (item 49 do dono, 02/01: "acho que pode melhorar todas as
## salas, curti aquela imagem"): cada peça dos kits está na planta, a folha de brasões chega aos
## panos e aos escudos, nada disso gasta lâmpada, ninguém luta dentro de um móvel e nenhum pano
## pendurado chega à altura da câmera.

## O mais alto que a câmera fica sobre o piso em que o herói anda, com folga (m).
const CAMERA_TOP: float = 3.6
## Os panos pendurados nas paredes: nome -> quanto descem abaixo do lugar deles, em tamanho 1.
const HANGING: Dictionary[String, float] = {"oath_banner_a": 3.78, "oath_banner_b": 3.78}
const GUARD_ROOM: float = 0.45
const TILE_AREA: float = 16.0

var _kit: DungeonKit
var _halls: KeepHalls


func before_all() -> void:
	_kit = DungeonKit.of_all(NobleHalls.KITS)
	_halls = KeepHalls.raise()
	add_child(_halls)
	await wait_physics_frames(2)


func after_all() -> void:
	_halls.free()


func test_every_piece_of_the_kits_is_in_a_hall() -> void:
	var shown: Array = []

	for title in HallsPlan.ROOMS:
		for piece: Array in HallsPlan.pieces_of(title) + HallsDressing.pieces_of(title):
			shown.append(piece[0])

	for piece: String in _kit._meshes:
		assert_has(shown, piece)


func test_cloth_and_shields_have_their_drawing() -> void:
	var drawn: int = 0
	var within: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)

	for piece: String in _kit._meshes:
		var mesh: Mesh = _kit.mesh_of(piece)

		for surface in mesh.get_surface_count():
			var paint: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial

			if paint == null or paint.shader not in _drawn_shaders():
				continue

			var name: StringName = (
				&"drawing" if paint.shader == DungeonSurfaces.CLOTH_SHADER else &"paintings"
			)
			var spots: Array = Array(mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV])

			drawn += 1
			assert_eq(paint.get_shader_parameter(name), DungeonSurfaces.ARMS, piece)
			assert_true(spots.all(func(at: Vector2) -> bool: return within.has_point(at)), piece)

	assert_gt(drawn, 0)


## As lajes da entrada passavam 13 cm por cima das vizinhas, na mesma altura: a borda serrilhava.
func test_no_paving_stone_lies_over_another() -> void:
	for piece: String in _kit._meshes:
		if "_floor" not in piece:
			continue

		var mesh: Mesh = _kit.mesh_of(piece)
		var paved: float = 0.0

		for surface in mesh.get_surface_count():
			if mesh.surface_get_material(surface) == DungeonSurfaces.of("pavement"):
				paved += _top_area(mesh.surface_get_arrays(surface))

		assert_between(paved, TILE_AREA * 0.8, TILE_AREA, piece)


## O estandarte da galeria descia a 2,4 m do piso: lutando encostado na parede, tapava a câmera.
func test_no_cloth_comes_down_to_the_camera() -> void:
	var low: Array = []

	for title in HallsPlan.ROOMS:
		for piece: Array in HallsDressing.pieces_of(title):
			if not HANGING.has(piece[0]):
				continue

			var where: Transform3D = piece[1]
			var foot: Vector3 = where * Vector3.DOWN * HANGING[piece[0]]
			var out: Vector3 = where.origin + where.basis.z.normalized() * 2.0
			var gap: float = foot.y - HallsGround.height_at(out.x, out.z)

			if gap < CAMERA_TOP:
				low.append([title, where.origin, snappedf(gap, 0.01)])

	assert_eq(low, [])


func test_no_guard_stands_inside_the_furniture() -> void:
	var inside: Array = []
	var space: PhysicsDirectSpaceState3D = _halls.get_world_3d().direct_space_state

	for guard: Array in HallsDressing.GUARDS:
		var at: Vector2 = guard[3]
		var body: CapsuleShape3D = CapsuleShape3D.new()
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

		body.radius = GUARD_ROOM
		body.height = 1.6
		query.shape = body
		query.collision_mask = 1
		query.transform.origin = _halls.to_global(
			Vector3(at.x, HallsGround.height_at(at.x, at.y) + 1.0, at.y)
		)

		if not space.intersect_shape(query, 1).is_empty():
			inside.append(guard)

	assert_eq(inside, [])


## A luz das velas deles está no vértice e no claro da parede.
func test_they_take_no_lamp_from_the_game() -> void:
	for title: String in NobleHalls.PROPS:
		for piece: Array in NobleHalls.PROPS[title]:
			assert_false(HallFlames.FIRES.has(piece[0]), piece[0])


static func _drawn_shaders() -> Array:
	return [DungeonSurfaces.CLOTH_SHADER, DungeonSurfaces.CANVAS_SHADER]


## Quanto das faces deitadas desta superfície se vê de cima (m²).
static func _top_area(arrays: Array) -> float:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var area: float = 0.0

	for first in range(0, order.size(), 3):
		var a: Vector3 = at[order[first]]
		var b: Vector3 = at[order[first + 1]]
		var c: Vector3 = at[order[first + 2]]

		area += absf((b - a).cross(c - a).y) * 0.5

	return area
