class_name HitSparks
extends Node3D
## A burst at the point where a blow meets a creature (review of 13/12: past the flash and the red
## vignette nothing told a hit had landed; Zelda draws an impact star, Elden Ring a burst with
## sparks). A bright star flashes on the spot, hot sparks fly back toward the striker and a puff of
## dust opens and drifts up; a blow caught on a shield throws more sparks and no dust. Runs in game
## time, so the hit stop (HitStop) holds the burst in the air on the stopped frame. Drawing only:
## damage, push and timings do not change. All numbers here are Claude's, the owner chose none.

const SPARK_COLOR: Color = Color(2.6, 2.0, 1.1)
const DUST_COLOR: Color = Color(0.66, 0.6, 0.5, 0.55)
const SPARKS_ON_FLESH: int = 12
const SPARKS_ON_SHIELD: int = 22
const DUST_PUFFS: int = 8
const SPARK_SECONDS: float = 0.25
const DUST_SECONDS: float = 0.5
## The star: its width (m) at full size and how long it shows. The first try (sparks of 3.5 cm and
## puffs of 22 cm, no star) did not show at the fight camera's distance (recording of 13/12).
const STAR_SIZE: float = 0.6
const STAR_SECONDS: float = 0.1
## Spark speed range (m/s) and the cone around the way back to the striker (degrees).
const SPARK_SPEED: Vector2 = Vector2(3.0, 6.5)
const SPARK_SPREAD: float = 55.0
const DUST_SPEED: Vector2 = Vector2(0.5, 1.4)
## The node leaves the tree once both bursts are over.
const LIFE_SECONDS: float = 0.6

static var _spark_material: StandardMaterial3D
static var _dust_material: StandardMaterial3D


## Bursts at point in world, for a blow travelling along direction; caught on a shield if blocked.
static func burst(world: Node, point: Vector3, direction: Vector3, is_blocked: bool) -> HitSparks:
	var sparks: HitSparks = build(direction, is_blocked)

	# Placed before it enters the tree, where the burst leaves at once: set afterwards every spark of
	# every blow came out at the origin of the world (20/12).
	sparks.top_level = true
	sparks.position = point
	world.add_child(sparks)

	if sparks.is_inside_tree():
		sparks.get_tree().create_timer(LIFE_SECONDS).timeout.connect(sparks.queue_free)

	return sparks


## The burst node, emitting as soon as it enters the tree.
static func build(direction: Vector3, is_blocked: bool) -> HitSparks:
	var sparks: HitSparks = HitSparks.new()
	var back: Vector3 = (-direction.normalized() + Vector3.UP * 0.6).normalized()

	if back.is_zero_approx() or not back.is_finite():
		back = Vector3.UP

	sparks.add_child(_sparks(back, SPARKS_ON_SHIELD if is_blocked else SPARKS_ON_FLESH))

	if not is_blocked:
		sparks.add_child(_dust())

	sparks.add_child(_star())

	return sparks


static func _sparks(back: Vector3, amount: int) -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(amount, SPARK_SECONDS, _spark_look())
	var mesh: QuadMesh = QuadMesh.new()

	mesh.size = Vector2(0.08, 0.08)
	emitter.mesh = mesh
	emitter.direction = back
	emitter.spread = SPARK_SPREAD
	emitter.initial_velocity_min = SPARK_SPEED.x
	emitter.initial_velocity_max = SPARK_SPEED.y
	emitter.gravity = Vector3.DOWN * 9.8
	emitter.damping_min = 4.0
	emitter.damping_max = 6.0
	emitter.scale_amount_curve = _fading(1.0, 0.0)

	return emitter


static func _dust() -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(DUST_PUFFS, DUST_SECONDS, _dust_look())
	var mesh: QuadMesh = QuadMesh.new()

	mesh.size = Vector2(0.38, 0.38)
	emitter.mesh = mesh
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


static func _star() -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(1, STAR_SECONDS, _spark_look())
	var mesh: QuadMesh = QuadMesh.new()

	mesh.size = Vector2(STAR_SIZE, STAR_SIZE)
	emitter.mesh = mesh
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
	var curve: Curve = Curve.new()

	curve.max_value = maxf(start, end)
	curve.add_point(Vector2(0.0, start))
	curve.add_point(Vector2(1.0, end))

	return curve


static func _thinning() -> Gradient:
	var gradient: Gradient = Gradient.new()

	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))

	return gradient


static func _spark_look() -> StandardMaterial3D:
	if _spark_material == null:
		_spark_material = _particle_material(SPARK_COLOR)

	return _spark_material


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
	var spot: GradientTexture2D = GradientTexture2D.new()

	spot.gradient = _thinning()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.width = 32
	spot.height = 32

	return spot
