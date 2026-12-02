extends GutTest
## Corpo do Boitatá sem cena: o caminho pisado (BoitataTrail), o rastejar (BoitataGait) e a espinha
## em cima deles (BoitataBody). O corpo segue o caminho do peito, não patina de lado, os ossos
## mantêm a distância e o pescoço estica no bote sem arrastar o resto.

const BONES: int = 25
const SPACING: float = 0.52
const BODY_HEIGHT: float = 0.45
const NECK_BONES: int = 8
const FRAME: float = 1.0 / 60.0
const TRAIL_TOLERANCE: float = 0.02
const MAX_BEND_DEGREES: float = 48.0
const MAX_BEND_ANYWHERE_DEGREES: float = 75.0

var _trail: BoitataTrail
var _gait: BoitataGait
var _body: BoitataBody


func before_each() -> void:
	var distances: PackedFloat32Array = PackedFloat32Array()
	var heights: PackedFloat32Array = PackedFloat32Array()

	for bone in BONES:
		distances.append(bone * SPACING)
		heights.append(BODY_HEIGHT)

	_body = BoitataBody.new(distances, heights, NECK_BONES)
	_trail = BoitataTrail.new(_body.ground_length() + 1.0, Vector3.ZERO, Vector3.BACK)
	_gait = BoitataGait.new(Vector3.ZERO, Vector3.FORWARD)


func test_the_trail_gives_back_the_path_walked() -> void:
	var walked: PackedVector3Array = PackedVector3Array()

	for step in 400:
		var front: Vector3 = Vector3(sin(step * 0.03) * 3.0, 0.0, -step * 0.05)

		_trail.advance(front)
		walked.append(front)

	assert_almost_eq(_trail.point_at(0.0), walked[399], Vector3.ONE * 0.001)
	assert_lt(_distance_to_path(_trail.point_at(3.0), walked), TRAIL_TOLERANCE)
	assert_lt(_distance_to_path(_trail.point_at(7.7), walked), TRAIL_TOLERANCE)
	assert_almost_eq(_trail.point_at(3.0).distance_to(_trail.point_at(3.5)), 0.5, 0.02)


func test_a_new_trail_lies_straight_behind_the_front() -> void:
	assert_almost_eq(_trail.point_at(4.0), Vector3(0.0, 0.0, 4.0), Vector3.ONE * 0.001)
	assert_almost_eq(_trail.heading_at(2.0), Vector3.FORWARD, Vector3.ONE * 0.001)


func test_the_trail_does_not_jump_when_a_sample_is_laid() -> void:
	var before: Vector3
	var worst_jump: float = 0.0

	for step in 300:
		before = _trail.point_at(2.0)
		_trail.advance(Vector3(sin(step * 0.05) * 0.3, 0.0, -step * 0.03))
		worst_jump = maxf(worst_jump, _trail.point_at(2.0).distance_to(before))

	assert_lt(worst_jump, 0.04, "each frame the body advances the 3 cm the chest advanced, no more")


func test_the_gait_stays_still_when_asked_to_stop() -> void:
	var chest: Vector3

	_slither_towards(Vector3(0.0, 0.0, -40.0), 4.0, 3.0)
	_slither_towards(Vector3(0.0, 0.0, -40.0), 0.0, 2.0)
	chest = _gait.chest()
	_slither_towards(Vector3(30.0, 0.0, 0.0), 0.0, 2.0)

	assert_almost_eq(_gait.speed, 0.0, 0.001)
	assert_almost_eq(_gait.chest(), chest, Vector3.ONE * 0.0001, "stopped, the chest does not sway")


func test_the_gait_weaves_and_turns_no_tighter_than_its_radius() -> void:
	var widest: float = 0.0
	var sharpest_turn: float = 0.0
	var last_heading: Vector3 = _gait.heading

	for frame in 600:
		_gait.advance(FRAME, Vector3(40.0, 0.0, 0.0), 4.0)
		widest = maxf(widest, _gait.chest().distance_to(_gait.position))
		sharpest_turn = maxf(sharpest_turn, last_heading.angle_to(_gait.heading))
		last_heading = _gait.heading

	assert_gt(widest, 0.4, "the chest sways to the sides of the guide")
	assert_lt(widest, BoitataGait.WEAVE_REACH.x + 0.01)
	assert_lt(sharpest_turn, 4.0 * FRAME / BoitataGait.MIN_TURN_RADIUS + 0.0001)
	assert_lt(_gait.position.distance_to(Vector3(40.0, 0.0, 0.0)), 12.0, "it gets there")


func test_the_body_lies_on_the_path_the_chest_walked() -> void:
	var walked: PackedVector3Array = PackedVector3Array()

	for frame in 900:
		_gait.advance(FRAME, Vector3(25.0, 0.0, -25.0), 5.0)
		_trail.advance(_gait.chest())
		walked.append(_gait.chest())

	_solve_with_head_ahead()

	for bone in range(NECK_BONES, BONES):
		var on_ground: Vector3 = _body.positions[bone] - Vector3.UP * BODY_HEIGHT

		assert_lt(_distance_to_path(on_ground, walked), TRAIL_TOLERANCE, "bone %d" % bone)


func test_no_bone_on_the_ground_slides_sideways() -> void:
	var worst_side_speed: float = 0.0
	var last_positions: PackedVector3Array

	_slither_towards(Vector3(20.0, 0.0, -30.0), 6.0, 4.0)
	_solve_with_head_ahead()
	last_positions = _body.positions.duplicate()

	for frame in 240:
		_gait.advance(FRAME, Vector3(20.0, 0.0, -30.0), 6.0)
		_trail.advance(_gait.chest())
		_solve_with_head_ahead()

		for bone in range(NECK_BONES + 1, BONES - 1):
			var moved: Vector3 = _body.positions[bone] - last_positions[bone]

			worst_side_speed = maxf(worst_side_speed, absf(moved.dot(_body.bases[bone].x)) / FRAME)

		last_positions = _body.positions.duplicate()

	assert_lt(worst_side_speed, 0.35, "the body moves along itself (m/s to the side)")


func test_bones_keep_their_spacing_crawling_and_reared_up() -> void:
	_slither_towards(Vector3(-20.0, 0.0, -20.0), 5.0, 5.0)

	for frame in 120:
		_solve_with_head_ahead()

	assert_lt(_body.worst_spacing_error(), 0.06, "crawling")

	for frame in 120:
		_body.solve(_trail, _reared_head(), _gait.heading, 0.0)

	assert_lt(_body.worst_spacing_error(), 0.06, "neck reared up in an S")


func test_the_strike_moves_the_head_and_leaves_the_body_where_it_was() -> void:
	var tail_before: Vector3
	var chest_before: Vector3
	var target: Vector3

	_slither_towards(Vector3(0.0, 0.0, -30.0), 5.0, 3.0)
	_body.solve(_trail, _reared_head(), _gait.heading, 0.0)
	tail_before = _body.positions[BONES - 1]
	chest_before = _body.positions[NECK_BONES]
	target = _body.reachable_head(_trail, _body.chest_of(_trail) + _gait.heading * 20.0)
	_body.solve(_trail, target, _gait.heading, 0.0)

	assert_gt(target.distance_to(_reared_head()), 2.0, "the head darts metres ahead")
	assert_almost_eq(_body.positions[0], target, Vector3.ONE * 0.001)
	assert_almost_eq(_body.positions[BONES - 1], tail_before, Vector3.ONE * 0.0001)
	assert_almost_eq(_body.positions[NECK_BONES], chest_before, Vector3.ONE * 0.0001)


func test_the_head_never_asks_for_more_neck_than_there_is() -> void:
	var chest: Vector3 = _body.chest_of(_trail)
	var far: Vector3 = _body.reachable_head(_trail, chest + Vector3(50.0, 10.0, 0.0))
	var near: Vector3 = _body.reachable_head(_trail, chest + Vector3(0.1, 0.0, 0.0))

	assert_lt(far.distance_to(chest), _body.neck_length)
	assert_gt(near.distance_to(chest), _body.neck_length * 0.25)


func test_bone_frames_stay_square_with_the_neck_straight_up() -> void:
	var head: Vector3 = _body.chest_of(_trail) + Vector3(0.0, 3.6, -0.3)

	for frame in 60:
		_body.solve(_trail, head, Vector3.FORWARD, 0.0)

	for bone in BONES:
		var frame_basis: Basis = _body.bases[bone]

		assert_almost_eq(frame_basis.determinant(), 1.0, 0.01, "bone %d" % bone)
		assert_almost_eq(frame_basis.x.dot(frame_basis.z), 0.0, 0.01)


func test_the_neck_does_not_dip_under_the_ground() -> void:
	var head: Vector3 = _body.chest_of(_trail) + Vector3(0.0, -0.3, -3.6)

	for frame in 30:
		_body.solve(_trail, head, Vector3.FORWARD, 0.0)

	for bone in range(2, NECK_BONES - 1):
		assert_gt(_body.positions[bone].y, BODY_HEIGHT * 0.7, "bone %d" % bone)


func _slither_towards(target: Vector3, speed: float, seconds: float) -> void:
	for frame in int(seconds / FRAME):
		_gait.advance(FRAME, target, speed)
		_trail.advance(_gait.chest())


func _solve_with_head_ahead() -> void:
	var head: Vector3 = _body.chest_of(_trail) + _gait.heading * 3.3 + Vector3.UP * 0.5

	_body.solve(_trail, _body.reachable_head(_trail, head), _gait.heading, 0.0)


func _reared_head() -> Vector3:
	return _body.chest_of(_trail) + _gait.heading * 1.2 + Vector3.UP * 2.9


## Distância de point ao caminho (lista de pontos seguidos).
func _distance_to_path(point: Vector3, path: PackedVector3Array) -> float:
	var nearest: float = INF

	for index in range(1, path.size()):
		var along: Vector3 = path[index] - path[index - 1]
		var share: float = clampf(
			(point - path[index - 1]).dot(along) / maxf(along.length_squared(), 0.000001), 0.0, 1.0
		)

		nearest = minf(nearest, point.distance_to(path[index - 1] + along * share))

	return nearest


## Regressão: com a cabeça perto do peito o pescoço sobrava, dobrava em quina e a pele achatava.
func test_no_pose_folds_the_neck_into_a_corner() -> void:
	var chest: Vector3 = _body.chest_of(_trail)

	for state: BoitataBrain.State in Boitata.POSE_BY_STATE:
		var pose: Vector4 = Boitata.POSE_BY_STATE[state]
		var head: Vector3 = chest + Vector3.FORWARD * pose.x + Vector3.UP * pose.y
		var name: String = BoitataBrain.State.find_key(state)

		_solve_for_a_while(_body.reachable_head(_trail, head))

		assert_lt(_body.worst_bend_degrees(), MAX_BEND_DEGREES, name)
		assert_lt(_body.worst_spacing_error(), 0.05, name)


## Onde quer que a cabeça passe a caminho de uma pose (à frente, atrás, de lado, no alto), o
## pescoço continua uma curva só, com os elos no tamanho deles.
func test_the_neck_stays_one_smooth_curve_wherever_the_head_goes() -> void:
	var chest: Vector3 = _body.chest_of(_trail)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var worst_bend: float = 0.0
	var worst_spacing: float = 0.0

	random.seed = 7

	for attempt in 300:
		var offset: Vector3 = Vector3(
			random.randf_range(-2.5, 2.5),
			random.randf_range(-0.2, 4.2),
			random.randf_range(-4.5, 1.5)
		)

		_body.solve(_trail, _body.reachable_head(_trail, chest + offset), Vector3.FORWARD, 0.0)
		worst_bend = maxf(worst_bend, _body.worst_bend_degrees())
		worst_spacing = maxf(worst_spacing, _body.worst_spacing_error())

	assert_lt(worst_bend, MAX_BEND_ANYWHERE_DEGREES)
	assert_lt(worst_spacing, 0.08)


func _solve_for_a_while(head: Vector3) -> void:
	for frame in 120:
		_body.solve(_trail, head, Vector3.FORWARD, 0.0)
