extends GutTest
## O caminho do dragão: do portal ao alvo, sem volta mais fechada que o corpo aguenta, e a textura
## que o shader lê igual à conta do script.

const PORTAL_HEIGHT: float = 44.0
const TIGHTEST_ALLOWED: float = 5.0

var _path: DragonPath


func before_all() -> void:
	_path = DragonPath.new()


func test_it_goes_from_the_portal_to_the_target_face_first() -> void:
	assert_almost_eq(_path.position_at(0.0), Vector3.UP * PORTAL_HEIGHT, Vector3.ONE * 0.01)
	assert_almost_eq(_path.position_at(_path.length), Vector3.ZERO, Vector3.ONE * 0.01)
	assert_lt(_path.forward_at(0.0).y, -0.9, "straight out of the portal")
	assert_lt(_path.forward_at(_path.length).y, -0.7, "face down on the ground")


func test_no_bend_is_tighter_than_the_body_takes() -> void:
	assert_gt(_path.tightest_radius(), TIGHTEST_ALLOWED)
	assert_gt(_path.tightest_radius(), DragonTube.RADIUS * 1.5, "the inner side does not fold")


func test_the_hold_is_high_enough_for_a_dive() -> void:
	var hold: float = _path.length - DragonClock.DIVE_METERS

	assert_almost_eq(_path.position_at(hold).y, 14.7, 1.0)


## A cabeça é dura e vai pela nuca: com o fim do caminho torto o focinho erraria o alvo.
func test_the_stiff_head_hits_the_target_face_on() -> void:
	var nape: float = _path.length - DragonTube.HEAD_METRES
	var face: Vector3 = _path.forward_at(nape)

	assert_almost_eq(
		_path.position_at(nape) + face * DragonTube.HEAD_METRES, Vector3.ZERO, Vector3.ONE * 0.3
	)
	assert_lt(face.y, -0.7, "face down")


func test_only_the_dive_comes_near_the_ground() -> void:
	var airborne: int = floori((_path.length - DragonClock.DIVE_METERS) / _path.step)
	var lowest: float = INF

	for index in airborne:
		lowest = minf(lowest, _path.position_at(index * _path.step).y)

	assert_gt(lowest, DragonTube.RADIUS * 2.0)


## Duas voltas não se atravessam: entre uma e outra sobra mais que a grossura do corpo.
func test_the_loops_do_not_cut_through_each_other() -> void:
	var count: int = _path.sample_count()
	var apart: int = ceili(20.0 / _path.step)
	var nearest: float = INF

	for pair in count * count:
		@warning_ignore("integer_division")
		var first: int = pair / count
		var second: int = pair % count

		if second - first > apart:
			nearest = minf(
				nearest,
				_path.position_at(first * _path.step).distance_to(
					_path.position_at(second * _path.step)
				)
			)

	assert_gt(nearest, DragonTube.RADIUS * 2.0 * 1.3)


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


## A malha do tronco se repete: cada peça começa onde a de trás acaba, e no tronco UV2.x é a
## distância do próprio vértice à ponta da peça (dragon_path.gdshaderinc).
func test_the_tube_is_a_straight_body_of_joined_pieces() -> void:
	var tube: DragonTube = DragonTube.new()
	var starts: Array[float] = []
	var trunk: MeshInstance3D
	var arrays: Array

	add_child_autofree(tube)
	tube.build(ShaderMaterial.new(), _path.bounds())

	for piece: MeshInstance3D in tube.get_children():
		starts.append(piece.get_instance_shader_parameter(&"piece_start"))

	assert_eq(starts.pop_back(), 0.0, "the jaw goes with the head")
	assert_almost_eq(starts[2] - starts[1], DragonTube.TRUNK_METRES, 0.001)
	assert_almost_eq(
		starts[-1] + DragonTube.TAIL_METRES, tube.body_metres, 0.001, "no gap at the tail"
	)
	assert_gt(tube.slenderness(), 20.0, "the owner wants it very long")

	trunk = tube.get_child(1)
	arrays = trunk.mesh.surface_get_arrays(0)

	for index: int in [0, 100, 300]:
		assert_almost_eq(
			arrays[Mesh.ARRAY_TEX_UV2][index].x, -arrays[Mesh.ARRAY_VERTEX][index].z, 0.001
		)


## O comprimento é um número só.
func test_the_length_of_the_body_is_one_number() -> void:
	var short: DragonTube = DragonTube.new()
	var long: DragonTube = DragonTube.new()

	add_child_autofree(short)
	add_child_autofree(long)
	long.body_metres = short.body_metres + DragonTube.TRUNK_METRES * 5.0
	short.build(ShaderMaterial.new(), _path.bounds())
	long.build(ShaderMaterial.new(), _path.bounds())

	assert_eq(long.get_child_count(), short.get_child_count() + 5)
