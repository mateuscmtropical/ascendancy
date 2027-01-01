class_name KnightThread
extends MeshInstance3D
## The line of lightning the point of the great sword of the forsworn knight draws in the air in his
## storm (owner, 2026-12-31, on the fight he gave as a model), and a finer one behind each of his
## daggers as he leaps (KnightArms): a thread along the way of the point, that trembles and goes out
## from its old end. Drawing only. Numbers of Claude, the owner chose none.

const SECONDS: float = 0.34
const WIDTH: float = 0.045
## From one frame to the next the way of the point is a curve: a joint every so many metres of it,
## and not more than so many.
const STEP: float = 0.16
const MOST_JOINTS: int = 14
## Each joint is this far (m) aside at most, at another side every so many seconds.
const STRAYS: float = 0.055
const JUMP_SECONDS: float = 0.06
const ASIDES: int = 61
## The point went faster than this (m/s): he is in another place, and so is the thread.
const MOST_SPEED: float = 170.0
const MOST_PLACES: int = 60

static var _asides: PackedVector3Array = []

## Of this one: how long (s) each place of it lasts.
var _lasts: float = SECONDS
## Where the point was at each frame, how old that is, and the number of that frame.
var _points: PackedVector3Array = []
var _ages: PackedFloat32Array = []
var _numbers: PackedInt32Array = []
var _frames: int = 0
var _seconds: float = 0.0
var _strip: ImmediateMesh = ImmediateMesh.new()
var _look: ShaderMaterial = KnightBolt.look()


func _init(color: Color, width: float = WIDTH, lasts: float = SECONDS) -> void:
	_lasts = lasts
	top_level = true
	mesh = _strip
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	set_instance_shader_parameter(KnightBolt.WIDTH, width)
	tint(color)

	if _asides.is_empty():
		for index in ASIDES:
			_asides.append(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0)


func tint(color: Color) -> void:
	set_instance_shader_parameter(&"power", color)


## A frame later: where the point is, and whether it draws.
func follow(point: Vector3, is_on: bool, delta: float) -> void:
	_seconds += delta
	_frames += 1

	for index in _ages.size():
		_ages[index] += delta

	while not _ages.is_empty() and (_ages[0] >= _lasts or _ages.size() > MOST_PLACES):
		_points.remove_at(0)
		_ages.remove_at(0)
		_numbers.remove_at(0)

	if not _points.is_empty() and _points[-1].distance_to(point) > MOST_SPEED * delta:
		_points.clear()
		_ages.clear()
		_numbers.clear()

	if is_on:
		_points.append(point)
		_ages.append(0.0)
		_numbers.append(_frames)

	_draw()


## From the point of the blade back.
func _draw() -> void:
	var joints: PackedVector3Array = []
	var ages: PackedFloat32Array = []

	_strip.clear_surfaces()
	global_transform = Transform3D.IDENTITY

	if _points.size() < 2:
		return

	for index in range(_points.size() - 1, 0, -1):
		var way: float = _points[index].distance_to(_points[index - 1])
		var pieces: int = clampi(ceili(way / STEP), 1, MOST_JOINTS)

		for piece in pieces:
			joints.append(_joint(index, piece, pieces))
			ages.append(lerpf(_ages[index], _ages[index - 1], float(piece) / pieces) / _lasts)

	joints.append(_points[0])
	ages.append(_ages[0] / _lasts)
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for joint in joints.size():
		var way: Vector3 = joints[mini(joint + 1, joints.size() - 1)] - joints[maxi(joint - 1, 0)]

		for side: float in [0.0, 1.0]:
			_strip.surface_set_color(Color(1.0, 1.0, 1.0, 1.0 - ages[joint] * ages[joint]))
			_strip.surface_set_normal(way.normalized())
			_strip.surface_set_uv(Vector2(side, ages[joint]))
			_strip.surface_set_uv2(Vector2.RIGHT)
			_strip.surface_add_vertex(joints[joint])

	_strip.surface_end()


## One of the joints between that place and the one before it, on the curve and a little aside of
## it; the first of all is the point itself.
func _joint(index: int, piece: int, pieces: int) -> Vector3:
	var last: int = _points.size() - 1
	var jump: int = int(_seconds / JUMP_SECONDS)
	var aside: Vector3 = _asides[(_numbers[index] * 13 + piece * 7 + jump * 5) % ASIDES] * STRAYS

	if index == last and piece == 0:
		return _points[last]

	return (
		aside
		+ _points[index].cubic_interpolate(
			_points[index - 1],
			_points[mini(index + 1, last)],
			_points[maxi(index - 2, 0)],
			float(piece) / pieces
		)
	)
