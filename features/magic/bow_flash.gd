class_name BowFlash
extends Node3D
## The burst of light of the spirit bow: as it takes shape, as the string is let go and where an
## arrow strikes. A great flare, a ring that opens across the way of the arrow, rays thrown along
## it, motes that hang in the air and a light that reaches the ground and the hero. Its size is the
## level's. Meshes and materials are shared. Look only, numbers of Claude.

const FLARE_SECONDS: float = 0.2
const RING_SECONDS: float = 0.34
const LIGHT_SECONDS: float = 0.24
const LIFE_SECONDS: float = 1.7
const FLARE_METRES: float = 2.1
const RING_METRES: float = 1.5
const LIGHT_ENERGY: float = 5.5
const LIGHT_RANGE: float = 7.5
const RAYS: int = 26
const RAY_SPEED: Vector2 = Vector2(6.0, 19.0)
const RAY_SECONDS: float = 0.32
const MOTES: int = 22
const MOTE_SECONDS: float = 1.5
const MOTE_METRES: float = 0.075

static var _mote_mesh: QuadMesh

var _size: float = 1.0
var _flare: MeshInstance3D = MeshInstance3D.new()
var _inner: MeshInstance3D = MeshInstance3D.new()
var _ring: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()


## spread: how far the rays open from way (degrees).
static func burst(
	context: Node, point: Vector3, way: Vector3, color: Color, size: float, spread: float = 16.0
) -> BowFlash:
	var flash: BowFlash = _build(way, color, size, spread)

	flash.position = point
	context.get_tree().root.add_child(flash)
	flash._run()

	return flash


static func sample(color: Color) -> BowFlash:
	return _build(Vector3.FORWARD, color, 1.0, 16.0)


static func _build(way: Vector3, color: Color, size: float, spread: float) -> BowFlash:
	var flash: BowFlash = BowFlash.new()

	flash._size = size
	flash._flare.mesh = StarDart._star_quad()
	flash._inner.mesh = StarDart._star_quad()
	flash._ring.mesh = SpellBurst._ring_quad()
	flash._ring.set_instance_shader_parameter(&"is_flat", 1.0)
	flash._ring.basis = MagicArrow._along(way)
	flash._light.light_color = color
	flash._light.omni_range = LIGHT_RANGE * sqrt(size)
	flash._flare.set_instance_shader_parameter(&"tint", color)
	flash._inner.set_instance_shader_parameter(&"tint", color.lerp(Color.WHITE, 0.6))
	flash._ring.set_instance_shader_parameter(&"tint", color)

	for part: MeshInstance3D in [flash._flare, flash._inner, flash._ring]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash.add_child(part)

	flash.add_child(flash._light)
	flash.add_child(_rays(way, color, size, spread))
	flash.add_child(motes(color, roundi(MOTES * size), 0.25 * size, true))

	return flash


func _run() -> void:
	var motion: Tween = create_tween().set_parallel(true)

	_show_flare(0.0)
	_show_ring(0.0)
	_show_light(0.0)
	motion.tween_method(_show_flare, 0.0, 1.0, FLARE_SECONDS)
	motion.tween_method(_show_ring, 0.0, 1.0, RING_SECONDS)
	motion.tween_method(_show_light, 0.0, 1.0, LIGHT_SECONDS)
	motion.tween_callback(queue_free).set_delay(LIFE_SECONDS)


func _show_flare(share: float) -> void:
	var opened: float = 1.0 - pow(1.0 - share, 4.0)

	for part: MeshInstance3D in [_flare, _inner]:
		part.visible = share < 1.0
		part.set_instance_shader_parameter(&"fade", 1.0 - share * share)

	_flare.scale = Vector3.ONE * FLARE_METRES * _size * lerpf(0.45, 1.0, opened)
	_inner.scale = _flare.scale * lerpf(0.62, 0.2, share)


func _show_ring(share: float) -> void:
	_ring.visible = share < 1.0
	_ring.scale = Vector3.ONE * RING_METRES * _size * lerpf(0.2, 1.6, 1.0 - pow(1.0 - share, 2.6))
	_ring.set_instance_shader_parameter(&"fade", 1.0 - share)


func _show_light(share: float) -> void:
	_light.visible = share < 1.0
	_light.light_energy = LIGHT_ENERGY * sqrt(_size) * pow(1.0 - share, 2.0)


static func _rays(way: Vector3, color: Color, size: float, spread: float) -> CPUParticles3D:
	var rays: CPUParticles3D = SpellBurst._emitter(roundi(RAYS * size), RAY_SECONDS)

	rays.particle_flag_align_y = true
	rays.direction = way
	rays.spread = spread
	rays.initial_velocity_min = RAY_SPEED.x * sqrt(size)
	rays.initial_velocity_max = RAY_SPEED.y * sqrt(size)
	rays.damping_min = 14.0
	rays.damping_max = 30.0
	rays.gravity = Vector3.ZERO
	rays.scale_amount_min = 1.0
	rays.scale_amount_max = 2.6 * sqrt(size)
	rays.color = deep(color).lerp(Color.WHITE, 0.25)

	return rays


## The colour of the small lights: burning, they all went to the same white.
static func deep(color: Color) -> Color:
	return Color(color.r * color.r, color.g * color.g, color.b * color.b)


## Soft round lights that drift up and go out, thrown at once or shed all the time.
static func motes(color: Color, amount: int, radius: float, is_thrown: bool) -> CPUParticles3D:
	var grains: CPUParticles3D = CPUParticles3D.new()

	grains.mesh = _mote()
	grains.amount = maxi(amount, 1)
	grains.lifetime = MOTE_SECONDS
	grains.one_shot = is_thrown
	grains.explosiveness = 1.0 if is_thrown else 0.0
	grains.local_coords = false
	grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	grains.emission_sphere_radius = radius
	grains.direction = Vector3.UP
	grains.spread = 180.0 if is_thrown else 60.0
	grains.gravity = Vector3.UP * 0.5
	grains.initial_velocity_min = 0.6 if is_thrown else 0.1
	grains.initial_velocity_max = 3.4 if is_thrown else 0.5
	grains.damping_min = 2.0 if is_thrown else 0.0
	grains.damping_max = 4.0 if is_thrown else 0.2
	grains.scale_amount_min = 0.25
	grains.scale_amount_max = 1.0
	grains.scale_amount_curve = HitSparks._fading(1.0, 0.0)
	grains.color = deep(color)
	grains.emitting = true

	return grains


static func _mote() -> QuadMesh:
	if _mote_mesh == null:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		var glow: GradientTexture2D = GradientTexture2D.new()
		var ramp: Gradient = Gradient.new()

		ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 1.0])
		ramp.colors = PackedColorArray(
			[Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)]
		)
		glow.gradient = ramp
		glow.width = 64
		glow.height = 64
		glow.fill = GradientTexture2D.FILL_RADIAL
		glow.fill_from = Vector2(0.5, 0.5)
		glow.fill_to = Vector2(1.0, 0.5)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.vertex_color_use_as_albedo = true
		material.albedo_color = Color(1.25, 1.25, 1.25)
		material.albedo_texture = glow
		_mote_mesh = QuadMesh.new()
		_mote_mesh.size = Vector2.ONE * MOTE_METRES
		_mote_mesh.material = material

	return _mote_mesh
