class_name GustWave
extends Node3D
## The wall of wind of GustSpell: curved veils of streaks, one over the other, that run out along
## the ground opening like a fan, bend what is seen through them and thin away, with the dust and
## the threads they sweep along (SpellDust). One mesh, one draw call, no texture. Look only.

const SECONDS: float = 0.42
## The veils on the unit arc: height at the foot and at the top (m), lean (m the top trails by).
const VEILS: Array[Vector3] = [
	Vector3(0.02, 0.7, 0.1),
	Vector3(0.3, 1.15, 0.18),
	Vector3(0.75, 1.65, 0.24),
	Vector3(1.25, 2.1, 0.34),
	Vector3(1.75, 2.5, 0.42),
]
const SEGMENTS: int = 28
const START_SHARE: float = 0.14
const DUST_HEIGHT: float = 0.9
## The threads it sweeps: from how far out (share of the reach), how high (m) and their size against
## the reach; and the curls it leaves on the ground.
const THREADS_AT: float = 0.3
const THREADS_HEIGHT: float = 0.7
const THREADS_SIZE: float = 0.42
const MARK_SHARE: float = 0.75
const SHADER: Shader = preload("res://art/shaders/gust_veil.gdshader")

## One mesh a width of the fan (degrees).
static var _meshes: Dictionary[int, ArrayMesh] = {}

var _reach: float = 5.0
var _tall: float = 1.0
var _veil: MeshInstance3D = MeshInstance3D.new()


## lean: how much it tips to a side (radians), for the backhand.
static func blow(
	context: Node, feet: Vector3, way: Vector3, numbers: QuickSpellNumbers, lean: float = 0.0
) -> GustWave:
	var wave: GustWave = _build(numbers.color, numbers.spread_degrees)
	var world: Node = context.get_tree().root

	wave._reach = numbers.reach
	wave._tall = numbers.size
	wave.basis = Basis.looking_at(-way, Vector3.UP).rotated(way, lean)
	wave.position = feet
	world.add_child(wave)
	wave._run()
	FallDust.burst(world, feet + way * 1.4, DUST_HEIGHT)
	wave._sweep(feet, way, numbers)

	return wave


func _sweep(feet: Vector3, way: Vector3, numbers: QuickSpellNumbers) -> void:
	var is_round: bool = numbers.spread_degrees >= GustSpell.ROUND_DEGREES
	var ahead: Vector3 = Vector3.ZERO if is_round else way

	(
		SpellDust
		. scatter(
			self,
			feet + ahead * _reach * THREADS_AT + Vector3.UP * THREADS_HEIGHT,
			ahead,
			numbers.color,
			_reach * THREADS_SIZE,
			SpellDust.Kind.WIND
		)
		. mark(_reach * MARK_SHARE)
	)


static func sample(color: Color) -> GustWave:
	return _build(color, 100.0)


static func _build(color: Color, degrees: float) -> GustWave:
	var wave: GustWave = GustWave.new()

	wave._veil.mesh = _mesh(degrees)
	wave._veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave._veil.set_instance_shader_parameter(&"tint", color)
	wave.add_child(wave._veil)

	return wave


func _run() -> void:
	var running: Tween = create_tween()

	_show(0.0)
	running.tween_method(_show, 0.0, 1.0, SECONDS)
	running.tween_callback(queue_free)


func _show(share: float) -> void:
	var out: float = 1.0 - pow(1.0 - share, 2.6)
	var span: float = _reach * lerpf(START_SHARE, 1.0, out)

	_veil.scale = Vector3(span, lerpf(0.7, 1.15, out) * _tall, span)
	_veil.set_instance_shader_parameter(&"progress", share)


## Each veil is a strip bent on the unit circle round +Z; UV.x along the arc, UV.y up, UV2.x which.
static func _mesh(degrees: float) -> ArrayMesh:
	if _meshes.has(roundi(degrees)):
		return _meshes[roundi(degrees)]

	var tool: SurfaceTool = SurfaceTool.new()
	var half: float = deg_to_rad(degrees * 0.5)
	var row: int = (SEGMENTS + 1) * 2
	var material: ShaderMaterial = ShaderMaterial.new()

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for vertex in VEILS.size() * row:
		@warning_ignore("integer_division")
		var which: int = vertex / row
		@warning_ignore("integer_division")
		var along: float = float(vertex % row / 2) / SEGMENTS
		var up: int = vertex % 2
		var veil: Vector3 = VEILS[which]
		var angle: float = lerpf(-half, half, along)
		var away: float = 1.0 - (veil.z * 0.3 if up == 1 else 0.0) - 0.06 * which

		tool.set_uv(Vector2(along, up))
		tool.set_uv2(Vector2(which, 0.0))
		tool.add_vertex(
			Vector3(sin(angle) * away, veil.y if up == 1 else veil.x, cos(angle) * away)
		)

	for quad in VEILS.size() * SEGMENTS:
		@warning_ignore("integer_division")
		var first: int = quad / SEGMENTS * row + quad % SEGMENTS * 2

		for corner in [0, 1, 2, 1, 3, 2]:
			tool.add_index(first + corner)

	material.shader = SHADER
	tool.set_material(material)
	_meshes[roundi(degrees)] = tool.commit()

	return _meshes[roundi(degrees)]
