class_name KnightFurrow
extends MeshInstance3D
## The line the point of the great sword scores in the floor where it is dragged along it: white at
## the point, his colour behind it and out in a second, with sparks that jump out of it (owner,
## 2026-12-31, on the film he sent). Drawing only. Numbers of Claude, the owner chose none.

## The point this near the floor (m) scores it, if it goes at least this far (m) in a frame's step.
const NEAR: float = 0.2
const LEAST_STEP: float = 0.04
## A step longer than this (m) is another furrow.
const MOST_STEP: float = 2.4
const SECONDS: float = 1.1
const WIDTH: float = 0.09
## Above the folds of the carpet of his hall.
const LIFT: float = 0.14
const GLOW: float = 2.2
const SPARKS: int = 34
const SPARK_SECONDS: float = 0.45
const MOST_POINTS: int = 90

var color: Color

var _points: PackedVector3Array = []
var _ages: PackedFloat32Array = []
## Where a furrow of its own starts.
var _starts: PackedByteArray = []
var _strip: ImmediateMesh = ImmediateMesh.new()
var _look: StandardMaterial3D = StandardMaterial3D.new()
var _sparks: KnightShards
var _is_scoring: bool = false


func _init(tone: Color) -> void:
	color = tone
	top_level = true
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	_look.vertex_color_use_as_albedo = true
	_look.albedo_color = Color(GLOW, GLOW, GLOW)
	_sparks = KnightShards.new(SPARKS, SPARK_SECONDS, tone, true)
	_sparks.thrown(Vector3.UP, 50.0, Vector2(1.5, 5.5), 11.0, 1.0)
	_sparks.top_level = true
	add_child(_sparks)


func tint(tone: Color) -> void:
	color = tone
	_sparks.tint(tone)


## A frame later: `point` is where the point of the blade is and `ground` how high the floor is.
func follow(point: Vector3, ground: float, delta: float) -> void:
	var on_floor: Vector3 = Vector3(point.x, ground + LIFT, point.z)
	var step: float = _points[-1].distance_to(on_floor) if not _points.is_empty() else INF
	var is_near: bool = point.y - ground < NEAR

	_cool(delta)

	if is_near and step > LEAST_STEP:
		_points.append(on_floor)
		_ages.append(0.0)
		_starts.append(int(not _is_scoring or step > MOST_STEP))

	_is_scoring = is_near and not _points.is_empty() and _ages[-1] == 0.0
	_sparks.global_position = on_floor
	_sparks.emitting = _is_scoring and step < MOST_STEP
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


func _draw() -> void:
	var first: int = 0

	_strip.clear_surfaces()
	global_transform = Transform3D.IDENTITY

	for index in range(1, _points.size() + 1):
		if index == _points.size() or _starts[index] == 1:
			if index - first > 1:
				_draw_line(first, index)

			first = index


func _draw_line(first: int, after: int) -> void:
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _look)

	for index in range(first, after):
		var way: Vector3 = _points[mini(index + 1, after - 1)] - _points[maxi(index - 1, first)]
		var fresh: float = 1.0 - _ages[index] / SECONDS
		# it closes at its start
		var open: float = minf((index - first) / 3.0, 1.0)
		var side: Vector3 = way.normalized().cross(Vector3.UP) * WIDTH * 0.5 * fresh * open
		var tone: Color = color.lerp(Color.WHITE, pow(fresh, 6.0))

		_strip.surface_set_color(Color(tone, pow(fresh, 2.0)))
		_strip.surface_add_vertex(_points[index] - side)
		_strip.surface_set_color(Color(tone, pow(fresh, 2.0)))
		_strip.surface_add_vertex(_points[index] + side)

	_strip.surface_end()
