class_name HitSparks
extends Node3D
## A burst at the point where a blow meets a creature (review of 13/12: past the flash and the red
## vignette nothing told a hit had landed; Zelda draws an impact star, Elden Ring a burst with
## sparks). A bright star flashes on the spot, hot sparks fly back toward the striker and a puff of
## dust opens and drifts up; a blow caught on a shield throws more sparks and no dust. Runs in game
## time, independently of the two held poses (HitFreeze). Drawing only:
## damage, push and timings do not change. All numbers here are Claude's, the owner chose none.
## 23/12, from the film: the star was a soft cream ball and the sparks were round dots. Now the star
## has edges (two long rays, two short, a hot middle) and each spark is a streak along its flight
## that cools to orange, as in Genshin Impact; the burst grows with what the blow meant (size).

const SPARK_COLOR: Color = Color(2.6, 2.0, 1.1)
const DUST_COLOR: Color = Color(0.66, 0.6, 0.5, 0.55)
const SPARKS_ON_FLESH: int = 12
const SPARKS_ON_SHIELD: int = 22
const DUST_PUFFS: int = 8
const SPARK_SECONDS: float = 0.25
const DUST_SECONDS: float = 0.5
## The star: its width (m) at full size and how long it shows. The first try (sparks of 3.5 cm and
## puffs of 22 cm, no star) did not show at the fight camera's distance (recording of 13/12).
const STAR_SIZE: float = 0.75
## Half a star from its middle out: the tips of the long and of the short rays and the notch between
## two rays, as shares of half the size.
const STAR_LONG: float = 1.0
const STAR_SHORT: float = 0.5
const STAR_NOTCH: float = 0.1
const STAR_POINTS: int = 8
## A spark: length and width (m).
const STREAK: Vector2 = Vector2(0.24, 0.022)
const TINT_GLOW: float = 1.5
const TINT_DEPTH: float = 1.9
const EMBER_COLOR: Color = Color(1.0, 0.45, 0.14)
const STAR_SECONDS: float = 0.1
## Spark speed range (m/s) and the cone around the way back to the striker (degrees).
const SPARK_SPEED: Vector2 = Vector2(3.0, 6.5)
const SPARK_SPREAD: float = 55.0
const DUST_SPEED: Vector2 = Vector2(0.5, 1.4)
## The node leaves the tree once both bursts are over.
const LIFE_SECONDS: float = 0.6

static var _spark_material: StandardMaterial3D
static var _star_material: StandardMaterial3D
static var _dust_material: StandardMaterial3D
static var _star_mesh: ArrayMesh
static var _streak_mesh: ArrayMesh
static var _dust_mesh: QuadMesh
static var _thinning_gradient: Gradient
static var _cooling_gradient: Gradient
static var _fading_curves: Dictionary[Vector2, Curve] = {}
static var _round_spot_texture: GradientTexture2D


## Bursts at point in world, for a blow travelling along direction; caught on a shield if blocked.
## size: against the burst of a light cut (CombatFeel.BURST_BY_WEIGHT).
static func burst(
	world: Node, point: Vector3, direction: Vector3, is_blocked: bool, size: float = 1.0
) -> HitSparks:
	var sparks: HitSparks = build(direction, is_blocked, size)

	# Placed before it enters the tree, where the burst leaves at once: set afterwards every spark of
	# every blow came out at the origin of the world (20/12).
	sparks.top_level = true
	sparks.position = point
	world.add_child(sparks)

	if sparks.is_inside_tree():
		sparks.get_tree().create_timer(LIFE_SECONDS).timeout.connect(sparks.queue_free)

	return sparks


## The burst node, emitting as soon as it enters the tree.
static func build(direction: Vector3, is_blocked: bool, size: float = 1.0) -> HitSparks:
	var sparks: HitSparks = HitSparks.new()
	var back: Vector3 = (-direction.normalized() + Vector3.UP * 0.6).normalized()

	if back.is_zero_approx() or not back.is_finite():
		back = Vector3.UP

	sparks.add_child(_sparks(back, SPARKS_ON_SHIELD if is_blocked else SPARKS_ON_FLESH, size))

	if not is_blocked:
		sparks.add_child(_dust())

	sparks.add_child(_star(size))

	return sparks


## The star and the sparks in this colour (the orb, the ice); the dust stays dust. Less bright than
## the hot ones, or every colour burns out to white.
func tint(color: Color) -> void:
	var most: float = maxf(color.r, maxf(color.g, color.b))
	var deep: Color = Color(
		pow(color.r / most, TINT_DEPTH),
		pow(color.g / most, TINT_DEPTH),
		pow(color.b / most, TINT_DEPTH)
	)

	for emitter: CPUParticles3D in get_children():
		if emitter.material_override == _dust_material:
			continue

		emitter.color = Color(
			deep.r * TINT_GLOW / SPARK_COLOR.r,
			deep.g * TINT_GLOW / SPARK_COLOR.g,
			deep.b * TINT_GLOW / SPARK_COLOR.b
		)
		emitter.color_ramp = _thinning()


static func _sparks(back: Vector3, amount: int, size: float) -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(roundi(amount * size), SPARK_SECONDS, _spark_look())

	emitter.mesh = _streak()
	emitter.particle_flag_align_y = true
	emitter.direction = back
	emitter.spread = SPARK_SPREAD
	emitter.initial_velocity_min = SPARK_SPEED.x * size
	emitter.initial_velocity_max = SPARK_SPEED.y * size
	emitter.color_ramp = _cooling()
	emitter.gravity = Vector3.DOWN * 9.8
	emitter.damping_min = 4.0
	emitter.damping_max = 6.0
	emitter.scale_amount_curve = _fading(1.0, 0.0)

	return emitter


static func _dust() -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(DUST_PUFFS, DUST_SECONDS, _dust_look())

	if _dust_mesh == null:
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2(0.38, 0.38)

	emitter.mesh = _dust_mesh
	emitter.direction = Vector3.UP
	emitter.spread = 80.0
	emitter.initial_velocity_min = DUST_SPEED.x
	emitter.initial_velocity_max = DUST_SPEED.y
	emitter.gravity = Vector3.UP * 0.3
	emitter.damping_min = 2.0
	emitter.damping_max = 3.0
	emitter.scale_amount_curve = _fading(0.5, 1.4)
	emitter.color_ramp = _thinning()

	return emitter


static func _star(size: float) -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(1, STAR_SECONDS, _star_look())

	emitter.mesh = _star_shape()
	emitter.scale_amount_min = size
	emitter.scale_amount_max = size
	emitter.angle_min = -50.0
	emitter.angle_max = 50.0
	emitter.initial_velocity_min = 0.0
	emitter.initial_velocity_max = 0.0
	emitter.gravity = Vector3.ZERO
	emitter.scale_amount_curve = _fading(0.6, 1.0)
	emitter.color_ramp = _thinning()

	return emitter


static func _emitter(amount: int, seconds: float, look: Material) -> CPUParticles3D:
	var emitter: CPUParticles3D = CPUParticles3D.new()

	emitter.amount = amount
	emitter.lifetime = seconds
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.local_coords = false
	emitter.material_override = look
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.emitting = true

	return emitter


static func _fading(start: float, end: float) -> Curve:
	var key: Vector2 = Vector2(start, end)
	var cached: Curve = _fading_curves.get(key)

	if cached != null:
		return cached

	var curve: Curve = Curve.new()

	curve.max_value = maxf(start, end)
	curve.add_point(Vector2(0.0, start))
	curve.add_point(Vector2(1.0, end))
	_fading_curves[key] = curve

	return curve


static func _thinning() -> Gradient:
	if _thinning_gradient == null:
		_thinning_gradient = Gradient.new()
		_thinning_gradient.set_color(0, Color.WHITE)
		_thinning_gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))

	return _thinning_gradient


## White hot, then the ember, then gone.
static func _cooling() -> Gradient:
	if _cooling_gradient == null:
		_cooling_gradient = Gradient.new()
		_cooling_gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_cooling_gradient.colors = PackedColorArray(
			[Color.WHITE, EMBER_COLOR, Color(EMBER_COLOR, 0.0)]
		)

	return _cooling_gradient


## A thin spindle along Y, clear at the tail: two crossed blades, seen from any side.
static func _streak() -> ArrayMesh:
	var tool: SurfaceTool

	if _streak_mesh != null:
		return _streak_mesh

	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var half: Vector3 = side * STREAK.y * 0.5

		_add_triangle(
			tool,
			[Vector3.UP * STREAK.x * 0.5, half, -half],
			[Color.WHITE, Color.WHITE, Color.WHITE]
		)
		_add_triangle(
			tool,
			[Vector3.DOWN * STREAK.x * 0.5, -half, half],
			[Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color.WHITE]
		)

	_streak_mesh = tool.commit()

	return _streak_mesh


## The star in the plane of the screen: a hot middle and four rays that thin out to clear tips.
static func _star_shape() -> ArrayMesh:
	var tool: SurfaceTool
	var clear: Color = Color(1.0, 1.0, 1.0, 0.0)

	if _star_mesh != null:
		return _star_mesh

	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in STAR_POINTS:
		var rim: Array = [Vector3.ZERO, _star_point(index), _star_point(index + 1)]
		var is_ray: bool = index % 2 == 0
		var notch: Color = Color(1.0, 1.0, 1.0, 0.85)

		_add_triangle(
			tool, rim, [Color.WHITE, clear if is_ray else notch, notch if is_ray else clear]
		)

	_star_mesh = tool.commit()

	return _star_mesh


## The point index of the rim, around the middle: long ray, notch, short ray, notch and again.
static func _star_point(index: int) -> Vector3:
	var reaches: Array[float] = [STAR_LONG, STAR_NOTCH, STAR_SHORT, STAR_NOTCH]
	var reach: float = reaches[index % reaches.size()] * STAR_SIZE

	return Vector3.RIGHT.rotated(Vector3.BACK, TAU * index / STAR_POINTS) * reach


static func _add_triangle(tool: SurfaceTool, points: Array, colors: Array) -> void:
	for index in points.size():
		tool.set_color(colors[index])
		tool.add_vertex(points[index])


static func _spark_look() -> StandardMaterial3D:
	if _spark_material == null:
		_spark_material = _light_material(BaseMaterial3D.BILLBOARD_DISABLED)

	return _spark_material


static func _star_look() -> StandardMaterial3D:
	if _star_material == null:
		_star_material = _light_material(BaseMaterial3D.BILLBOARD_PARTICLES)

	return _star_material


## Light in the shape of the mesh, thinned by the color of its corners.
static func _light_material(billboard: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = billboard
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_color = SPARK_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return material


static func _dust_look() -> StandardMaterial3D:
	if _dust_material == null:
		_dust_material = _particle_material(DUST_COLOR)

	return _dust_material


static func _particle_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.albedo_texture = round_spot()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	return material


## A soft round spot, white in the middle and clear at the rim, so sparks and puffs are not squares.
static func round_spot() -> GradientTexture2D:
	if _round_spot_texture != null:
		return _round_spot_texture

	var spot: GradientTexture2D = GradientTexture2D.new()

	spot.gradient = _thinning()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.width = 32
	spot.height = 32
	_round_spot_texture = spot

	return spot
