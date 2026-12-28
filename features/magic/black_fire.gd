class_name BlackFire
extends MeshInstance3D
## Curled tongues of black fire. One shared strip mesh per silhouette, even on a burning pack.
## Only the roots are fixed. The tips, broken edges and the current move in the shader.

enum Kind { AURA, BLADE, BURN, GROUND }

const SHADER: Shader = preload("res://art/shaders/black_fire.gdshader")
const STEPS: int = 16
const COUNT: Array[int] = [18, 25, 18, 16]
const HOT: Color = Color(2.8, 0.42, 1.65)
const DARK: Color = Color(0.02, 0.001, 0.04)

static var _meshes: Dictionary[Kind, ArrayMesh] = {}
static var _cinder: QuadMesh
static var _drift: ParticleProcessMaterial

var embers: GPUParticles3D = GPUParticles3D.new()


func _init(kind: Kind = Kind.AURA) -> void:
	if not _meshes.has(kind):
		_meshes[kind] = _weave(kind)

	mesh = _meshes[kind]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.65
	_seed_embers(kind)


func stoke(heat: float) -> void:
	set_instance_shader_parameter(&"heat", heat)
	embers.amount_ratio = minf(heat, 1.0)
	visible = heat > 0.01


static func burst(host: Node3D, point: Vector3, size: float) -> void:
	var shower: GPUParticles3D = GPUParticles3D.new()
	var sparks: ParticleProcessMaterial = _sparks().duplicate()

	sparks.spread = 130.0
	sparks.initial_velocity_min = 2.0 * size
	sparks.initial_velocity_max = 6.5 * size
	sparks.gravity = Vector3.DOWN * 5.5
	shower.amount = 48
	shower.lifetime = 0.52
	shower.one_shot = true
	shower.explosiveness = 0.95
	shower.process_material = sparks
	shower.draw_pass_1 = _cinder
	shower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shower.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	shower.top_level = true
	shower.finished.connect(shower.queue_free)
	host.add_child(shower)
	shower.global_position = point
	shower.restart()


func _seed_embers(kind: Kind) -> void:
	embers.process_material = _sparks()
	embers.draw_pass_1 = _cinder
	embers.amount = 24 if kind == Kind.BURN else 42
	embers.lifetime = 0.75
	embers.position.y = 0.22 if kind == Kind.GROUND else 0.72
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.visibility_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	add_child(embers)


static func _sparks() -> ParticleProcessMaterial:
	var look: StandardMaterial3D
	var ramp: GradientTexture1D

	if _drift != null:
		return _drift

	look = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	_cinder = QuadMesh.new()
	_cinder.size = Vector2(0.018, 0.045)
	_cinder.material = look
	ramp = GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.76, 1.0])
	ramp.gradient.colors = PackedColorArray([HOT, DARK, DARK, HOT])
	_drift = ParticleProcessMaterial.new()
	_drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_drift.emission_sphere_radius = 0.26
	_drift.direction = Vector3.UP
	_drift.spread = 48.0
	_drift.initial_velocity_min = 0.5
	_drift.initial_velocity_max = 1.7
	_drift.gravity = Vector3.UP * 0.8
	_drift.angular_velocity_min = -210.0
	_drift.angular_velocity_max = 210.0
	_drift.scale_min = 0.3
	_drift.scale_max = 1.0
	_drift.color_ramp = ramp

	return _drift


static func _weave(kind: Kind) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(look)

	for index in COUNT[kind]:
		_tongue(surface, kind, index)

	return surface.commit()


static func _tongue(surface: SurfaceTool, kind: Kind, index: int) -> void:
	var seed_angle: float = index * 2.39996
	var root: float = index / float(COUNT[kind])
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var reach: float = 0.68 + 0.32 * sin(seed_angle * 4.0)
	var width: float = lerpf(0.065, 0.16, reach)
	var vertex: int = index * (STEPS + 1) * 2
	var previous: Vector3 = _point(kind, Vector3(seed_angle, root, side), reach, -0.01)

	if kind == Kind.BLADE:
		width *= 0.53

	for step in (STEPS + 1) * 2:
		var edge: int = step % 2
		var t: float = float(step - edge) / (STEPS * 2)
		var point: Vector3 = _point(kind, Vector3(seed_angle, root, side), reach, t)

		surface.set_uv(Vector2(edge, t))
		surface.set_uv2(Vector2(seed_angle, width))
		surface.set_normal(previous.direction_to(point))
		surface.add_vertex(point)

		if edge == 1:
			previous = point

		if step >= 2:
			surface.add_index(vertex + step - 2)
			surface.add_index(vertex + step - 1)
			surface.add_index(vertex + step)


static func _point(kind: Kind, seed_data: Vector3, reach: float, t: float) -> Vector3:
	var angle: float = seed_data.x
	var ring: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var up: float = t * reach
	var wave: float = sin(t * TAU + angle) * t
	var side: float = seed_data.z

	match kind:
		Kind.BLADE:
			return (
				ring * (0.035 + up * 0.17 + wave * 0.05)
				+ Vector3.UP * (0.14 + seed_data.y + up * 0.42)
			)
		Kind.AURA:
			# Leave a window through the middle of the back, also in the player's view.
			return Vector3(
				side * (0.15 + seed_data.y * 0.28 + up * 0.44 + wave * 0.14),
				0.32 + seed_data.y * 0.92 + up,
				-0.1 + ring.z * 0.16 - t * 0.2
			)
		Kind.GROUND:
			return ring * (0.38 + wave * 0.13) + Vector3.UP * up * 0.75
		_:
			return (
				ring * (0.28 + up * 0.21 + wave * 0.1)
				+ Vector3.UP * (0.13 + seed_data.y * 0.9 + up)
			)
