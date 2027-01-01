class_name KnightLance
extends Node3D
## The great sword of the forsworn knight grown into a blade of light as long as three men (owner,
## 2026-12-31, on the fight he gave as a model; his sword is not remade: this is round it): the
## shape of the sword itself, many times its size and as thick as a crystal, with splinters that
## stream out behind the hilt; and as one planted in the floor. When it comes down the splinters
## fly apart, each one turning, and go out. Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_lance.gdshader")
const STRENGTH: StringName = &"strength"
## How far apart the splinters are, from 0 to 1.
const APART: StringName = &"apart"
## How much wider, longer and thicker than the sword it is.
const SIZE: Vector3 = Vector3(2.5, 2.7, 7.0)
const GROW_SECONDS: float = 0.14
const FADE_SECONDS: float = 0.16
const APART_SECONDS: float = 0.62
## Splinters behind the hilt: how many, how far out from its line, how far back they start, how
## long and how wide each one is (in lengths of the sword's own metres).
const SPLINTERS: int = 60
const SPLINTER_OUT: Vector2 = Vector2(0.02, 0.24)
const SPLINTER_BACK: Vector2 = Vector2(-0.9, 4.6)
const SPLINTER_LENGTH: Vector2 = Vector2(0.7, 2.6)
const SPLINTER_WIDTH: Vector2 = Vector2(0.015, 0.06)
const PIECES: int = 60
const LIGHT_ENERGY: float = 5.0
## One planted in the floor: how big, against the sword, and for how long.
const PLANTED: float = 1.05
const PLANTED_SECONDS: float = 1.3

static var _look: ShaderMaterial
static var _stream: ArrayMesh

var _color: Color
var _blade: MeshInstance3D
var _stream_part: MeshInstance3D
var _light: OmniLight3D


## Round that sword (its +Y is the way of the blade) for as long as it is not told to break.
static func kindle(sword: Node3D, color: Color) -> KnightLance:
	var lance: KnightLance = _make(sword, SIZE, color)

	lance._stream_part = lance._add(_splinters(), Vector3.ONE)
	lance._stream_part.extra_cull_margin = 2.5
	lance._light = OmniLight3D.new()
	lance._light.light_color = color
	lance._light.light_energy = LIGHT_ENERGY
	lance._light.omni_range = 9.0
	lance._light.shadow_enabled = false
	lance._light.position.y = 2.0
	lance.add_child(lance._light)
	sword.add_child(lance)
	lance.scale = Vector3(1.0, 0.25, 1.0)
	lance._shine(3.0)

	var growing: Tween = lance.create_tween()

	growing.tween_property(lance, ^"scale", Vector3.ONE, GROW_SECONDS).set_ease(Tween.EASE_OUT)
	growing.tween_method(lance._shine, 3.0, 1.0, GROW_SECONDS)

	return lance


## One that stands in the floor at `spot` as his own sword stood there (`place`), and goes out.
static func plant(world: Node, sword: Node3D, place: Transform3D, color: Color) -> KnightLance:
	var lance: KnightLance = _make(sword, Vector3.ONE * PLANTED, color)
	var going: Tween

	lance.top_level = true
	world.add_child(lance)
	lance.global_transform = place
	going = lance.create_tween()
	going.tween_method(lance._shine, 1.6, 0.0, PLANTED_SECONDS).set_ease(Tween.EASE_IN)
	going.tween_callback(lance.queue_free)

	return lance


static func _make(sword: Node3D, size: Vector3, color: Color) -> KnightLance:
	var lance: KnightLance = KnightLance.new()

	lance._color = color
	lance._blade = lance._add(BladeEnergy.blade_of(sword).mesh, size)

	return lance


## Only its splinters, for who draws them before their time (KnightStorm.warm).
static func sample() -> KnightLance:
	var lance: KnightLance = KnightLance.new()

	lance._add(_splinters(), Vector3.ONE)

	return lance


## It stays where it is, without him: the blade goes out and the splinters fly apart.
func shatter(world: Node) -> void:
	var pieces: KnightShards = KnightShards.new(PIECES, 0.6, _color, true)
	var place: Transform3D = global_transform
	var ends: Tween = create_tween()

	top_level = true
	global_transform = place
	pieces.along(Vector3.ZERO, Vector3(0.3, 3.2, 0.3)).in_a_burst()
	pieces.thrown(Vector3.UP, 180.0, Vector2(1.5, 7.0), 2.0, 4.0)
	pieces.scale_amount_min = 1.5
	pieces.scale_amount_max = 5.0
	world.add_child(pieces)
	pieces.global_transform = Transform3D(
		global_basis.orthonormalized(), global_transform * Vector3.UP
	)
	pieces.emitting = true
	pieces.finished.connect(pieces.queue_free)
	_stream_part.set_instance_shader_parameter(STRENGTH, 1.3)
	ends.tween_method(_set_on.bind(_blade, STRENGTH), 1.6, 0.0, FADE_SECONDS)
	ends.parallel().tween_property(_light, ^"light_energy", 0.0, FADE_SECONDS)
	ends.parallel().tween_method(_set_on.bind(_stream_part, APART), 0.0, 1.0, APART_SECONDS)
	ends.tween_callback(queue_free)


func _shine(strength: float) -> void:
	_set_on(strength, _blade, STRENGTH)

	if _stream_part != null:
		_set_on(strength, _stream_part, STRENGTH)


static func _set_on(value: float, part: MeshInstance3D, what: StringName) -> void:
	part.set_instance_shader_parameter(what, value)


func _add(shape: Mesh, size: Vector3) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK

	part.mesh = shape
	part.scale = size
	part.material_override = _look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_instance_shader_parameter(&"power", _color)
	add_child(part)

	return part


## Rhombs along the way of the hilt, each with a twin across it.
static func _splinters() -> ArrayMesh:
	if _stream != null:
		return _stream

	var tool: SurfaceTool = SurfaceTool.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = 4242
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)

	for splinter in SPLINTERS:
		var back: float = random.randf_range(SPLINTER_BACK.x, SPLINTER_BACK.y)
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU)
		var middle: Vector3 = (
			out * random.randf_range(SPLINTER_OUT.x, SPLINTER_OUT.y) * (1.0 + back * 0.35)
			+ Vector3.DOWN * back
		)
		var length: float = random.randf_range(SPLINTER_LENGTH.x, SPLINTER_LENGTH.y)
		var width: float = random.randf_range(SPLINTER_WIDTH.x, SPLINTER_WIDTH.y)
		var lean: Vector3 = (Vector3.UP + out * random.randf_range(-0.05, 0.12)).normalized()

		tool.set_color(Color(0.0, random.randf(), 0.0))
		tool.set_custom(0, Color(middle.x, middle.y, middle.z))

		for across: Vector3 in [out.cross(Vector3.UP), out]:
			_add_rhomb(tool, middle, lean * length * 0.5, across * width * 0.5)

	_stream = tool.commit()

	return _stream


static func _add_rhomb(tool: SurfaceTool, middle: Vector3, end: Vector3, side: Vector3) -> void:
	var corners: Array[Vector3] = [middle + end, middle + side, middle - side, middle - end]
	var places: Array[Vector2] = [
		Vector2(0.5, 0.0), Vector2(1.0, 0.5), Vector2(0.0, 0.5), Vector2(0.5, 1.0)
	]

	for corner in [0, 1, 2, 3, 2, 1]:
		tool.set_uv(places[corner])
		tool.add_vertex(corners[corner])
