extends GutTest
## O caminho do dragão: do portal ao alvo, sem volta mais fechada que o corpo aguenta, e a textura
## que o shader lê igual à conta do script.

const PORTAL_HEIGHT: float = 80.0
const TIGHTEST_ALLOWED: float = 5.0

var _path: DragonPath


func before_all() -> void:
	_path = DragonPath.new()


func test_it_goes_from_the_portal_to_the_target_face_first() -> void:
	assert_almost_eq(_path.position_at(0.0), Vector3.UP * PORTAL_HEIGHT, Vector3.ONE * 0.01)
	assert_almost_eq(_path.position_at(_path.length), Vector3.ZERO, Vector3.ONE * 0.01)
	assert_lt(_path.forward_at(0.0).y, -0.7, "out of the portal")
	assert_lt(_path.forward_at(_path.length).y, -0.7, "face down on the ground")


## Dono, 19/12: "o círculo tem que ser mais alto" e "o dragão tem que dar mais voltas".
func test_the_portal_is_very_high_and_it_goes_nearly_twice_round_before_the_attack() -> void:
	var coils: int = floori(
		(_path.length - DragonClock.DIVE_METERS - DragonBody.HEAD_METRES * 5.0) / _path.step
	)
	var turned: float = 0.0

	for index in range(ceili(40.0 / _path.step), coils):
		var here: Vector3 = _path.position_at(index * _path.step)
		var next: Vector3 = _path.position_at((index + 1) * _path.step)

		turned += Vector2(here.x, here.z).angle_to(Vector2(next.x, next.z))

	assert_gt(PORTAL_HEIGHT * DragonEffect.FLIGHT_SCALE, 95.0)
	assert_gt(absf(turned) / TAU, 1.7)


func test_no_bend_is_tighter_than_the_body_takes() -> void:
	assert_gt(_path.tightest_radius(), TIGHTEST_ALLOWED)
	assert_gt(_path.tightest_radius(), DragonBody.RADIUS * 1.5, "the inner side does not fold")


func test_the_hold_is_high_enough_for_a_dive() -> void:
	var hold: float = _path.length - DragonClock.DIVE_METERS

	assert_gt(_path.position_at(hold).y, 55.0)


## Dono, 19/12: voltas "mais ao redor em cima, não descendo tanto"; "pra atacar ele sobe perto do
## círculo mágico"; e o bote não pode ser reto: "reto demais é estranho, seria mais curvo".
func test_it_coils_up_there_rises_to_the_circle_and_snakes_down() -> void:
	var nape: float = _path.length - DragonClock.DIVE_METERS - DragonBody.HEAD_METRES
	var heights: PackedFloat32Array = []
	var sides: PackedFloat32Array = []

	for index in floori(nape / _path.step):
		heights.append(_path.position_at(index * _path.step).y)

	for index in range(ceili(nape / _path.step), _path.sample_count()):
		sides.append(_path.position_at(index * _path.step).x)

	var lowest: float = Array(heights).min()
	var risen: float = Array(heights.slice(heights.rfind(lowest))).max()

	assert_gt(lowest, PORTAL_HEIGHT * 0.55, "the coils stay in the sky")
	assert_gt(risen, PORTAL_HEIGHT * 0.9, "up by the circle before the attack")
	assert_gt(_path.forward_at(nape).z, 0.7, "facing whoever cast it")
	assert_lt(Array(sides).min(), -7.0, "one way")
	assert_gt(Array(sides).max(), 7.0, "and the other")


## A cabeça é dura e vai pela nuca: com o fim do caminho torto o focinho erraria o alvo.
func test_the_stiff_head_hits_the_target_face_on() -> void:
	var nape: float = _path.length - DragonBody.HEAD_METRES
	var face: Vector3 = _path.forward_at(nape)

	assert_almost_eq(
		_path.position_at(nape) + face * DragonBody.HEAD_METRES, Vector3.ZERO, Vector3.ONE * 0.3
	)
	assert_lt(face.y, -0.7, "face down")


func test_only_the_dive_comes_near_the_ground() -> void:
	var airborne: int = floori((_path.length - DragonClock.DIVE_METERS) / _path.step)
	var lowest: float = INF

	for index in airborne:
		lowest = minf(lowest, _path.position_at(index * _path.step).y)

	assert_gt(lowest, DragonBody.RADIUS * 2.0)


## O corpo não se atravessa: entre uma volta e outra sobra mais que a grossura dele. (O bote passa
## por onde ele saiu do portal, mas o rabo já foi embora de lá.)
func test_the_loops_do_not_cut_through_each_other() -> void:
	var count: int = _path.sample_count()
	var apart: int = ceili(22.0 / _path.step)
	var body: int = ceili((autofree(DragonBody.new()) as DragonBody).body_metres / _path.step)
	var nearest: float = INF

	for pair in count * count:
		@warning_ignore("integer_division")
		var first: int = pair / count
		var second: int = pair % count

		if second - first > apart and second - first < body:
			nearest = minf(
				nearest,
				_path.position_at(first * _path.step).distance_to(
					_path.position_at(second * _path.step)
				)
			)

	assert_gt(nearest, DragonBody.RADIUS * 2.0 * 1.3)


func test_the_back_never_flips() -> void:
	var sharpest: float = 0.0

	for index in _path.sample_count() - 1:
		var here: float = index * _path.step

		sharpest = maxf(sharpest, _path.up_at(here).angle_to(_path.up_at(here + _path.step)))
		assert_almost_eq(_path.up_at(here).dot(_path.forward_at(here)), 0.0, 0.01)

	assert_lt(sharpest, 0.2)


func test_the_texture_holds_the_same_path() -> void:
	var image: Image = _path.texture.get_image()

	assert_eq(image.get_size(), Vector2i(_path.sample_count(), DragonPath.ROWS))

	for index: int in [0, 7, 120, 250, _path.sample_count() - 1]:
		var place: Color = image.get_pixel(index, 0)
		var forward: Color = image.get_pixel(index, 1)
		var up: Color = image.get_pixel(index, 2)
		var metres: float = index * _path.step

		assert_almost_eq(
			Vector3(place.r, place.g, place.b), _path.position_at(metres), Vector3.ONE * 0.001
		)
		assert_almost_eq(
			Vector3(forward.r, forward.g, forward.b), _path.forward_at(metres), Vector3.ONE * 0.001
		)
		assert_almost_eq(Vector3(up.r, up.g, up.b), _path.up_at(metres), Vector3.ONE * 0.001)


func test_past_the_ground_it_goes_on_straight() -> void:
	var beyond: Vector3 = _path.position_at(_path.length + 5.0)

	assert_almost_eq(
		beyond,
		_path.position_at(_path.length) + _path.forward_at(_path.length) * 5.0,
		Vector3.ONE * 0.001
	)


## As peças se emendam, os troncos da nuca ao rabo, e no tronco UV2.x é a distância
## do próprio vértice à ponta da peça (dragon_path.gdshaderinc).
func test_the_body_is_made_of_joined_pieces() -> void:
	var body: DragonBody = DragonBody.new()
	var trunks: Array[float] = []
	var trunk: MeshInstance3D
	var arrays: Array

	add_child_autofree(body)
	body.build(_path)

	for piece: MeshInstance3D in body.find_children("Trunk*", "", false, false):
		trunks.append(piece.get_instance_shader_parameter(&"piece_start"))
		trunk = piece

	assert_eq(trunks[0], DragonBody.HEAD_METRES, "no gap at the nape")
	assert_almost_eq(trunks[1] - trunks[0], DragonBody.TRUNK_METRES, 0.001)
	assert_almost_eq(
		trunks[-1] + DragonBody.TRUNK_METRES,
		body.body_metres - DragonBody.TAIL_METRES,
		0.001,
		"no gap at the tail"
	)
	assert_gt(body.slenderness(), 20.0, "the owner wants it very long")

	arrays = trunk.mesh.surface_get_arrays(0)

	for index: int in [0, 100, 300]:
		assert_almost_eq(
			arrays[Mesh.ARRAY_TEX_UV2][index].x, -arrays[Mesh.ARRAY_VERTEX][index].z, 0.01
		)


## A cabeça do modelo é dura (UV2.x igual em toda ela) e tem mandíbula pintada na cor do vértice.
func test_the_model_head_hangs_from_the_nape_and_has_a_jaw() -> void:
	var body: DragonBody = DragonBody.new()
	var arrays: Array
	var reds: PackedFloat32Array = []

	add_child_autofree(body)
	body.build(_path)
	arrays = (body.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)

	for color: Color in arrays[Mesh.ARRAY_COLOR]:
		reds.append(color.r)

	assert_almost_eq(arrays[Mesh.ARRAY_TEX_UV2][0].x, DragonBody.HEAD_METRES, 0.01)
	assert_gt(reds.count(0.0), 100, "jaw")
	assert_gt(reds.count(1.0), 100, "skull")


## O comprimento é um número só.
func test_the_length_of_the_body_is_one_number() -> void:
	var short: DragonBody = DragonBody.new()
	var long: DragonBody = DragonBody.new()

	add_child_autofree(short)
	add_child_autofree(long)
	long.body_metres = short.body_metres + DragonBody.TRUNK_METRES * 5.0
	short.build(_path)
	long.build(_path)

	# Cada tronco a mais traz o rastro de luz dele.
	assert_eq(long.get_child_count(), short.get_child_count() + 5 * 2)
