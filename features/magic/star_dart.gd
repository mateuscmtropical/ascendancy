class_name StarDart
extends Node3D
## One dart of StarDartSpell: a small star with a ribbon of light behind it. It leaves on its own
## way and turns to the enemy (or to the aim), harder and harder, until it hits, passes it or runs
## out. Moved by script with a test a step, as the fireball (FireballPath): creatures have no
## physics body. It breaks into a burst of light where it ends.

const SPEED: float = 30.0
const HIT_RADIUS: float = 0.14
## Degrees a second it can turn: from the first to the second in TURN_SECONDS.
const TURN_RATE: Vector2 = Vector2(60.0, 520.0)
const TURN_SECONDS: float = 0.22
## Past this angle from its way the goal is behind: it goes straight on.
const GIVE_UP_DEGREES: float = 100.0
const STAR_SIZE: float = 0.62
const BURST_SIZE: float = 1.5
const BURST_SECONDS: float = 0.16
const RIBBON_POINTS: int = 12
const RIBBON_WIDTH: float = 0.2
const LIGHT_ENERGY: float = 0.6
const LIGHT_RANGE: float = 3.2
const STAR_SHADER: Shader = preload("res://art/shaders/spell_star.gdshader")
const RIBBON_SHADER: Shader = preload("res://art/shaders/spell_ribbon.gdshader")
const HIT: AudioStream = preload("res://art/audio/star_dart_hit.tres")
const HIT_DB: float = -9.0

static var _star_mesh: QuadMesh
static var _ribbon_material: ShaderMaterial

var spell: StarDartSpell

var _way: Vector3 = Vector3.FORWARD
var _goal: Vector3
var _target: Node3D
var _seconds: float = 0.0
var _flown: float = 0.0
var _is_spent: bool = false
var _trace: PackedVector3Array = []
var _star: MeshInstance3D = MeshInstance3D.new()
var _ribbon: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()


static func loose(
	from_spell: StarDartSpell, from: Vector3, way: Vector3, goal: Vector3, target: Node3D
) -> StarDart:
	var dart: StarDart = _build(from_spell.numbers.color)

	dart.spell = from_spell
	dart._way = way.normalized()
	dart._goal = goal
	dart._target = target
	dart.position = from
	dart._trace = PackedVector3Array([from])
	from_spell.get_tree().root.add_child(dart)

	return dart


## A still dart with its ribbon, to compile the shaders while the level loads.
static func sample(color: Color) -> StarDart:
	var dart: StarDart = _build(color)

	dart._is_spent = true
	dart._ribbon.top_level = false
	dart._trace = PackedVector3Array([Vector3.ZERO, Vector3.BACK, Vector3.BACK * 2.0])

	return dart


static func _build(color: Color) -> StarDart:
	var dart: StarDart = StarDart.new()

	dart._star.mesh = _star_quad()
	dart._star.scale = Vector3.ONE * STAR_SIZE
	dart._star.set_instance_shader_parameter(&"tint", color)
	dart._ribbon.mesh = ImmediateMesh.new()
	dart._ribbon.top_level = true
	dart._ribbon.material_override = _ribbon_look()
	dart._ribbon.set_instance_shader_parameter(&"tint", color)
	dart._light.light_color = color
	dart._light.light_energy = LIGHT_ENERGY
	dart._light.omni_range = LIGHT_RANGE

	for part: GeometryInstance3D in [dart._star, dart._ribbon]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dart.add_child(part)

	dart.add_child(dart._light)

	return dart


## Who cast it, for BlowAuthor; gone, the dart belongs to nobody.
func live_caster() -> Node3D:
	return spell.caster() if is_instance_valid(spell) else null


func _ready() -> void:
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

	_seconds += delta
	_steer(delta)
	to = from + _way * SPEED * delta
	hit = FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, to, HIT_RADIUS, live_caster()
	)

	if not hit.is_empty():
		_burst(hit.position)

		return

	global_position = to
	_flown += SPEED * delta
	_follow(to)

	if _flown >= spell.numbers.reach * 1.3:
		_burst(to)


func _steer(delta: float) -> void:
	var share: float = clampf(_seconds / TURN_SECONDS, 0.0, 1.0)

	if is_instance_valid(_target) and _target.is_inside_tree():
		_goal = _target.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT

	var to_goal: Vector3 = _goal - global_position
	var angle: float = _way.angle_to(to_goal)

	if to_goal.length() < 0.1 or is_zero_approx(angle) or angle > deg_to_rad(GIVE_UP_DEGREES):
		return

	var turn: float = deg_to_rad(lerpf(TURN_RATE.x, TURN_RATE.y, share)) * delta

	_way = _way.slerp(to_goal.normalized(), minf(turn / angle, 1.0)).normalized()


func _burst(point: Vector3) -> void:
	var numbers: QuickSpellNumbers = spell.numbers
	var impact: Impact = Impact.new(point, _way, numbers.radius, numbers.energy)
	var fading: Tween = create_tween().set_parallel(true)

	_is_spent = true
	set_physics_process(false)
	global_position = point
	_follow(point)
	impact.is_spell = true
	Destruction.strike(impact, self)
	SpellTouch.play(HIT, point, HIT_DB, self)

	fading.tween_method(_show_burst, 0.0, 1.0, BURST_SECONDS)
	fading.tween_method(_fade_ribbon, 1.0, 0.0, BURST_SECONDS)
	fading.chain().tween_callback(queue_free)


func _show_burst(share: float) -> void:
	_star.scale = Vector3.ONE * lerpf(STAR_SIZE * 1.2, BURST_SIZE, 1.0 - pow(1.0 - share, 3.0))
	_star.set_instance_shader_parameter(&"fade", 1.0 - share)
	_light.light_energy = LIGHT_ENERGY * 3.0 * (1.0 - share)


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
		strip.surface_set_uv2(Vector2(RIBBON_WIDTH, 0.0))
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
