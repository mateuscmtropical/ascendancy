class_name BlackFire
extends MeshInstance3D
## Curled tongues of black fire. One shared strip mesh per silhouette, even on a burning pack.
## Only the roots are fixed. The tips, broken edges and the current move in the shader.
## AURA rises off the back, SWIRL are the long strokes of ink that wind round who holds the sword,
## BLADE hugs the edges of the steel, BURN dresses who was cut, GROUND is left on the floor.

enum Kind { AURA, BLADE, BURN, GROUND, SWIRL }

const SHADER: Shader = preload("res://art/shaders/black_fire.gdshader")
const STEPS: int = 16
const SWIRL_STEPS: int = 44
const COUNT: Array[int] = [13, 22, 13, 11, 10]
## How thick the strokes of each silhouette are.
const THICK: Array[float] = [0.8, 0.42, 0.75, 0.55, 0.72]
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
const HOT: Color = Color(1.15, 0.38, 2.5)
const DARK: Color = Color(0.03, 0.004, 0.08)
const LIGHT: Color = Color(0.55, 0.28, 1.0)
const FLASH_ENERGY: float = 4.5
const FLASH_REACH: float = 7.0
const FLASH_SECONDS: float = 0.4
## An ember: a shard of black fire, long along its flight (m).
const SHARD: Vector2 = Vector2(0.012, 0.12)

static var _meshes: Dictionary[Kind, ArrayMesh] = {}
static var _cinder: ArrayMesh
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
	shower.amount = roundi(70 * size)
	shower.lifetime = 0.8
	shower.one_shot = true
	shower.explosiveness = 0.95
	shower.process_material = sparks
	shower.draw_pass_1 = _cinder
	shower.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	shower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shower.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	shower.top_level = true
	shower.finished.connect(shower.queue_free)
	host.add_child(shower)
	shower.global_position = point
	shower.restart()
	_flash(host, point, size)


func _seed_embers(kind: Kind) -> void:
	embers.process_material = _sparks()
	embers.draw_pass_1 = _cinder
	embers.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	embers.amount = 24 if kind == Kind.BURN else 40
	embers.lifetime = 1.1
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
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	_cinder = _shard(look)
	ramp = GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.7, 1.0])
	ramp.gradient.colors = PackedColorArray([HOT, LIGHT, DARK, Color(DARK, 0.0)])
	_drift = ParticleProcessMaterial.new()
	_drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_drift.emission_sphere_radius = 0.26
	_drift.direction = Vector3.UP
	_drift.spread = 48.0
	_drift.initial_velocity_min = 0.5
	_drift.initial_velocity_max = 1.7
	_drift.gravity = Vector3.UP * 0.8
	_drift.turbulence_enabled = true
	_drift.turbulence_noise_strength = 1.1
	_drift.turbulence_noise_scale = 3.0
	_drift.turbulence_influence_min = 0.05
	_drift.turbulence_influence_max = 0.18
	_drift.scale_min = 0.3
	_drift.scale_max = 1.0
	_drift.color_ramp = ramp

	return _drift


static func _weave(kind: Kind) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	look.set_shader_parameter(&"noise", NOISE)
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
	var width: float = lerpf(0.065, 0.16, reach) * THICK[kind]
	var steps: int = SWIRL_STEPS if kind == Kind.SWIRL else STEPS
	var vertex: int = index * (steps + 1) * 2
	var previous: Vector3 = _point(kind, Vector3(seed_angle, root, side), reach, -0.01)

	surface.set_color(Color(float(kind == Kind.SWIRL), 0.0, 0.0))

	for step in (steps + 1) * 2:
		var edge: int = step % 2
		var t: float = float(step - edge) / (steps * 2)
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


## A stroke that leaves his back low, opens to one side and winds round in front of him, high or
## low, never across the middle: the camera is behind.
static func _swirl(seed_data: Vector3, t: float) -> Vector3:
	var side: float = seed_data.z
	var turn: float = PI * (1.0 + side * (0.12 + t * (0.75 + 0.25 * sin(seed_data.x))))
	var far: float = 0.3 + (0.95 + 0.4 * sin(seed_data.x * 3.0)) * pow(t, 0.7)
	var high: float = (
		lerpf(0.2, 1.35, seed_data.y)
		+ sin(t * PI * 1.15 + seed_data.x) * 0.34
		+ t * lerpf(-0.2, 0.95, seed_data.y)
	)

	return Vector3(sin(turn) * far, maxf(high, 0.08), cos(turn) * far)


## The light of a burst on what stands around it.
static func _flash(host: Node3D, point: Vector3, size: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fade: Tween

	light.light_color = LIGHT
	light.light_energy = FLASH_ENERGY * size
	light.omni_range = FLASH_REACH
	light.top_level = true
	host.add_child(light)
	light.global_position = point
	fade = light.create_tween()
	(
		fade
		. tween_property(light, "light_energy", 0.0, FLASH_SECONDS)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	fade.tween_callback(light.queue_free)


## Two crossed splinters along Y, pointed at both ends.
static func _shard(look: Material) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()

	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(look)

	for wide: Vector3 in [Vector3.RIGHT * SHARD.x, Vector3.BACK * SHARD.x]:
		for corner: Vector3 in [
			Vector3.UP * SHARD.y * 0.35, wide, -wide, -wide, wide, Vector3.DOWN * SHARD.y * 0.65
		]:
			surface.set_color(Color.WHITE)
			surface.add_vertex(corner)

	return surface.commit()


static func _point(kind: Kind, seed_data: Vector3, reach: float, t: float) -> Vector3:
	var angle: float = seed_data.x
	var ring: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var up: float = t * reach
	var wave: float = sin(t * TAU + angle) * t
	var side: float = seed_data.z

	match kind:
		Kind.BLADE:
			return (
				Vector3(side * 0.055, 0.0, ring.z * 0.02)
				+ ring * (up * 0.09 + wave * 0.04)
				+ Vector3.UP * (0.16 + seed_data.y * 0.95 + up * 0.5)
			)
		Kind.AURA:
			# Leave a window through the middle of the back, also in the player's view.
			return Vector3(
				side * (0.15 + seed_data.y * 0.28 + up * 0.44 + wave * 0.14),
				0.32 + seed_data.y * 0.92 + up * 0.8,
				-0.14 + ring.z * 0.1 - t * (0.35 + 0.3 * reach)
			)
		Kind.SWIRL:
			return _swirl(seed_data, t)
		Kind.GROUND:
			return ring * (0.38 + wave * 0.13) + Vector3.UP * up * 0.75
		_:
			return (
				ring * (0.28 + up * 0.21 + wave * 0.1)
				+ Vector3.UP * (0.13 + seed_data.y * 0.9 + up)
			)
