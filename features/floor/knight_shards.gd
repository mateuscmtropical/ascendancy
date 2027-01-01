class_name KnightShards
extends CPUParticles3D
## Splinters of the power of the forsworn knight: small rhombs of light that glitter as they turn
## and go out (owner, 2026-12-31, on the film he sent: "mais efeitos, poder, particulas"). They fall
## off the blade of the great sword, pour out of it in a cut and burst out of the floor where it
## comes down; as streaks they fly along their way, as sparks do. Those of a fire are embers,
## smaller and never white. Drawing only. Numbers of Claude, the owner chose none.

const RHOMB: Vector2 = Vector2(0.055, 0.15)
const EMBER: Vector2 = Vector2(0.036, 0.08)
const STREAK: Vector2 = Vector2(0.024, 0.34)
## How much brighter than its colour a splinter is.
const GLOW: float = 2.8
## Of that light an ember has this share, as it leaves, a little later and as it goes out: with more
## of it the screen shows it white.
const HOT: Color = Color(0.56, 0.2, 0.03)
const WARM: Color = Color(0.4, 0.08, 0.008)
const DYING: Color = Color(0.2, 0.022, 0.002, 0.0)
## Nearer than this (m) to the eye they are gone, and from so far on they are whole: one that went
## by in front of it covered a tenth of the sight.
const NEAR: Vector2 = Vector2(0.8, 3.0)
const TURNS_PER_SECOND: float = 1.6

static var _meshes: Dictionary[Vector2, ArrayMesh] = {}


## `count` of them, each for `seconds`; nothing leaves until it is told to emit.
func _init(count: int, seconds: float, color: Color, is_streak: bool = false) -> void:
	var shrinks: Curve = Curve.new()

	mesh = _rhomb(STREAK if is_streak else EMBER if _is_of_fire(color) else RHOMB)
	amount = count
	lifetime = seconds
	lifetime_randomness = 0.5
	emitting = false
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particle_flag_align_y = is_streak
	particle_flag_rotate_y = not is_streak
	angle_max = 360.0
	angular_velocity_min = -360.0 * TURNS_PER_SECOND
	angular_velocity_max = 360.0 * TURNS_PER_SECOND
	scale_amount_min = 0.45
	scale_amount_max = 1.25
	shrinks.add_point(Vector2(0.0, 1.0))
	shrinks.add_point(Vector2(0.55, 0.75))
	shrinks.add_point(Vector2(1.0, 0.0))
	scale_amount_curve = shrinks
	tint(color)


## White as they leave, then his colour; of a fire, yellow, orange and then red.
func tint(color: Color) -> void:
	var cools: Gradient = Gradient.new()
	var is_ember: bool = _is_of_fire(color)

	cools.set_color(0, HOT if is_ember else color.lerp(Color.WHITE, 0.6))
	cools.set_color(1, DYING if is_ember else Color(color, 0.0))
	cools.add_point(0.35, WARM if is_ember else color)
	color_ramp = cools


static func _is_of_fire(color: Color) -> bool:
	return color.r > color.b


## They come from the whole length of a blade, `box` (m) about its middle.
func along(middle: Vector3, box: Vector3) -> KnightShards:
	position = middle
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = box

	return self


## They are thrown this way, within `cone` degrees of it, at so many metres a second (least, most).
func thrown(way: Vector3, cone: float, speed: Vector2, falls: float, drag: float) -> KnightShards:
	direction = way
	spread = cone
	initial_velocity_min = speed.x
	initial_velocity_max = speed.y
	gravity = Vector3.DOWN * falls
	damping_min = drag * 0.5
	damping_max = drag

	return self


## All at once, each time it is restarted.
func in_a_burst() -> KnightShards:
	one_shot = true
	explosiveness = 0.92
	top_level = true

	return self


## Two long triangles base to base.
static func _rhomb(size: Vector2) -> ArrayMesh:
	if not _meshes.has(size):
		var tool: SurfaceTool = SurfaceTool.new()
		var side: Vector3 = Vector3.RIGHT * size.x * 0.5
		var end: Vector3 = Vector3.UP * size.y * 0.5

		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(_light())

		for corner: Vector3 in [end, side, -side, -end, -side, side]:
			tool.add_vertex(corner)

		_meshes[size] = tool.commit()

	return _meshes[size]


static func _light() -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()

	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(GLOW, GLOW, GLOW)
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = NEAR.x
	look.distance_fade_max_distance = NEAR.y

	return look
