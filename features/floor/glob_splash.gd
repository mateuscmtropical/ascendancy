class_name GlobSplash
extends CPUParticles3D
## The slime of a glob where it bursts (BogGlob): wet drops of its own colour thrown up and out
## that fall back. Drawing only. Claude's numbers, the owner chose none.

const DROPS: int = 150
const DROP_SECONDS: float = 0.95
const DROP_SIZE: float = 0.03
const SPEED: Vector2 = Vector2(2.6, 7.4)
## Its light on the ground round it.
const LIGHT_HEIGHT: float = 0.6
const LIGHT_SHARE: float = 0.7

static var _drop: SphereMesh
static var _shrink: Curve


## Drops from `at`, over the ground, as wide as `radius` (m) reaches.
static func burst(world: Node, at: Vector3, color: Color, radius: float) -> void:
	var splash: GlobSplash = GlobSplash.new()

	splash.color = color
	splash.emission_sphere_radius = radius * 0.3
	splash.initial_velocity_min = SPEED.x
	splash.initial_velocity_max = SPEED.y * radius / BogGlob.LUMP_RADIUS
	splash.top_level = true
	splash.position = at + Vector3.UP * 0.25
	world.add_child(splash)
	ShotContact.glow(world, at + Vector3.UP * LIGHT_HEIGHT, color, LIGHT_SHARE)


func _init() -> void:
	if _drop == null:
		_make_drop()

	mesh = _drop
	amount = DROPS
	lifetime = DROP_SECONDS
	one_shot = true
	explosiveness = 1.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particle_flag_align_y = true
	direction = Vector3.UP
	spread = 72.0
	gravity = Vector3.DOWN * 13.0
	scale_amount_min = 0.4
	scale_amount_max = 2.3
	scale_amount_curve = _shrink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = true
	finished.connect(queue_free)


static func _make_drop() -> void:
	var wet: StandardMaterial3D = StandardMaterial3D.new()

	wet.vertex_color_use_as_albedo = true
	wet.vertex_color_is_srgb = true
	wet.roughness = 0.08
	wet.rim_enabled = true
	wet.rim = 0.8
	wet.emission_enabled = true
	wet.emission = Color(0.03, 0.09, 0.03)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.albedo_color = Color(1.0, 1.0, 1.0, 0.86)
	_drop = SphereMesh.new()
	_drop.radius = DROP_SIZE
	# Long along its flight, as a drop is.
	_drop.height = DROP_SIZE * 4.6
	_drop.radial_segments = 8
	_drop.rings = 4
	_drop.material = wet
	_shrink = Curve.new()
	_shrink.add_point(Vector2(0.0, 1.0))
	_shrink.add_point(Vector2(0.7, 0.85))
	_shrink.add_point(Vector2(1.0, 0.0))
