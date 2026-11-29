class_name BirdFlock
extends MultiMeshInstance3D
## Uma revoada de aves em V cruzando o céu de dia, alta, passando perto do foco de tempos em
## tempos. O nó anda reto pelo caminho; bater e planar das asas é do shader
## (art/shaders/bird.gdshader). De noite não sai revoada nova.

const SHADER: Shader = preload("res://art/shaders/bird.gdshader")
const COUNT: int = 13
const SPEED: float = 13.0
## Metros antes e depois do ponto de passagem em que a revoada nasce e some.
const HALF_PATH: float = 380.0
## Quão longe do foco (no plano) e quão alto acima dele a revoada passa.
const PASS_OFFSET: float = 90.0
const ALTITUDE: Vector2 = Vector2(45.0, 90.0)
const WAIT_SECONDS: Vector2 = Vector2(18.0, 45.0)
## Espaço entre as aves no V: atrás e de lado, por posição na fila.
const ROW_BACK: float = 2.6
const ROW_SIDE: float = 2.2
const ROW_JITTER: float = 0.8
const WING_SPAN: float = 0.9
const BODY_LENGTH: float = 0.7
const MIN_SUNLIGHT: float = 0.3

var focus: Node3D
var day_night: DayNightCycle

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _start: Vector3 = Vector3.ZERO
var _heading: Vector3 = Vector3.FORWARD
var _travelled: float = 0.0
var _wait_left: float = 0.0
var _is_flying: bool = false


func _ready() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_random.randomize()
	_wait_left = _random.randf_range(2.0, WAIT_SECONDS.x)
	multimesh = _build_multimesh()
	visible = false


func _process(delta: float) -> void:
	if _is_flying:
		fly(delta)
		return

	_wait_left -= delta

	if _wait_left > 0.0 or focus == null:
		return

	_wait_left = _random.randf_range(WAIT_SECONDS.x, WAIT_SECONDS.y)

	if is_daytime():
		launch_across(focus.global_position)


func is_daytime() -> bool:
	return day_night == null or day_night.sunlight > MIN_SUNLIGHT


func is_flying() -> bool:
	return _is_flying


## Começa uma travessia reta que passa perto e acima de `center`.
func launch_across(center: Vector3) -> void:
	var turn: float = _random.randf() * TAU
	var side: Vector3
	var passing_point: Vector3

	_heading = Vector3(cos(turn), 0.0, sin(turn))
	side = _heading.cross(Vector3.UP)
	passing_point = center + side * _random.randf_range(-PASS_OFFSET, PASS_OFFSET)
	passing_point.y = center.y + _random.randf_range(ALTITUDE.x, ALTITUDE.y)
	_start = passing_point - _heading * HALF_PATH
	_travelled = 0.0
	_is_flying = true
	visible = true
	global_position = _start
	look_at(_start + _heading, Vector3.UP)


func fly(delta: float) -> void:
	_travelled += SPEED * delta
	global_position = _start + _heading * _travelled

	if _travelled < HALF_PATH * 2.0:
		return

	_is_flying = false
	visible = false


func _build_multimesh() -> MultiMesh:
	var flock: MultiMesh = MultiMesh.new()

	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.mesh = _build_bird()
	flock.instance_count = COUNT

	for index in COUNT:
		flock.set_instance_transform(index, Transform3D(Basis.IDENTITY, _spot_in_v(index)))

	return flock


## Lugar da ave na formação: a primeira na ponta, as outras alternando de lado, cada par mais
## atrás (z positivo = atrás, o nó olha para -z).
func _spot_in_v(index: int) -> Vector3:
	var row: int = (index + 1) / 2
	var side: float = 1.0 if index % 2 == 1 else -1.0
	var jitter: Vector3 = Vector3(
		_random.randf_range(-ROW_JITTER, ROW_JITTER),
		_random.randf_range(-ROW_JITTER, ROW_JITTER),
		_random.randf_range(-ROW_JITTER, ROW_JITTER)
	)

	return Vector3(side * row * ROW_SIDE, 0.0, row * ROW_BACK) + jitter


## Ave em três triângulos: corpo comprido e as duas asas inclinadas para trás.
func _build_bird() -> ArrayMesh:
	var bird: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	var nose: Vector3 = Vector3(0, 0, -BODY_LENGTH * 0.5)
	var tail: Vector3 = Vector3(0, 0, BODY_LENGTH * 0.5)
	var root_front: Vector3 = Vector3(0, 0, -BODY_LENGTH * 0.15)
	var root_back: Vector3 = Vector3(0, 0, BODY_LENGTH * 0.2)

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(
		[
			nose,
			Vector3(0.05, 0, 0),
			tail,
			Vector3(-0.05, 0, 0),
			root_front,
			Vector3(WING_SPAN, 0, BODY_LENGTH * 0.35),
			root_back,
			Vector3(-WING_SPAN, 0, BODY_LENGTH * 0.35),
		]
	)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	arrays[Mesh.ARRAY_NORMAL].resize(8)
	arrays[Mesh.ARRAY_NORMAL].fill(Vector3.UP)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	bird.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bird.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))

	return bird
