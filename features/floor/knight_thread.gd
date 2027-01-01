class_name KnightThread
extends MeshInstance3D
## The line of lightning the point of the great sword of the forsworn knight draws in the air in his
## storm (owner, 2026-12-31, on the fight he gave as a model): a broken thread behind the point that
## goes out from its old end. Drawing only. Numbers of Claude, the owner chose none.

const SECONDS: float = 0.34
const WIDTH: float = 0.045
## A joint every so many metres, and how far (m) each one strays.
const STEP: float = 0.32
const STRAYS: float = 0.07
## The point went farther than this (m) in one frame: he is in another place, and so is the thread.
const MOST_STEP: float = 3.0
const MOST_JOINTS: int = 60

var _points: PackedVector3Array = []
var _ages: PackedFloat32Array = []
var _strip: ImmediateMesh = ImmediateMesh.new()
var _look: ShaderMaterial = KnightBolt.look()


func _init(color: Color) -> void:
	top_level = true
	mesh = _strip
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	set_instance_shader_parameter(KnightBolt.WIDTH, WIDTH)
	tint(color)


func tint(color: Color) -> void:
	set_instance_shader_parameter(&"power", color)


## A frame later: where the point is, and whether it draws.
func follow(point: Vector3, is_on: bool, delta: float) -> void:
	for index in _ages.size():
		_ages[index] += delta

	while not _ages.is_empty() and (_ages[0] >= SECONDS or _ages.size() > MOST_JOINTS):
		_points.remove_at(0)
		_ages.remove_at(0)

	if not _points.is_empty() and _points[-1].distance_to(point) > MOST_STEP:
		_points.clear()
		_ages.clear()

	if is_on and (_points.is_empty() or _points[-1].distance_to(point) > STEP):
		_points.append(point + _aside() * STRAYS)
		_ages.append(0.0)

	_draw(point, is_on)


func _aside() -> Vector3:
	return Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0


## From the point of the blade back.
func _draw(point: Vector3, is_on: bool) -> void:
	var places: PackedVector3Array = _points.duplicate()
	var ages: PackedFloat32Array = _ages.duplicate()

	if is_on:
		places.append(point)
		ages.append(0.0)

	_strip.clear_surfaces()
	global_transform = Transform3D.IDENTITY

	if places.size() < 2:
		return

	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for index in range(places.size() - 1, -1, -1):
		var way: Vector3 = places[maxi(index - 1, 0)] - places[mini(index + 1, places.size() - 1)]
		var age: float = ages[index] / SECONDS

		for side: float in [0.0, 1.0]:
			_strip.surface_set_color(Color(1.0, 1.0, 1.0, 1.0 - age * age))
			_strip.surface_set_normal(way.normalized())
			_strip.surface_set_uv(Vector2(side, age))
			_strip.surface_set_uv2(Vector2.ONE)
			_strip.surface_add_vertex(places[index])

	_strip.surface_end()
