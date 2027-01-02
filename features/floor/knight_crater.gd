class_name KnightCrater
extends Node3D
## The floor where the blade of the forsworn knight goes in with all he has (owner, 2026-12-31, on
## the fight he gave as a model: the slabs that stand up round the blow): a few slabs, none like
## another, that jump up round the place as the sides of a bowl, with stones thrown about; after a
## while they go back into the ground. Drawing only. Numbers of Claude, the owner chose none.

const STONE: Texture2D = preload("res://art/wilds/T_Boulder.png")
const CHIP: Mesh = preload("res://art/vfx/debris/rock_chunk.tres")
const COLOR: Color = Color(0.3, 0.3, 0.36)
const SLABS: int = 6
## How much of the ring each takes, against the others.
const SHARES: Vector2 = Vector2(0.55, 1.6)
## Of the radius: where a slab starts and where it ends; and how thick (m) it is.
const INNER: Vector2 = Vector2(0.12, 0.36)
const OUTER: Vector2 = Vector2(0.66, 1.14)
const THICKNESS: float = 0.2
## Between two slabs, as a share of one; how far (degrees) each one leans and how high (m) it is.
const GAP: float = 0.07
const LEANS: Vector2 = Vector2(7.0, 22.0)
const RISES: float = 0.05
const UP_SECONDS: float = 0.11
const STAYS_SECONDS: float = 2.6
const DOWN_SECONDS: float = 1.1
const CHIPS: int = 22

static var _look: StandardMaterial3D

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _stays: float = STAYS_SECONDS


## Where the blade stays in the floor the slabs stand for as long as it does: `stays` INF.
static func open(
	world: Node, spot: Vector3, radius: float, stays: float = STAYS_SECONDS
) -> KnightCrater:
	var crater: KnightCrater = KnightCrater.new()

	_dress()
	crater.top_level = true
	crater.position = spot
	world.add_child(crater)
	crater._stays = stays
	crater._break_up(radius)
	crater._throw_chips(radius)

	if stays < INF:
		crater.create_tween().tween_callback(crater.queue_free).set_delay(
			UP_SECONDS + stays + DOWN_SECONDS
		)

	return crater


## A slab that only lies there, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	var slab: MeshInstance3D = MeshInstance3D.new()

	_dress()
	slab.mesh = KnightCrater._slab(0.5, 1.0, RandomNumberGenerator.new())
	slab.material_override = _look

	return slab


static func _dress() -> void:
	if _look != null:
		return

	_look = StandardMaterial3D.new()
	_look.albedo_color = COLOR
	_look.albedo_texture = STONE
	_look.roughness = 0.95
	_look.uv1_triplanar = true
	_look.uv1_scale = Vector3.ONE * 0.55


## All the way round, one slab after the other.
func _break_up(radius: float) -> void:
	var shares: Array = range(SLABS).map(
		func(_slab: int) -> float: return _random.randf_range(SHARES.x, SHARES.y)
	)
	var whole: float = shares.reduce(func(sum: float, share: float) -> float: return sum + share)
	var turn: float = _random.randf() * TAU

	for share: float in shares:
		var half: float = PI * share / whole

		_raise(turn + half, half * (1.0 - GAP), radius)
		turn += half * 2.0


## A slab that way (rad), so wide to each side (rad).
func _raise(turn: float, half: float, radius: float) -> void:
	var slab: MeshInstance3D = MeshInstance3D.new()
	var lean: float = deg_to_rad(_random.randf_range(LEANS.x, LEANS.y))
	var out: Basis = Basis(Vector3.UP, turn)
	var stands: Transform3D = Transform3D(
		out * Basis(Vector3.RIGHT, -lean), Vector3.UP * RISES * _random.randf_range(0.0, 2.0)
	)
	var buried: Transform3D = Transform3D(out, Vector3.DOWN * THICKNESS * 1.6)
	var moving: Tween = create_tween()

	slab.mesh = _slab(half, radius, _random)
	slab.material_override = _look
	slab.transform = buried
	add_child(slab)
	(
		moving
		. tween_property(slab, ^"transform", stands, UP_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)

	if _stays == INF:
		return

	moving.tween_interval(_stays)
	moving.tween_property(slab, ^"transform", buried, DOWN_SECONDS).set_ease(Tween.EASE_IN)


## A slice of a broken ring, ahead (+Z) of the middle.
static func _slab(half: float, radius: float, random: RandomNumberGenerator) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var rim: PackedVector3Array = []

	for share: float in [-1.0, -0.35, 0.3, 1.0]:
		var turn: float = half * (share + random.randf_range(0.0, 0.25) * signf(-share))

		rim.append(_at(turn, radius * random.randf_range(OUTER.x, OUTER.y)))

	rim.append(_at(half, radius * random.randf_range(INNER.x, INNER.y)))
	rim.append(_at(-half, radius * random.randf_range(INNER.x, INNER.y)))
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)

	for index in range(1, rim.size() - 1):
		for corner: Vector3 in [rim[0], rim[index + 1], rim[index]]:
			tool.add_vertex(corner)

	for index in rim.size():
		var one: Vector3 = rim[index]
		var other: Vector3 = rim[(index + 1) % rim.size()]
		var down: Vector3 = Vector3.DOWN * THICKNESS

		for corner: Vector3 in [one, other, other + down, one, other + down, one + down]:
			tool.add_vertex(corner)

	tool.generate_normals()

	return tool.commit()


static func _at(turn: float, far: float) -> Vector3:
	return Vector3(sin(turn), 0.0, cos(turn)) * far


func _throw_chips(radius: float) -> void:
	var chips: CPUParticles3D = CPUParticles3D.new()

	chips.mesh = CHIP
	chips.material_override = _look
	chips.amount = CHIPS
	chips.lifetime = 1.3
	chips.lifetime_randomness = 0.3
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chips.emission_sphere_radius = radius * 0.4
	chips.direction = Vector3.UP
	chips.spread = 62.0
	chips.initial_velocity_min = 2.5
	chips.initial_velocity_max = 7.5
	chips.gravity = Vector3.DOWN * 15.0
	chips.angle_max = 360.0
	chips.angular_velocity_max = 400.0
	chips.scale_amount_min = 0.05
	chips.scale_amount_max = 0.2
	chips.position.y = 0.2
	add_child(chips)
	chips.emitting = true
