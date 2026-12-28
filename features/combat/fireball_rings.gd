class_name FireballRings
extends Node3D
## One ring of fire round the ball for each level of the charge past the first (FireballLevels), so
## the level can be counted at a glance: none on the first, four on the fifth. Each has its own
## tilt and spins its own way; a new one opens from the ball with a snap. They go when it is thrown.
## One shared mesh, one draw call a ring. Look only, numbers of Claude.

const MAX_RINGS: int = 4
const SHADER: Shader = preload("res://art/shaders/fireball_ring.gdshader")
## The radius of the ring over the ball's, and how much each one is wider than the one before.
const REACH: float = 1.5
const REACH_STEP: float = 0.22
const THICKNESS: float = 0.024
const TILTS: PackedVector3Array = [
	Vector3(1.25, 0.0, 0.2),
	Vector3(0.35, 0.0, 1.05),
	Vector3(-0.75, 0.0, -0.6),
	Vector3(0.1, 0.0, -1.3)
]
const SPIN_SPEED: PackedFloat32Array = [2.6, -3.2, 3.8, -4.4]
const OPEN_SECONDS: float = 0.22
## A ring opens past its size and settles.
const OVERSHOOT: float = 0.35

static var _shared_mesh: TorusMesh

var _rings: Array[MeshInstance3D] = []
var _open_seconds: PackedFloat32Array = []
var _shown: int = 0
var _ball_radius: float = 0.1


func _ready() -> void:
	for index in MAX_RINGS:
		var ring: MeshInstance3D = MeshInstance3D.new()

		ring.mesh = _mesh()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation = TILTS[index]
		ring.visible = false
		add_child(ring)
		_rings.append(ring)
		_open_seconds.append(0.0)

	set_process(false)


func _process(delta: float) -> void:
	for index in _shown:
		_open_seconds[index] += delta
		_rings[index].rotate_object_local(Vector3.UP, SPIN_SPEED[index] * delta)
		_rings[index].scale = Vector3.ONE * _size_of(index)


## The charge reached level: its rings are out.
func show_level(level: int) -> void:
	var wanted: int = clampi(level - 1, 0, MAX_RINGS)

	for index in range(_shown, wanted):
		_open_seconds[index] = 0.0
		_rings[index].scale = Vector3.ONE * _size_of(index)
		_rings[index].visible = true

	_shown = maxi(_shown, wanted)
	set_process(_shown > 0)


## The ball they turn round: its radius (m) and its colour now.
func follow(ball_radius: float, color: Color) -> void:
	_ball_radius = ball_radius

	for index in _shown:
		_rings[index].set_instance_shader_parameter(&"ring_color", color)


func stop() -> void:
	set_process(false)
	_shown = 0

	for ring in _rings:
		ring.visible = false


func count() -> int:
	return _shown


func _size_of(index: int) -> float:
	var opening: float = clampf(_open_seconds[index] / OPEN_SECONDS, 0.0, 1.0)
	var spring: float = sin(opening * PI) * OVERSHOOT

	return maxf(_ball_radius * (REACH + REACH_STEP * index) * (opening + spring), 0.001)


static func _mesh() -> TorusMesh:
	if _shared_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()

		material.shader = SHADER
		_shared_mesh = TorusMesh.new()
		_shared_mesh.inner_radius = 1.0 - THICKNESS
		_shared_mesh.outer_radius = 1.0 + THICKNESS
		_shared_mesh.rings = 48
		_shared_mesh.ring_segments = 6
		_shared_mesh.material = material

	return _shared_mesh
