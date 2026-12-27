class_name SpellBurst
extends Node3D
## Where a starter spell meets a body, in the colour of the spell: a star that flashes, streaks that
## fly on along the hit, a ring from the second level on and glitter that hangs in the air and
## falls after everything else is gone. Meshes and materials are shared. Look only.

const STAR_SECONDS: float = 0.14
const STREAK_SECONDS: float = 0.3
const GLITTER_SECONDS: float = 1.1
const RING_SECONDS: float = 0.28
const LIFE_SECONDS: float = 1.3
const STAR_SIZE: float = 1.3
const RING_SIZE: float = 1.1
const STREAKS: int = 12
const GLITTER: int = 10
const STREAK_SPEED: Vector2 = Vector2(4.0, 9.0)
const RING_SHADER: Shader = preload("res://art/shaders/spell_ring.gdshader")

static var _streak_material: StandardMaterial3D
static var _ring_mesh: QuadMesh

var _star: MeshInstance3D = MeshInstance3D.new()
var _ring: MeshInstance3D = MeshInstance3D.new()
var _size: float = 1.0


static func at(
	context: Node, point: Vector3, way: Vector3, color: Color, size: float, has_ring: bool
) -> SpellBurst:
	var burst: SpellBurst = _build(way, color, size, has_ring)

	burst.position = point
	context.get_tree().root.add_child(burst)
	burst._run()

	return burst


static func sample(color: Color) -> SpellBurst:
	return _build(Vector3.FORWARD, color, 1.0, true)


static func _build(way: Vector3, color: Color, size: float, has_ring: bool) -> SpellBurst:
	var burst: SpellBurst = SpellBurst.new()

	burst._size = size
	burst._star.mesh = StarDart._star_quad()
	burst._ring.mesh = _ring_quad()
	burst._ring.visible = has_ring
	burst.add_child(_streaks(way, color, size))
	burst.add_child(_glitter(color, size))

	for part: MeshInstance3D in [burst._star, burst._ring]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_instance_shader_parameter(&"tint", color)
		burst.add_child(part)

	return burst


func _run() -> void:
	var motion: Tween = create_tween().set_parallel(true)

	_show_star(0.0)
	_show_ring(0.0)
	motion.tween_method(_show_star, 0.0, 1.0, STAR_SECONDS)
	motion.tween_method(_show_ring, 0.0, 1.0, RING_SECONDS)
	motion.tween_callback(queue_free).set_delay(LIFE_SECONDS)


func _show_star(share: float) -> void:
	_star.visible = share < 1.0
	_star.scale = Vector3.ONE * STAR_SIZE * _size * lerpf(0.5, 1.0, 1.0 - pow(1.0 - share, 3.0))
	_star.set_instance_shader_parameter(&"fade", 1.0 - share * share)


func _show_ring(share: float) -> void:
	_ring.scale = Vector3.ONE * RING_SIZE * _size * lerpf(0.4, 2.0, 1.0 - pow(1.0 - share, 2.6))
	_ring.set_instance_shader_parameter(&"fade", 1.0 - share)


static func _streaks(way: Vector3, color: Color, size: float) -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(roundi(STREAKS * size), STREAK_SECONDS)

	emitter.particle_flag_align_y = true
	emitter.direction = (way + Vector3.UP * 0.35).normalized()
	emitter.spread = 62.0
	emitter.initial_velocity_min = STREAK_SPEED.x * size
	emitter.initial_velocity_max = STREAK_SPEED.y * size
	emitter.damping_min = 8.0
	emitter.damping_max = 14.0
	emitter.gravity = Vector3.DOWN * 5.0
	emitter.scale_amount_min = 0.8
	emitter.scale_amount_max = 1.7 * size
	emitter.color = color.lerp(Color.WHITE, 0.35)

	return emitter


## Grains that hang and fall: what is left in the air of the hit.
static func _glitter(color: Color, size: float) -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(roundi(GLITTER * size), GLITTER_SECONDS)

	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = 0.25 * size
	emitter.direction = Vector3.UP
	emitter.spread = 90.0
	emitter.initial_velocity_min = 0.4
	emitter.initial_velocity_max = 1.8 * size
	emitter.damping_min = 1.0
	emitter.damping_max = 2.0
	emitter.gravity = Vector3.DOWN * 1.3
	emitter.scale_amount_min = 0.18
	emitter.scale_amount_max = 0.4
	emitter.color = color.lerp(Color.WHITE, 0.2)

	return emitter


static func _emitter(amount: int, seconds: float) -> CPUParticles3D:
	var emitter: CPUParticles3D = CPUParticles3D.new()

	emitter.mesh = HitSparks._streak()
	emitter.material_override = _light()
	emitter.amount = maxi(amount, 1)
	emitter.lifetime = seconds
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.local_coords = false
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.scale_amount_curve = HitSparks._fading(1.0, 0.0)
	emitter.emitting = true

	return emitter


## Brighter than white: the bloom of the scene takes it, in the colour of each particle.
static func _light() -> StandardMaterial3D:
	if _streak_material == null:
		_streak_material = StandardMaterial3D.new()
		_streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_streak_material.vertex_color_use_as_albedo = true
		_streak_material.albedo_color = Color(1.8, 1.8, 1.8)
		_streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_streak_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return _streak_material


static func _ring_quad() -> QuadMesh:
	if _ring_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()

		material.shader = RING_SHADER
		_ring_mesh = QuadMesh.new()
		_ring_mesh.material = material

	return _ring_mesh
