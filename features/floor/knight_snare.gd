class_name KnightSnare
extends Node3D
## The three places round the hero where the forsworn knight plants his blade (owner, 2026-12-31,
## on the fight he gave as a model: "raios ligando pontos"): lightning runs from one to the next,
## creeps in from the corners and bursts all at once, and roots grow from the middle to its sides
## (KnightRoots). KnightStorm says when, and who is hurt.
## Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_snare.gdshader")
const FILLED: StringName = &"filled"
const BURST: StringName = &"burst"
const BURST_SECONDS: float = 0.75
## Threads along each side of it, how thick and how high (m) they run.
const THREADS: int = 3
const THREAD_WIDTH: float = 0.042
const HEIGHTS: Vector2 = Vector2(0.12, 0.7)
const LIGHT_ENERGY: float = 11.0
const LIGHT_SECONDS: float = 0.45
## The roots of the burst: how long they last and how long they take to get to the sides.
const ROOTS_SECONDS: float = 1.5
const ROOTS_GROW: float = 0.09
const SHARDS: int = 90

static var _look: ShaderMaterial

var corners: PackedVector3Array = []

var _color: Color
var _floor: MeshInstance3D
var _threads: Array[KnightBolt] = []
var _planted: int = 0
var _filling: Tween


func _init(places: PackedVector3Array, color: Color) -> void:
	corners = places
	_color = color
	top_level = true


func _ready() -> void:
	_floor = sample(corners)
	_floor.visible = false
	_floor.set_instance_shader_parameter(&"power", _color)
	add_child(_floor)


## The floor between three places (with none of them, a small one for KnightStorm.warm).
static func sample(
	places: PackedVector3Array = [Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]
) -> MeshInstance3D:
	var tool: SurfaceTool = SurfaceTool.new()
	var near: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.ZERO]
	var between: MeshInstance3D = MeshInstance3D.new()

	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in places.size():
		tool.set_uv(near[index])
		tool.add_vertex(places[index] + Vector3.UP * KnightRoots.LIFT * 0.9)

	between.mesh = tool.commit()
	between.material_override = _look
	between.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return between


## Another corner has its blade: threads run to it from the one before, and the last one closes the
## snare, that fills up in `seconds`.
func plant(seconds: float) -> void:
	_planted += 1

	if _planted > 1:
		_join(_planted - 2, _planted - 1)

	if _planted < corners.size():
		return

	_join(corners.size() - 1, 0)
	_floor.visible = true
	_filling = create_tween()
	_filling.tween_method(_show.bind(FILLED), 0.0, 1.0, seconds)


## All that is between them goes off.
func burst() -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var shards: KnightShards = KnightShards.new(SHARDS, 0.8, _color, true)
	var fading: Tween = create_tween()

	if _filling != null:
		_filling.kill()

	for thread in _threads:
		thread.let_go(BURST_SECONDS * 0.5)

	light.light_color = _color.lerp(Color.WHITE, 0.5)
	light.light_energy = LIGHT_ENERGY
	light.omni_range = 13.0
	light.shadow_enabled = false
	light.position = middle() + Vector3.UP * 2.0
	add_child(light)
	shards.along(middle() + Vector3.UP * 0.2, Vector3(1.4, 0.1, 1.4)).in_a_burst()
	shards.thrown(Vector3.UP, 50.0, Vector2(2.5, 10.0), 12.0, 2.0)
	add_child(shards)
	shards.emitting = true
	_take_root()
	fading.tween_method(_show.bind(BURST), 0.0, 1.0, BURST_SECONDS)
	fading.parallel().tween_property(light, ^"light_energy", 0.0, LIGHT_SECONDS)
	fading.tween_callback(queue_free)


## From the middle to its three sides, and they outlive it.
func _take_root() -> void:
	var to_side: Vector3 = middle() - corners[0]
	var roots: KnightRoots = KnightRoots.spread(
		get_parent(), middle(), to_side.length(), _color, ROOTS_SECONDS, ROOTS_GROW
	)

	roots.set_instance_shader_parameter(
		KnightRoots.FENCE, Vector2(atan2(to_side.x, to_side.z), to_side.length() * 0.5)
	)


## Cut short: it goes out.
func let_go() -> void:
	if _planted < corners.size() or not _floor.visible:
		for thread in _threads:
			thread.let_go(0.2)

		create_tween().tween_callback(queue_free).set_delay(0.5)
	elif is_inside_tree():
		burst()


func middle() -> Vector3:
	return (corners[0] + corners[1] + corners[2]) / 3.0


## Whether that place is between the three.
func holds(place: Vector3) -> bool:
	return Geometry2D.point_is_inside_triangle(
		Vector2(place.x, place.z),
		Vector2(corners[0].x, corners[0].z),
		Vector2(corners[1].x, corners[1].z),
		Vector2(corners[2].x, corners[2].z)
	)


func _join(one: int, other: int) -> void:
	for thread in THREADS:
		var share: float = float(thread) / (THREADS - 1)
		var up: Vector3 = Vector3.UP * lerpf(HEIGHTS.x, HEIGHTS.y, share)
		var places: PackedVector3Array = [corners[one] + up, corners[other] + up * (1.0 - share)]

		_threads.append(
			KnightBolt.hold(self, func() -> PackedVector3Array: return places, THREAD_WIDTH, _color)
		)


func _show(share: float, what: StringName) -> void:
	_floor.set_instance_shader_parameter(what, share)
