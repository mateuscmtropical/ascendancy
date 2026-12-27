class_name GlobSplash
extends CPUParticles3D
## The slime of a glob where it bursts (BogGlob): wet drops of its own colour thrown up and out
## that fall back. Drawing only. Claude's numbers, the owner chose none.

const DROPS: int = 46
const DROP_SECONDS: float = 0.7
const DROP_SIZE: float = 0.05
const SPEED: Vector2 = Vector2(2.4, 5.6)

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
	direction = Vector3.UP
	spread = 62.0
	gravity = Vector3.DOWN * 13.0
	scale_amount_min = 0.5
	scale_amount_max = 1.6
	scale_amount_curve = _shrink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = true
	finished.connect(queue_free)


static func _make_drop() -> void:
	var wet: StandardMaterial3D = StandardMaterial3D.new()

	wet.vertex_color_use_as_albedo = true
	wet.vertex_color_is_srgb = true
	wet.roughness = 0.12
	_drop = SphereMesh.new()
	_drop.radius = DROP_SIZE
	_drop.height = DROP_SIZE * 2.0
	_drop.radial_segments = 8
	_drop.rings = 4
	_drop.material = wet
	_shrink = Curve.new()
	_shrink.add_point(Vector2(0.0, 1.0))
	_shrink.add_point(Vector2(0.7, 0.85))
	_shrink.add_point(Vector2(1.0, 0.0))
