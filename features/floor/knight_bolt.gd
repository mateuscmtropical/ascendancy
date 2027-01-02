class_name KnightBolt
extends MeshInstance3D
## Lightning between two places (owner, 2026-12-31, on the fight he gave as a model for the forsworn
## knight): a broken thread with branches that leave it. It jumps from one shape to another while it
## lives and goes out in a blink. Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_bolt.gdshader")
const WIDTH: StringName = &"width"
const STRENGTH: StringName = &"strength"
const DRAWN: StringName = &"drawn"
## Shapes to jump between. The way from end to end is broken in two so many times; the first time
## its middle strays this far (in lengths), and each time after it this share of the time before.
const SHAPES: int = 8
const BREAKS: int = 6
const STRAYS: float = 0.04
const ROUGHNESS: float = 0.62
## Long and as thin as hairs.
const BRANCHES: int = 7
const BRANCH_BREAKS: int = 4
const BRANCH_LENGTH: Vector2 = Vector2(0.1, 0.34)
const BRANCH_WIDTH: float = 0.3
## It takes another shape every so many seconds.
const JUMP_SECONDS: float = 0.055
## It comes out of its root in this long, and this is the share of its life in which it goes out.
const DRAW_SECONDS: float = 0.05
const DYING: float = 0.6
## As it goes out it thins down to this share of its width.
const THINS: float = 0.35
## Two ends closer than this (m) make no bolt.
const LEAST: float = 0.05
## Out of the sky: from how high (m), how wide and for how long; and the thinner ones that come down
## with it, as shares of that width, this far (m) from it at most.
const SKY_HEIGHT: float = 16.0
const SKY_WIDTH: float = 0.08
const SKY_SECONDS: float = 0.55
const SKY_THREADS: Array[float] = [0.45, 0.3]
const SKY_SPREADS: float = 0.9
const GLARE_SECONDS: float = 0.35
## The ones that jump out of the floor: how far (m), how wide and for how long.
const SPIT: Vector2 = Vector2(0.7, 1.7)
const SPIT_WIDTH: float = 0.035
const SPIT_SECONDS: float = 0.24
## The ones that leap off a blade as it cuts: how far (m), how far aside of the way of the cut, how
## wide and for how long.
const LEAP: Vector2 = Vector2(0.9, 2.1)
const LEAP_ASIDE: float = 1.1
const LEAP_WIDTH: float = 0.04
const LEAP_SECONDS: float = 0.24
## One of the sky lights the floor all around, white: its light, from how high (m) above the spot.
const FLASH: Vector2 = Vector2(20.0, 20.0)
const FLASH_HEIGHT: float = 5.0

static var _shapes: Array[ArrayMesh] = []
static var _look: ShaderMaterial

## Where it goes from and to, asked for at every frame: [from, to]. None: it stays where it is.
var ends: Callable

var _width: float = 0.05
var _seconds: float = INF
var _age: float = 0.0
var _until_jump: float = 0.0


## One from here to there, `width` metres wide, that goes out in so many seconds.
static func strike(
	world: Node, from: Vector3, to: Vector3, width: float, seconds: float, color: Color
) -> KnightBolt:
	var bolt: KnightBolt = _make(width, color)

	bolt._seconds = seconds
	world.add_child(bolt)
	bolt.stretch(from, to)

	return bolt


## One that goes on until it is let go, between the two places that `between` says.
static func hold(world: Node, between: Callable, width: float, color: Color) -> KnightBolt:
	var bolt: KnightBolt = _make(width, color)

	bolt.ends = between
	world.add_child(bolt)
	bolt._follow()

	return bolt


## One out of the sky to there, `width` metres wide, and thinner ones beside it.
static func from_sky(world: Node, to: Vector3, color: Color, width: float = SKY_WIDTH) -> void:
	for share: float in [1.0] + SKY_THREADS:
		var aside: Vector3 = Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 2.0
		var from: Vector3 = to + Vector3.UP * SKY_HEIGHT + aside * SKY_HEIGHT * 0.15
		var down: Vector3 = to if share == 1.0 else to + aside * SKY_SPREADS

		strike(world, from, down, width * share, SKY_SECONDS * randf_range(0.7, 1.0), color)


## So many jump out of the floor there, each its own way.
static func spit(world: Node, spot: Vector3, color: Color, many: int) -> void:
	for bolt in many:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, randf() * TAU) + Vector3.UP * randf()

		strike(
			world,
			spot + Vector3.UP * KnightRoots.LIFT,
			spot + way * randf_range(SPIT.x, SPIT.y),
			SPIT_WIDTH,
			SPIT_SECONDS,
			color
		)


## So many leap off there, more or less that way.
static func leap(world: Node, from: Vector3, way: Vector3, color: Color, many: int) -> void:
	for bolt in many:
		var aside: Vector3 = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0
		var goes: Vector3 = (way.normalized() + aside * LEAP_ASIDE).normalized()

		strike(
			world, from, from + goes * randf_range(LEAP.x, LEAP.y), LEAP_WIDTH, LEAP_SECONDS, color
		)


## All the place is lit for a blink, as by lightning.
static func flash(world: Node, spot: Vector3, color: Color) -> void:
	glare(world, spot + Vector3.UP * FLASH_HEIGHT, color.lerp(Color.WHITE, 0.5), FLASH)


## The light it throws on what is around, gone in a blink. glow: its energy and how far it goes (m).
static func glare(world: Node, spot: Vector3, color: Color, glow: Vector2) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fading: Tween

	light.light_color = color.lerp(Color.WHITE, 0.35)
	light.light_energy = glow.x
	light.omni_range = glow.y
	light.shadow_enabled = false
	light.top_level = true
	light.position = spot
	world.add_child(light)
	fading = light.create_tween()
	fading.tween_property(light, ^"light_energy", 0.0, GLARE_SECONDS).set_ease(Tween.EASE_OUT)
	fading.tween_callback(light.queue_free)


static func _make(width: float, color: Color) -> KnightBolt:
	var bolt: KnightBolt = KnightBolt.new()

	if _look == null:
		_look = look()

		for shape in SHAPES:
			_shapes.append(_shape(shape))

	bolt.top_level = true
	bolt.material_override = _look
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.extra_cull_margin = 0.5
	bolt.set_instance_shader_parameter(&"power", color)
	bolt.set_instance_shader_parameter(WIDTH, width)
	bolt._width = width
	bolt._jump()

	return bolt


## One that only stands there, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	return _make(0.1, Color.WHITE)


## A material of its own (KnightThread has another mesh).
static func look() -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = LOOK

	return material


## Goes out from now on.
func let_go(seconds: float) -> void:
	_seconds = _age + seconds / DYING


func stretch(from: Vector3, to: Vector3) -> void:
	var way: Vector3 = to - from
	var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.9 else Vector3.RIGHT

	visible = way.length() > LEAST

	if visible:
		global_transform = Transform3D(
			Basis.looking_at(way, up, true).scaled_local(Vector3.ONE * way.length()), from
		)


func _process(delta: float) -> void:
	var left: float = (1.0 - _age / _seconds) / DYING if is_finite(_seconds) else 1.0

	_age += delta
	_until_jump -= delta

	if left <= 0.0:
		queue_free()

		return

	if _until_jump <= 0.0:
		_jump()

	_follow()
	# it gutters and thins as it goes out
	left = minf(left, 1.0)
	set_instance_shader_parameter(WIDTH, _width * lerpf(THINS, 1.0, left))
	set_instance_shader_parameter(STRENGTH, left * randf_range(0.7, 1.1))
	set_instance_shader_parameter(DRAWN, minf(_age / DRAW_SECONDS, 1.0))


func _follow() -> void:
	if ends.is_valid():
		var places: PackedVector3Array = ends.call()

		stretch(places[0], places[1])


func _jump() -> void:
	_until_jump = JUMP_SECONDS * randf_range(0.6, 1.5)
	mesh = _shapes.pick_random()


## From the root to one unit ahead (+Z), and its branches.
static func _shape(variety: int) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var trunk: PackedVector3Array

	random.seed = 97 + variety
	trunk = broken(Vector3.ZERO, Vector3.BACK, BREAKS, random)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_ribbon(tool, trunk, 1.0, 0.0, Vector2.ONE)

	for branch in BRANCHES:
		var from: Vector3 = trunk[random.randi_range(trunk.size() / 12, trunk.size() * 4 / 5)]
		var aside: Vector3 = Vector3.UP.rotated(Vector3.BACK, random.randf() * TAU)
		var way: Vector3 = Vector3.BACK * random.randf_range(0.7, 1.4) + aside * 0.7
		var length: float = random.randf_range(BRANCH_LENGTH.x, BRANCH_LENGTH.y)

		add_ribbon(
			tool,
			broken(from, way.normalized() * length, BRANCH_BREAKS, random),
			BRANCH_WIDTH,
			from.z
		)

	return tool.commit()


## From `from` along `span`, broken in two again and again, each middle a little aside.
static func broken(
	from: Vector3, span: Vector3, breaks: int, random: RandomNumberGenerator
) -> PackedVector3Array:
	var points: PackedVector3Array = [from, from + span]
	var strays: float = span.length() * STRAYS

	for time in breaks:
		var finer: PackedVector3Array = [from]

		for joint in range(1, points.size()):
			var aside: Vector3 = Vector3(random.randf(), random.randf(), random.randf())

			aside = (aside - Vector3.ONE * 0.5) * 2.0 * strays
			finer.append((points[joint - 1] + points[joint]) * 0.5 + aside)
			finer.append(points[joint])

		points = finer
		strays *= ROUGHNESS

	return points


## A ribbon through these points for the shader to open: `share` of the width, how far along the
## thing it starts (0 to 1), and how far from the root both its ends are (KnightRoots; here, 1 for
## what comes to a point at its root).
static func add_ribbon(
	tool: SurfaceTool,
	points: PackedVector3Array,
	share: float,
	starts: float,
	far: Vector2 = Vector2.ZERO
) -> void:
	var last: int = points.size() - 1

	for corner in last * 6:
		var joint: int = corner / 6 + [0, 1, 1, 0, 1, 0][corner % 6]
		var side: float = [0.0, 0.0, 1.0, 0.0, 1.0, 1.0][corner % 6]
		var way: Vector3 = points[mini(joint + 1, last)] - points[maxi(joint - 1, 0)]

		tool.set_color(Color.WHITE)
		tool.set_normal(way.normalized())
		tool.set_uv(Vector2(side, lerpf(starts, 1.0, float(joint) / last)))
		tool.set_uv2(Vector2(share, lerpf(far.x, far.y, float(joint) / last)))
		tool.add_vertex(points[joint])
