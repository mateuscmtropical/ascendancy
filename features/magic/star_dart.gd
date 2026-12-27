class_name StarDart
extends Node3D
## One dart of StarDartSpell: a small star with a ribbon of light behind it. It leaves on its own
## way and turns to the enemy (or to the aim), harder and harder, until it hits, passes it or runs
## out. Moved by script with a test a step, as the fireball (FireballPath): creatures have no
## physics body. It breaks into a burst of light where it ends (SpellBurst) and, from the third
## level on, leaps from the first enemy to another one near it. The comet is the same dart, big.

const SPEED: float = 30.0
const HIT_RADIUS: float = 0.14
## Degrees a second it can turn: from the first to the second in TURN_SECONDS.
const TURN_RATE: Vector2 = Vector2(60.0, 520.0)
const TURN_SECONDS: float = 0.22
## Past this angle from its way the goal is behind: it goes straight on.
const GIVE_UP_DEGREES: float = 100.0
## Its enemy fell to another dart: how far (m) and how far off its way it looks for the next one.
const NEXT_METRES: float = 12.0
const NEXT_CONE_DEGREES: float = 150.0
const STAR_SIZE: float = 0.85
const BURST_SIZE: float = 1.9
const BURST_SECONDS: float = 0.16
const RIBBON_POINTS: int = 22
const RIBBON_WIDTH: float = 0.52
## Grains of light left along the way, that hang and go out.
const GRAINS: int = 26
const GRAIN_SECONDS: float = 0.5
const LIGHT_ENERGY: float = 1.0
const LIGHT_RANGE: float = 3.8
const STAR_SHADER: Shader = preload("res://art/shaders/spell_star.gdshader")
const RIBBON_SHADER: Shader = preload("res://art/shaders/spell_ribbon.gdshader")
const HIT: AudioStream = preload("res://art/audio/star_dart_hit.tres")
const BURST: AudioStream = preload("res://art/audio/star_burst.wav")
const HIT_DB: float = -5.0
const BURST_DB: float = 2.0
## How much further than its reach it flies before it goes out (it does not go straight).
const RANGE_SHARE: float = 1.3
## The darts of the big casts, and the comet of the last level, over a common dart.
const HEAVY_SIZE: float = 1.12
const COMET_SIZE: float = 2.6
const COMET_SPEED: float = 25.0
## From the second enemy on: how far (m) the next one can be and what is left of the energy.
const LEAP_METRES: float = 7.0
const LEAP_FORCE: float = 0.7
const LEAP_LIFT: float = 0.4
const LEAP_FREE_SECONDS: float = 0.2
## It turns to the next one sooner than out of the hand: there is less way to do it in.
const LEAP_HEAD_START: float = 0.08
const LEAP_SPEED: float = 22.0

static var _star_mesh: QuadMesh
static var _ribbon_material: ShaderMaterial

var spell: StarDartSpell

var _way: Vector3 = Vector3.FORWARD
var _goal: Vector3
var _target: Node3D
var _seconds: float = 0.0
var _flown: float = 0.0
var _is_spent: bool = false
var _wait: float = 0.0
var _energy: float = 0.0
var _radius: float = 0.5
var _range: float = 20.0
var _speed: float = SPEED
var _size: float = 1.0
var _leaps_left: int = 0
## The one it leapt from; may be gone.
var _passed: Variant
var _weight: CombatFeel.Weight = CombatFeel.Weight.LIGHT
var _color: Color = Color.WHITE
var _trace: PackedVector3Array = []
var _star: MeshInstance3D = MeshInstance3D.new()
var _ribbon: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _grains: CPUParticles3D = CPUParticles3D.new()


static func new_from(from_spell: StarDartSpell, goal: Vector3, target: Node3D) -> StarDart:
	var dart: StarDart = _build(from_spell.power.color)

	dart.spell = from_spell
	dart._goal = goal
	dart._target = target
	dart._energy = from_spell.energy_now()
	dart._radius = from_spell.power.radius
	dart._range = from_spell.power.reach * RANGE_SHARE
	dart._leaps_left = from_spell.power.repeats
	dart._size = from_spell.power.size * (HEAVY_SIZE if from_spell.is_heavy() else 1.0)
	dart._weight = CombatFeel.Weight.SLASH if from_spell.is_heavy() else CombatFeel.Weight.LIGHT

	return dart


## The last of the darts of the last level: big, slower, and it bursts over a whole group.
static func new_comet(from_spell: StarDartSpell, goal: Vector3, target: Node3D) -> StarDart:
	var comet: StarDart = new_from(from_spell, goal, target)

	comet._energy = from_spell.power.finale_energy
	comet._radius = from_spell.power.finale_radius
	comet._leaps_left = 0
	comet._size = COMET_SIZE
	comet._speed = COMET_SPEED
	comet._weight = CombatFeel.Weight.HEAVY

	return comet


## Off it goes along way, once wait seconds are over; until then it stays in the hand.
func loose(from: Vector3, way: Vector3, wait: float = 0.0) -> void:
	_way = way.normalized()
	_wait = wait
	position = from
	_trace = PackedVector3Array([from])
	visible = wait <= 0.0
	spell.get_tree().root.add_child(self)


## A still dart with its ribbon, to compile the shaders while the level loads.
static func sample(color: Color) -> StarDart:
	var dart: StarDart = _build(color)

	dart._is_spent = true
	dart._ribbon.top_level = false
	dart._trace = PackedVector3Array([Vector3.ZERO, Vector3.BACK, Vector3.BACK * 2.0])

	return dart


static func _build(color: Color) -> StarDart:
	var dart: StarDart = StarDart.new()

	dart._color = color
	dart._star.mesh = _star_quad()
	dart._star.set_instance_shader_parameter(&"tint", color)
	dart._ribbon.mesh = ImmediateMesh.new()
	dart._ribbon.top_level = true
	dart._ribbon.material_override = _ribbon_look()
	dart._ribbon.set_instance_shader_parameter(&"tint", color)
	dart._light.light_color = color
	_shed(dart._grains, color)
	dart._light.light_energy = LIGHT_ENERGY
	dart._light.omni_range = LIGHT_RANGE

	for part: GeometryInstance3D in [dart._star, dart._ribbon]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dart.add_child(part)

	dart.add_child(dart._light)
	dart.add_child(dart._grains)

	return dart


static func _shed(grains: CPUParticles3D, color: Color) -> void:
	grains.mesh = HitSparks._streak()
	grains.material_override = SpellBurst._light()
	grains.amount = GRAINS
	grains.lifetime = GRAIN_SECONDS
	grains.local_coords = false
	grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	grains.emission_sphere_radius = 0.12
	grains.direction = Vector3.DOWN
	grains.spread = 180.0
	grains.gravity = Vector3.DOWN * 1.2
	grains.initial_velocity_min = 0.2
	grains.initial_velocity_max = 0.9
	grains.scale_amount_min = 0.2
	grains.scale_amount_max = 0.45
	grains.scale_amount_curve = HitSparks._fading(1.0, 0.0)
	grains.color = color


## Who cast it, for BlowAuthor; gone, the dart belongs to nobody.
func live_caster() -> Node3D:
	return spell.caster() if is_instance_valid(spell) else null


## It hurt creature (BlowContact), on the frame of the contact.
func land_on(creature: Creature, impact: Impact, _point: Vector3) -> void:
	if is_instance_valid(spell):
		QuickContact.land(spell, creature, impact.direction, _weight)


func _ready() -> void:
	_star.scale = Vector3.ONE * STAR_SIZE * _size
	_light.light_energy = LIGHT_ENERGY * _size

	if _ribbon.top_level:
		_ribbon.global_transform = Transform3D.IDENTITY

	_draw_ribbon()

	if _is_spent:
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var from: Vector3 = global_position
	var to: Vector3
	var hit: Dictionary

	if not is_instance_valid(spell):
		queue_free()

		return

	if _wait > 0.0:
		_leave_later(delta)

		return

	_seconds += delta
	_steer(delta)
	to = from + _way * _speed * delta
	hit = FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, to, HIT_RADIUS, _spared()
	)

	if not hit.is_empty():
		_burst(hit.position, hit.collider)

		return

	global_position = to
	_flown += _speed * delta
	_follow(to)

	if _flown >= _range:
		_burst(to, null)


## Still in the hand, going where the hand goes, until its turn.
func _leave_later(delta: float) -> void:
	_wait -= delta
	global_position = spell.hand_point()
	_trace = PackedVector3Array([global_position])
	visible = _wait <= 0.0


## Who it flies through: who cast it and, just after a leap, the one it leapt from.
func _spared() -> Node3D:
	var is_leaving: bool = is_instance_valid(_passed) and _seconds < LEAP_FREE_SECONDS

	return _passed if is_leaving else live_caster()


func _steer(delta: float) -> void:
	var share: float = clampf(_seconds / TURN_SECONDS, 0.0, 1.0)

	if _target != null and not _is_there():
		_target = SpellTouch.nearest_to_line(
			global_position, _way, NEXT_METRES, NEXT_CONE_DEGREES, get_tree()
		)

	if _is_there():
		_goal = _target.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT

	var to_goal: Vector3 = _goal - global_position
	var angle: float = _way.angle_to(to_goal)

	if to_goal.length() < 0.1 or is_zero_approx(angle) or angle > deg_to_rad(GIVE_UP_DEGREES):
		return

	var turn: float = deg_to_rad(lerpf(TURN_RATE.x, TURN_RATE.y, share)) * delta

	_way = _way.slerp(to_goal.normalized(), minf(turn / angle, 1.0)).normalized()


func _is_there() -> bool:
	return (
		is_instance_valid(_target)
		and _target.is_inside_tree()
		and _target.is_in_group(TargetLock.GROUP)
	)


func _burst(point: Vector3, struck: Object) -> void:
	var impact: Impact = Impact.new(point, _way, _radius, _energy)
	var fading: Tween = create_tween().set_parallel(true)
	var is_big: bool = _weight >= CombatFeel.Weight.HEAVY

	_is_spent = true
	_grains.emitting = false
	set_physics_process(false)
	global_position = point
	_follow(point)
	impact.is_spell = true
	Destruction.strike(impact, self)
	_scatter(point)
	SpellTouch.play(BURST if is_big else HIT, point, BURST_DB if is_big else HIT_DB, self)

	if _leaps_left > 0 and struck is Creature:
		_leap(struck as Creature)

	fading.tween_method(_show_burst, 0.0, 1.0, BURST_SECONDS)
	fading.tween_method(_fade_ribbon, 1.0, 0.0, BURST_SECONDS)
	fading.tween_callback(queue_free).set_delay(GRAIN_SECONDS)


## The grains of the end of it, some of them left along the way it came by; the ground under a
## strong one keeps the stars for a moment.
func _scatter(point: Vector3) -> void:
	var is_strong: bool = _radius > spell.numbers.radius
	var trail: Vector3 = _trace[0] - point if not _trace.is_empty() else Vector3.ZERO

	if is_strong:
		SpellBurst.strong(self, point, _way, _color, _size, spell.dust).along(trail)
	else:
		SpellBurst.at(self, point, _way, _color, _size, spell.dust).along(trail)


## On to the closest other enemy, over an arc.
func _leap(from_creature: Creature) -> void:
	var others: Array[Creature] = SpellTouch.living_near(global_position, LEAP_METRES, get_tree())
	var next: Creature = null
	var dart: StarDart

	others.erase(from_creature)

	for creature in others:
		if (
			next == null
			or (
				creature.global_position.distance_to(global_position)
				< next.global_position.distance_to(global_position)
			)
		):
			next = creature

	if next == null:
		return

	dart = new_from(spell, next.global_position, next)
	dart._energy = _energy * LEAP_FORCE
	dart._leaps_left = _leaps_left - 1
	dart._passed = from_creature
	dart._seconds = LEAP_HEAD_START
	dart._speed = LEAP_SPEED
	dart.loose(
		global_position, global_position.direction_to(next.global_position) + Vector3.UP * LEAP_LIFT
	)


func _show_burst(share: float) -> void:
	_star.scale = (
		Vector3.ONE * (_size * lerpf(STAR_SIZE * 1.2, BURST_SIZE, 1.0 - pow(1.0 - share, 3.0)))
	)
	_star.set_instance_shader_parameter(&"fade", 1.0 - share)
	_light.light_energy = LIGHT_ENERGY * _size * 3.0 * (1.0 - share)


func _fade_ribbon(share: float) -> void:
	_ribbon.set_instance_shader_parameter(&"fade", share)


func _follow(point: Vector3) -> void:
	_trace.append(point)

	if _trace.size() > RIBBON_POINTS:
		_trace.remove_at(0)

	_draw_ribbon()


## The ribbon: two vertices a point, opened to the camera by the shader (NORMAL is its way there).
func _draw_ribbon() -> void:
	var strip: ImmediateMesh = _ribbon.mesh as ImmediateMesh
	var last: int = _trace.size() - 1

	strip.clear_surfaces()

	if last < 1:
		return

	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for index in (last + 1) * 2:
		@warning_ignore("integer_division")
		var spot: int = index / 2
		var way: Vector3 = _trace[mini(spot + 1, last)] - _trace[maxi(spot - 1, 0)]

		strip.surface_set_normal(way.normalized())
		strip.surface_set_uv(Vector2(index % 2, float(spot) / last))
		strip.surface_set_uv2(Vector2(RIBBON_WIDTH * _size, 0.0))
		strip.surface_add_vertex(_trace[spot])

	strip.surface_end()


static func _star_quad() -> QuadMesh:
	if _star_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()

		material.shader = STAR_SHADER
		_star_mesh = QuadMesh.new()
		_star_mesh.material = material

	return _star_mesh


static func _ribbon_look() -> ShaderMaterial:
	if _ribbon_material == null:
		_ribbon_material = ShaderMaterial.new()
		_ribbon_material.shader = RIBBON_SHADER

	return _ribbon_material
