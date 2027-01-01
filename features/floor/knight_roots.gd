class_name KnightRoots
extends MeshInstance3D
## Lightning that takes root in the floor (owner, 2026-12-31, on the fight he gave as a model for
## the forsworn knight: "o chão rachando em raios"): threads that fork and run out from one place,
## white, then of his colour, then deeper. Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_roots.gdshader")
const GROWN: StringName = &"grown"
const AGE: StringName = &"age"
## The fence they do not go past (KnightSnare): a triangle round the middle, turned so much (rad),
## with its sides so far from it (m; 0: none).
const FENCE: StringName = &"fence"
const SHAPES: int = 4
const ARMS: int = 9
## Of the way a thread goes, in radii: each joint, how much it turns there (rad), and how strongly
## it comes back to the straight way out.
const STEP: float = 0.075
const BENDS: float = 0.75
const STRAIGHTENS: float = 0.35
const REACH: Vector2 = Vector2(0.62, 1.0)
## A thread forks at a joint with this chance, this far (rad) aside, and the fork is this much of
## what was left of it and of its width.
const FORK_CHANCE: float = 0.5
const FORK_TURN: Vector2 = Vector2(0.45, 1.05)
const FORK_LENGTH: float = 0.62
const FORK_WIDTH: float = 0.52
const FORKS: int = 3
## Above the folds of the carpet of his hall.
const LIFT: float = 0.135
## Width of the thickest thread for each metre the root is wide, and at least (m).
const WIDTH: float = 0.011
const LEAST_WIDTH: float = 0.024
const SECONDS: float = 1.5
const GROW_SECONDS: float = 0.12

static var _shapes: Array[ArrayMesh] = []
static var _look: ShaderMaterial

var _seconds: float = SECONDS
var _grows: float = GROW_SECONDS
var _age: float = 0.0


## One at `spot` of the world, `radius` metres to its ends, that takes `grows` seconds to get there
## and is gone in `seconds`.
static func spread(
	world: Node,
	spot: Vector3,
	radius: float,
	color: Color,
	seconds: float = SECONDS,
	grows: float = GROW_SECONDS
) -> KnightRoots:
	var roots: KnightRoots = sample()

	roots._seconds = seconds
	roots._grows = grows
	roots.top_level = true
	roots.extra_cull_margin = 0.5
	roots.position = spot + Vector3.UP * LIFT
	roots.rotation.y = randf() * TAU
	roots.scale = Vector3(radius, 1.0, radius)
	roots.set_instance_shader_parameter(&"power", color)
	roots.set_instance_shader_parameter(&"width", maxf(WIDTH * radius * 2.0, LEAST_WIDTH))
	roots.set_instance_shader_parameter(&"variety", randf())
	roots.set_instance_shader_parameter(GROWN, 0.0)
	world.add_child(roots)

	return roots


## One that only stands there, for who draws it before its time (KnightStorm.warm).
static func sample() -> KnightRoots:
	var roots: KnightRoots = KnightRoots.new()

	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK

		for shape in SHAPES:
			_shapes.append(_shape(shape))

	roots._seconds = INF
	roots.mesh = _shapes.pick_random()
	roots.material_override = _look
	roots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return roots


## Under who runs from it.
func move_to(spot: Vector3) -> void:
	global_position = spot + Vector3.UP * LIFT


## All of it out and white again, and gone in so many seconds from now.
func flare(seconds: float) -> void:
	_seconds = seconds
	_grows = GROW_SECONDS
	_age = GROW_SECONDS


func _process(delta: float) -> void:
	_age += delta

	if _age >= _seconds:
		queue_free()

		return

	set_instance_shader_parameter(GROWN, ease(minf(_age / _grows, 1.0), 0.6))
	set_instance_shader_parameter(AGE, maxf(inverse_lerp(_grows, _seconds, _age), 0.0))


static func _shape(variety: int) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = 1231 + variety
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ground(tool)

	for arm in ARMS:
		var heading: float = TAU * (arm + random.randf_range(-0.32, 0.32)) / ARMS

		_grow(
			tool,
			Vector3.ZERO,
			Vector2(heading, random.randf_range(REACH.x, REACH.y)),
			Vector2(1.0, 0.0),
			FORKS,
			random
		)

	return tool.commit()


## A thread from there. way: where it heads (rad) and how long it is; thread: its share of the width
## and how far out it starts.
static func _grow(
	tool: SurfaceTool,
	from: Vector3,
	way: Vector2,
	thread: Vector2,
	forks: int,
	random: RandomNumberGenerator
) -> void:
	var points: PackedVector3Array = [from]
	var heading: float = way.x
	var steps: int = maxi(roundi(way.y / STEP), 2)

	for step in range(1, steps + 1):
		heading = lerpf(heading + random.randf_range(-BENDS, BENDS), way.x, STRAIGHTENS)
		points.append(points[-1] + Vector3(sin(heading), 0.0, cos(heading)) * STEP)

		if forks > 0 and step < steps and random.randf() < FORK_CHANCE:
			var side: float = 1.0 if random.randf() < 0.5 else -1.0

			_grow(
				tool,
				points[-1],
				Vector2(
					heading + side * random.randf_range(FORK_TURN.x, FORK_TURN.y),
					way.y * (1.0 - float(step) / steps) * FORK_LENGTH
				),
				Vector2(thread.x * FORK_WIDTH, thread.y + step * STEP),
				forks - 1,
				random
			)

	KnightBolt.add_ribbon(tool, points, thread.x, 0.0, Vector2(thread.y, thread.y + steps * STEP))


## The light it throws on the floor: a square to its ends.
static func _add_ground(tool: SurfaceTool) -> void:
	for corner: Vector2 in [
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
	]:
		tool.set_color(Color.BLACK)
		tool.set_normal(Vector3.UP)
		tool.set_uv(corner)
		tool.set_uv2(Vector2.ZERO)
		tool.add_vertex(Vector3(corner.x * 2.0 - 1.0, -0.004, corner.y * 2.0 - 1.0))
