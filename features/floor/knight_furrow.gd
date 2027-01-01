class_name KnightFurrow
extends MeshInstance3D
## The line the point of the great sword scores in the floor where it is dragged along it: white at
## the point, of the colour of his fire behind it and out in a second, with sparks that jump out of
## it (owner, 2026-12-31, on the film he sent) and low flames that stay along it (owner, 2027-01-01:
## "fogo na espada grande"). Drawing only. Numbers of Claude, the owner chose none.

## The point this near the floor (m) scores it, if it goes at least this fast (m/s). Faster than the
## other it is in another place, and so is the furrow.
const NEAR: float = 0.2
const LEAST_SPEED: float = 2.4
const MOST_SPEED: float = 170.0
const SECONDS: float = 1.1
const WIDTH: float = 0.08
## It comes to a point at both its ends, along this much of its way (m).
const TAPER: float = 0.7
## Its way from one frame to the next is a curve: a joint every so many metres of it, and not more
## than so many.
const STEP: float = 0.12
const MOST_JOINTS: int = 12
## Above the folds of the carpet of his hall.
const LIFT: float = 0.14
const GLOW: float = 2.2
const SPARKS: int = 34
const SPARK_SECONDS: float = 0.45
const MOST_POINTS: int = 90
## A flame every so many metres of its way, and not more than so many; how high the least and the
## highest of them burns (m), how wide for its height, and how far (rad) it leans at most.
const FLAME_STEP: float = 0.19
const MOST_FLAMES: int = 64
const FLAME_HEIGHTS: Vector2 = Vector2(0.34, 0.8)
const FLAME_WIDTH: float = 0.36
const FLAME_LEANS: float = 0.3

var color: Color

var _points: PackedVector3Array = []
var _ages: PackedFloat32Array = []
## Where a furrow of its own starts.
var _starts: PackedByteArray = []
var _strip: ImmediateMesh = ImmediateMesh.new()
var _look: StandardMaterial3D = StandardMaterial3D.new()
var _sparks: KnightShards
var _is_scoring: bool = false
## Each flame: where it burns (x, y, z) and how old it is (w).
var _flames: PackedVector4Array = []
var _until_flame: float = 0.0


func _init(is_raging: bool = false) -> void:
	top_level = true
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	_look.vertex_color_use_as_albedo = true
	_look.albedo_color = Color(GLOW, GLOW, GLOW)
	_sparks = KnightShards.embers(SPARKS, SPARK_SECONDS, KnightPower.FIRE, true)
	_sparks.thrown(Vector3.UP, 50.0, Vector2(1.5, 5.5), 11.0, 1.0)
	_sparks.top_level = true
	add_child(_sparks)
	dye(is_raging)


## Its line, its sparks and its flames are blue, or purple.
func dye(is_raging: bool) -> void:
	color = KnightPower.fire_of(float(is_raging))
	_sparks.tint(color)
	set_instance_shader_parameter(KnightPower.HUE, float(is_raging))


## A frame later: `point` is where the point of the blade is and `ground` how high the floor is. No
## time at all (the stop of a blow that landed): it goes on from there when he does.
func follow(point: Vector3, ground: float, delta: float) -> void:
	if delta == 0.0:
		return

	var on_floor: Vector3 = Vector3(point.x, ground + LIFT, point.z)
	var step: float = _points[-1].distance_to(on_floor) if not _points.is_empty() else INF
	var is_near: bool = point.y - ground < NEAR

	_cool(delta)

	if is_near and step > LEAST_SPEED * delta:
		if _is_scoring and step < MOST_SPEED * delta:
			_light_up(_points[-1], on_floor)

		_points.append(on_floor)
		_ages.append(0.0)
		_starts.append(int(not _is_scoring or step > MOST_SPEED * delta))

	_is_scoring = is_near and not _points.is_empty() and _ages[-1] == 0.0
	_sparks.global_position = on_floor
	_sparks.emitting = _is_scoring and step < MOST_SPEED * delta
	_draw()


## A frame in which nothing scores the floor any more: what there is goes on going out.
func leave(delta: float) -> void:
	_is_scoring = false
	_sparks.emitting = false
	_cool(delta)
	_draw()


func is_scoring() -> bool:
	return _is_scoring


func _cool(delta: float) -> void:
	for index in _ages.size():
		_ages[index] += delta

	while not _ages.is_empty() and (_ages[0] >= SECONDS or _ages.size() > MOST_POINTS):
		_points.remove_at(0)
		_ages.remove_at(0)
		_starts.remove_at(0)

	for flame in _flames.size():
		_flames[flame].w += delta

	while not _flames.is_empty() and (_flames[0].w >= SECONDS or _flames.size() > MOST_FLAMES):
		_flames.remove_at(0)


## Flames along that stretch of its way.
func _light_up(from: Vector3, to: Vector3) -> void:
	var way: float = from.distance_to(to)
	var at: float = _until_flame

	while at < way:
		_flames.append(_joint(from.lerp(to, at / way), 0.0))
		at += FLAME_STEP

	_until_flame = at - way


func _draw() -> void:
	var first: int = 0

	_strip.clear_surfaces()
	global_transform = Transform3D.IDENTITY

	for index in range(1, _points.size() + 1):
		if index == _points.size() or _starts[index] == 1:
			if index - first > 1:
				_draw_line(_joints(first, index - 1))

			first = index

	if not _flames.is_empty():
		_draw_flames()


## Each on its sheet, as KnightPyre has them; no two alike, and each the same while it burns.
func _draw_flames() -> void:
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES, KnightPyre.look())

	for flame in _flames:
		var root: Vector3 = Vector3(flame.x, flame.y, flame.z)
		var chance: float = _chance_at(root)
		var high: float = lerpf(FLAME_HEIGHTS.x, FLAME_HEIGHTS.y, chance)
		var lean: Vector3 = Vector3(sin(chance * 91.0), 0.0, cos(chance * 57.0)) * FLAME_LEANS

		for corner in KnightPyre.CORNERS:
			_strip.surface_set_uv(corner)
			_strip.surface_set_uv2(Vector2(chance * 9.0, high * FLAME_WIDTH))
			_strip.surface_set_color(Color(1.0, high, 0.0, 1.0 - flame.w / SECONDS))
			_strip.surface_set_normal((Vector3.UP + lean).normalized())
			_strip.surface_add_vertex(root)

	_strip.surface_end()


## Of the place alone (0 to 1), and far from that of the next one: when it went up with the way, the
## flames along a straight line were the teeth of a saw (film of 2027-01-01).
static func _chance_at(root: Vector3) -> float:
	return fposmod(sin(root.x * 127.1 + root.z * 311.7) * 43758.5453, 1.0)


## The line between those two places, along a curve through all of them: where each joint is (x, y,
## z) and how old (w).
func _joints(first: int, last: int) -> PackedVector4Array:
	var joints: PackedVector4Array = []

	for index in range(first, last):
		var way: float = _points[index].distance_to(_points[index + 1])
		var pieces: int = clampi(ceili(way / STEP), 1, MOST_JOINTS)

		for piece in pieces:
			var share: float = float(piece) / pieces
			var spot: Vector3 = _points[index].cubic_interpolate(
				_points[index + 1],
				_points[maxi(index - 1, first)],
				_points[mini(index + 2, last)],
				share
			)

			joints.append(_joint(spot, lerpf(_ages[index], _ages[index + 1], share)))

	joints.append(_joint(_points[last], _ages[last]))

	return joints


func _joint(spot: Vector3, age: float) -> Vector4:
	return Vector4(spot.x, spot.y, spot.z, age)


func _draw_line(joints: PackedVector4Array) -> void:
	var widths: PackedFloat32Array = _widths(joints)

	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _look)

	for joint in joints.size():
		var before: Vector4 = joints[maxi(joint - 1, 0)]
		var way: Vector4 = joints[mini(joint + 1, joints.size() - 1)] - before
		var across: Vector3 = Vector3(way.x, 0.0, way.z).normalized().cross(Vector3.UP)
		var spot: Vector3 = Vector3(joints[joint].x, joints[joint].y, joints[joint].z)
		var fresh: float = 1.0 - joints[joint].w / SECONDS

		_strip.surface_set_color(Color(color.lerp(Color.WHITE, pow(fresh, 6.0)), pow(fresh, 2.0)))
		_strip.surface_add_vertex(spot - across * widths[joint] * 0.5)
		_strip.surface_add_vertex(spot + across * widths[joint] * 0.5)

	_strip.surface_end()


## How wide it is at each joint: nothing at both ends, and less and less as it goes out.
func _widths(joints: PackedVector4Array) -> PackedFloat32Array:
	var ways: PackedFloat32Array = [0.0]
	var widths: PackedFloat32Array = []

	for joint in range(1, joints.size()):
		var step: Vector4 = joints[joint] - joints[joint - 1]

		ways.append(ways[-1] + Vector3(step.x, step.y, step.z).length())

	for joint in joints.size():
		var to_end: float = minf(ways[joint], ways[-1] - ways[joint])

		widths.append(
			WIDTH * minf(to_end / TAPER, 1.0) * clampf(1.0 - joints[joint].w / SECONDS, 0.0, 1.0)
		)

	return widths
