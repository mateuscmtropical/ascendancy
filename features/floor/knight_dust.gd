class_name KnightDust
extends CPUParticles3D
## The dust the forsworn knight's boots and blades raise (KnightWake): low torn mist that runs
## out along the floor from under him, in the cold of his hall. The round puffs of FallDust floated
## in a string behind him like cotton. Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_dust.gdshader")
const SECONDS: float = 0.75
## Clouds for each metre of size, and the size of one, in sizes of the burst.
const CLOUDS_PER_METRE: float = 9.0
const LEAST: int = 3
const CLOUD: float = 0.85
const THICKNESS: float = 0.55
## The middle of a cloud over the floor, in sizes of the burst.
const HEIGHT: float = 0.15
## How much of the speed goes the way asked for, and how much out to every side.
const PUSHED: float = 2.6
const SPILLED: float = 1.5

static var _look: ShaderMaterial


## A burst of this size (m) on the floor at point, driven along way (zero: to every side).
static func raise(world: Node, point: Vector3, size: float, way: Vector3 = Vector3.ZERO) -> void:
	var dust: KnightDust = KnightDust.new()

	dust._measure(size, way)
	dust.top_level = true
	dust.position = point + Vector3.UP * size * HEIGHT
	world.add_child(dust)
	dust.finished.connect(dust.queue_free)


func _measure(size: float, way: Vector3) -> void:
	var quad: QuadMesh = QuadMesh.new()
	var fades: Gradient = Gradient.new()
	var grows: Curve = Curve.new()

	quad.size = Vector2.ONE * size * CLOUD
	quad.material = _shared_look()
	fades.set_color(0, Color(1.0, 1.0, 1.0, THICKNESS))
	fades.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	grows.max_value = 1.6
	grows.add_point(Vector2(0.0, 0.7))
	grows.add_point(Vector2(1.0, 1.6))
	mesh = quad
	amount = maxi(roundi(size * CLOUDS_PER_METRE), LEAST)
	lifetime = SECONDS
	lifetime_randomness = 0.35
	one_shot = true
	explosiveness = 1.0
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	emission_ring_axis = Vector3.UP
	emission_ring_height = 0.0
	emission_ring_radius = size * 0.45
	emission_ring_inner_radius = size * 0.1
	direction = way if way != Vector3.ZERO else Vector3.RIGHT
	spread = 35.0 if way != Vector3.ZERO else 180.0
	flatness = 1.0
	initial_velocity_min = size * SPILLED
	initial_velocity_max = size * (PUSHED if way != Vector3.ZERO else SPILLED * 2.0)
	gravity = Vector3.UP * 0.35
	damping_min = size * 2.0
	damping_max = size * 3.5
	# not a turn: the seed of the noise of each cloud
	angle_min = 0.0
	angle_max = 360.0
	scale_amount_min = 0.6
	scale_amount_max = 1.15
	scale_amount_curve = grows
	color_ramp = fades
	emitting = true


static func _shared_look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK

	return _look
