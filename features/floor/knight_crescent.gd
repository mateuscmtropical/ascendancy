class_name KnightCrescent
extends Node3D
## A cut of the forsworn knight that leaves the blade (owner, 2026-12-31: "falta o cavaleiro lançar
## poder"): a crescent of the fire of his great sword that flies ahead of him, tilted as the cut
## was, and hurts once whoever it goes through; in the last phase lightning runs along its edge. One
## rolls through it or gets out of its way: an upright one is narrow, a lying one passes under who
## is high up. It is of the sword and not of him (owner, 2027-01-02): thrown by the hero with it
## (SwordFire) it flies as fast and as far, and hurts once every creature it goes through. It was
## too slow and died too soon (the owner, the same day). Numbers of Claude.

const LOOK: Shader = preload("res://features/floor/knight_crescent.gdshader")
const SOUND: AudioStream = preload("res://art/audio/cleave_slash.tres")
const SPEED: float = 30.0
const FARTHEST: float = 30.0
## It is let go this far (m) ahead of him: nearer than that it is the blade that hurts.
const AHEAD: float = 2.4
const HEIGHT: float = 1.15
## From the middle to a horn, and how far back the fire goes behind the edge (m).
const RADIUS: float = 1.75
const DEPTH: float = 1.55
## The two sheets part this much at the back: seen from ahead it is no line.
const PARTED: float = 0.24
const HORN: float = 1.32
const SEGMENTS: int = 26
## How far along its way it hurts, and how much of a body beside it.
const BITE: float = 0.75
const BODY: float = 0.35
const THICKNESS: float = 0.35
const FADE_SECONDS: float = 0.2
const LIGHT_ENERGY: float = 6.0
const EMBERS: int = 64
## Thrown out of a hall it keeps this near the ground (m up, m down) and goes out at a wall.
const GROUND_ABOVE: float = 1.2
const GROUND_BELOW: float = 3.0

static var _shape: ArrayMesh

## The knight, or the hero.
var author: Node3D
var energy: float = 40.0

var _tilt: float = 0.0
var _flown: float = 0.0
## Who it already went through.
var _struck: Array[Node3D] = []
var _is_over: bool = false
var _blade: MeshInstance3D
var _light: OmniLight3D = OmniLight3D.new()
var _embers: KnightShards
var _furrow: KnightFurrow


## Lets one go where `who` looks (or ahead, if it is told), `tilt` radians from lying (PI / 2:
## upright), with this strength.
static func throw(
	world: Node,
	who: Node3D,
	tilt: float,
	strength: float,
	is_raging: bool = false,
	way: Vector3 = Vector3.ZERO
) -> KnightCrescent:
	var crescent: KnightCrescent = KnightCrescent.new()
	var ahead: Vector3 = (way if not way.is_zero_approx() else who.global_basis.z).normalized()

	crescent.author = who
	crescent.energy = strength
	crescent._tilt = tilt
	crescent.top_level = true
	crescent.position = who.global_position + ahead * AHEAD + Vector3.UP * HEIGHT
	crescent.rotation.y = atan2(ahead.x, ahead.z)
	crescent._dress(is_raging)
	world.add_child(crescent)

	return crescent


## Who let it go, for who it hurts (BlowAuthor).
func live_caster() -> Node:
	return author if is_instance_valid(author) else null


## The fire alone, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()

	if _shape == null:
		_shape = _build()

	sheet.mesh = _shape

	return sheet


func _dress(is_raging: bool) -> void:
	var color: Color = KnightPower.fire_of(float(is_raging))

	_blade = sample()
	_blade.rotation.z = _tilt
	_blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blade.set_instance_shader_parameter(&"power", KnightArms.FURY_COLORS[0])
	_blade.set_instance_shader_parameter(&"volt", float(is_raging))
	_blade.set_instance_shader_parameter(KnightPower.HUE, float(is_raging))
	add_child(_blade)
	_light.light_color = color
	_light.light_energy = LIGHT_ENERGY
	_light.omni_range = 6.0
	_light.shadow_enabled = false
	add_child(_light)
	_embers = KnightShards.embers(EMBERS, 0.8, color)
	_embers.along(Vector3.BACK * -DEPTH * 0.5, Vector3(RADIUS * 0.8, 0.05, 0.2))
	_embers.thrown(Vector3.FORWARD, 40.0, Vector2(0.5, 3.0), -0.8, 1.4)
	_blade.add_child(_embers)
	_furrow = KnightFurrow.new(is_raging)
	add_child(_furrow)


func _ready() -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	sound.stream = SOUND
	sound.bus = Destruction.SOUND_BUS
	sound.unit_size = 9.0
	sound.pitch_scale = 0.8
	add_child(sound)
	sound.play()
	_embers.emitting = true


func _physics_process(delta: float) -> void:
	var step: float = SPEED * delta

	if _is_over:
		_furrow.leave(delta)

		return

	global_position += global_basis.z.normalized() * step
	_flown += step

	if not is_instance_valid(author) or _is_outside(step):
		_go_out()

		return

	_score_floor(delta)

	for body in _prey():
		if not _struck.has(body) and is_through(body):
			_hit(body)

	if _flown >= FARTHEST - AHEAD:
		_go_out()


## The horn that hangs down scores the floor.
func _score_floor(delta: float) -> void:
	var low: float = HEIGHT - sin(absf(_tilt)) * RADIUS
	var side: Vector3 = global_basis.x.normalized() * cos(_tilt) * RADIUS * -signf(_tilt)

	if absf(_tilt) > 0.0:
		_furrow.follow(
			global_position + side * 0.8 + Vector3.UP * maxf(low, 0.0) - Vector3.UP * HEIGHT,
			global_position.y - HEIGHT,
			delta
		)


## Past the end of his hall; anywhere else, in a wall. There it follows the ground.
func _is_outside(step: float) -> bool:
	var boss: Boss = author as Boss

	if boss != null:
		return boss.room != null and boss.room.outside(global_position) > 0.5

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ahead: Vector3 = global_basis.z.normalized() * (step + BITE)
	var wall: Dictionary = _first(space, global_position - ahead, global_position + ahead)
	var ground: Dictionary = _first(
		space,
		global_position + Vector3.UP * (GROUND_ABOVE - HEIGHT),
		global_position + Vector3.DOWN * (GROUND_BELOW + HEIGHT)
	)

	if not ground.is_empty():
		global_position.y = ground["position"].y + HEIGHT

	return not wall.is_empty() and absf(wall["normal"].y) < 0.7


static func _first(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, Destruction.WORLD_LAYER)
	)


## Who it can hurt: the hero, or every creature that is no friend of his.
func _prey() -> Array[Node3D]:
	var boss: Boss = author as Boss
	var bodies: Array[Node3D] = []

	if boss == null:
		for body: Node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
			if body is Creature and not (body as Creature).vitals.is_dead():
				bodies.append(body)
	elif is_instance_valid(boss.prey) and not PlayerCombat.is_fallen(boss.prey):
		bodies.append(boss.prey)

	return bodies


## A creature takes it alone: who stands beside it is hit only if the fire goes through him too.
func _hit(body: Node3D) -> void:
	var impact: Impact = Impact.new(
		body.global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT,
		global_basis.z.normalized(),
		BossStrike.HIT_RADIUS,
		energy
	)

	_struck.append(body)

	if author is Boss:
		Destruction.strike(impact, author)
	else:
		impact.origin.y = body.global_position.y + (body as Creature).body_size().y * 0.5
		(body as Creature).take_world_impact(impact, self)


## Whether it is going through the body of someone standing where `body` is.
func is_through(body: Node3D) -> bool:
	var offset: Vector3 = body.global_position - global_position
	var along: float = offset.dot(global_basis.z.normalized())
	var across: float = offset.dot(global_basis.x.normalized())
	var feet: float = offset.y
	var thick: float = (
		maxf(BODY, (body as Creature).body_size().x * 0.5) if body is Creature else BODY
	)
	var half_width: float = RADIUS * absf(cos(_tilt)) + thick
	var half_height: float = RADIUS * absf(sin(_tilt)) + THICKNESS

	return absf(along) < BITE and absf(across) < half_width and feet < half_height


func _go_out() -> void:
	var fading: Tween = create_tween()

	_is_over = true
	_embers.emitting = false
	fading.tween_method(
		func(fade: float) -> void: _blade.set_instance_shader_parameter(&"fade", fade),
		1.0,
		0.0,
		FADE_SECONDS
	)
	fading.parallel().tween_property(_light, ^"light_energy", 0.0, FADE_SECONDS)
	fading.tween_interval(KnightFurrow.SECONDS)
	fading.tween_callback(queue_free)


## Two sheets that part from the edge back, wide in the middle and closed at the horns.
static func _build() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = KnightPower.painted(LOOK)

	look.set_shader_parameter(&"arc", RADIUS * HORN * 2.0)
	look.set_shader_parameter(&"deep", DEPTH)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(look)

	for side: float in [-1.0, 1.0]:
		for segment in SEGMENTS:
			var one: Array = _rib(float(segment) / SEGMENTS, side)
			var two: Array = _rib(float(segment + 1) / SEGMENTS, side)

			for corner: Array in [one[0], one[1], two[1], one[0], two[1], two[0]]:
				tool.set_uv(corner[1])
				tool.add_vertex(corner[0])

	return tool.commit()


## The back and the edge of the crescent at that share of the way from one horn to the other.
static func _rib(share: float, side: float) -> Array:
	var angle: float = lerpf(-HORN, HORN, share)
	# At the very horns the cosine comes out a hair below zero, and a power of that is no number.
	var open: float = pow(maxf(cos(angle * PI * 0.5 / HORN), 0.0), 0.8)
	var edge: Vector3 = Vector3(sin(angle), 0.0, cos(angle) - 0.6) * RADIUS
	var back: Vector3 = edge * Vector3(0.9, 1.0, 1.0) + Vector3(0.0, side * PARTED, -DEPTH) * open

	return [[back, Vector2(share, 0.0)], [edge, Vector2(share, 1.0)]]
