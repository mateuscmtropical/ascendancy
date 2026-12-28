class_name MagicArrow
extends Node3D
## One arrow of light of BowSpell. It goes straight to where the point of the sight was, with no
## enemy to turn to: a test a step, as the fireball (FireballPath), because creatures have no
## physics body. It goes through as many bodies as its level says, each hurt once, and ends in the
## first wall, in the ground or at the end of its reach. The one of the last level calls the rain
## (ArrowRain) over the first body it meets, or where it ends. Its hit is that of every starter
## spell (Destruction, QuickContact, SpellBurst).

## How far the hand draws the string (m): SpiritBow and BowPose agree on it.
const DRAW_METRES: float = 0.46
const RIBBON_WIDTH: float = 0.24
const RIBBON_POINTS: int = 14
const HIT_RADIUS: float = 0.1
const GRAINS: int = 34
const GRAIN_SECONDS: float = 0.55
const LIGHT_ENERGY: float = 3.0
const LIGHT_RANGE: float = 7.0
## The torn light it drags: how long and how wide (m), at the first level.
const TAIL_METRES: Vector2 = Vector2(0.5, 3.4)
## The flash of a strike against the size of the arrow.
const STRIKE_FLASH: float = 0.75
const TAIL: Shader = preload("res://art/shaders/bow_tail.gdshader")
## Stuck in the ground or in a wall, it burns out in this long (s).
const STUCK_SECONDS: float = 0.7
const BURIED_METRES: float = 0.2
const LEAVING_METRES: float = 0.3
const HIT: AudioStream = preload("res://art/audio/bow_hit.tres")
const BURST: AudioStream = preload("res://art/audio/bow_burst.wav")
const HIT_DB: float = -4.0
const BURST_DB: float = 1.0
const RAIN_HIT_DB: float = -11.0

static var _tail_look: ShaderMaterial

var spell: BowSpell

var _way: Vector3 = Vector3.FORWARD
var _energy: float = 0.0
var _radius: float = 0.35
var _range: float = 60.0
var _speed: float = 62.0
var _size: float = 1.0
## Bodies it still goes through.
var _pierces_left: int = 0
var _calls_rain: bool = false
var _is_rain: bool = false
var _weight: CombatFeel.Weight = CombatFeel.Weight.LIGHT
var _color: Color = Color.WHITE
var _flown: float = 0.0
## The last body it went through; may be gone. And all of them, by id.
var _passed: Variant
var _struck: PackedInt64Array = []
var _shaft: MeshInstance3D = MeshInstance3D.new()
var _tail: MeshInstance3D = MeshInstance3D.new()
var _star: MeshInstance3D = MeshInstance3D.new()
var _ribbon: SpellRibbon
var _light: OmniLight3D = OmniLight3D.new()
var _grains: CPUParticles3D = CPUParticles3D.new()


## An arrow of the level the spell has now. is_main: the one in the middle, that carries what the
## level opened; the ones beside it only pierce.
static func from_bow(from_spell: BowSpell, is_main: bool) -> MagicArrow:
	var power: QuickSpellNumbers = from_spell.power
	var arrow: MagicArrow = _build(power.color)

	arrow.spell = from_spell
	arrow._energy = from_spell.energy_now() * (1.0 if is_main else from_spell.side_share)
	arrow._radius = power.radius
	arrow._range = power.reach
	arrow._speed = from_spell.arrow_speed
	arrow._size = power.size if is_main else 0.8
	arrow._pierces_left = power.repeats
	arrow._calls_rain = is_main and power.finale_energy > 0.0
	arrow._weight = from_spell.weight() if is_main else CombatFeel.Weight.LIGHT
	arrow._light.visible = is_main

	return arrow


## One of the rain: it only falls.
static func from_rain(
	from_spell: BowSpell, energy: float, radius: float, reach: float
) -> MagicArrow:
	var arrow: MagicArrow = _build(from_spell.numbers.at(from_spell.level_count()).color)

	arrow.spell = from_spell
	arrow._energy = energy
	arrow._radius = radius
	arrow._range = reach
	arrow._speed = from_spell.rain_speed
	arrow._size = 1.3
	arrow._is_rain = true
	arrow._light.visible = false

	return arrow


static func sample(color: Color) -> MagicArrow:
	var arrow: MagicArrow = _build(color)

	arrow.set_physics_process(false)
	arrow._ribbon.top_level = false
	arrow._ribbon.begin(PackedVector3Array([Vector3.ZERO, Vector3.BACK, Vector3.BACK * 2.0]))

	return arrow


static func _build(color: Color) -> MagicArrow:
	var arrow: MagicArrow = MagicArrow.new()

	arrow._color = color
	arrow._shaft.mesh = BowShape.arrow()
	arrow._shaft.material_override = SpiritBow.crystal()
	arrow._tail.mesh = BowShape.tail()
	arrow._tail.material_override = _torn()
	arrow._star.mesh = StarDart._star_quad()

	for lit: MeshInstance3D in [arrow._shaft, arrow._tail, arrow._star]:
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lit.set_instance_shader_parameter(&"tint", color)

	arrow._shaft.set_instance_shader_parameter(&"heat", 0.8)
	arrow._ribbon = SpellRibbon.new(color)
	arrow._ribbon.length = RIBBON_POINTS
	arrow._light.light_color = color
	arrow._light.light_energy = LIGHT_ENERGY
	arrow._light.omni_range = LIGHT_RANGE
	StarDart._shed(arrow._grains, color)
	arrow._grains.amount = GRAINS
	arrow._grains.lifetime = GRAIN_SECONDS

	for part: Node3D in [
		arrow._shaft, arrow._tail, arrow._star, arrow._ribbon, arrow._light, arrow._grains
	]:
		arrow.add_child(part)

	return arrow


func loose(from: Vector3, way: Vector3) -> void:
	_way = way.normalized()
	position = from
	_ribbon.width = RIBBON_WIDTH * _size
	_ribbon.begin(PackedVector3Array([from]))
	_shaft.scale = Vector3(_size, _size, lerpf(1.0, _size, 0.5))
	spell.get_tree().root.add_child(self)
	_shaft.basis = _along(_way).scaled_local(_shaft.scale)
	_tail.basis = _along(_way).scaled_local(
		Vector3(TAIL_METRES.x, TAIL_METRES.x, TAIL_METRES.y) * _size
	)
	_star.scale = Vector3.ONE * 0.7 * _size


## Who cast it, for BlowAuthor; gone, the arrow belongs to nobody.
func live_caster() -> Node3D:
	return spell.caster() if is_instance_valid(spell) else null


## It hurt creature (BlowContact), on the frame of the contact.
func land_on(creature: Creature, impact: Impact, _point: Vector3) -> void:
	if is_instance_valid(spell):
		QuickContact.land(spell, creature, impact.direction, _weight)


func _physics_process(delta: float) -> void:
	var from: Vector3 = global_position
	var to: Vector3 = from + _way * minf(_speed * delta, _range - _flown)
	var hit: Dictionary

	if not is_instance_valid(spell):
		queue_free()

		return

	while true:
		hit = FireballPath.first_hit(
			get_world_3d().direct_space_state, get_tree(), from, to, HIT_RADIUS, _spared()
		)

		if hit.is_empty():
			break

		if hit.collider is Creature and hit.collider.get_instance_id() in _struck:
			# Two bodies one inside the other: it is still leaving the first.
			from = hit.position + _way * LEAVING_METRES

			if from.distance_to(to) < LEAVING_METRES or (to - from).dot(_way) <= 0.0:
				break

			continue

		if not hit.collider is Creature or _pierces_left <= 0:
			_end(hit.position, hit.collider)

			return

		# Through the body, and on from there in the same step.
		_pierces_left -= 1
		_passed = hit.collider
		_struck.append(hit.collider.get_instance_id())
		_strike(hit.position)
		_call_rain((hit.collider as Creature).global_position)
		from = hit.position

	_flown += global_position.distance_to(to)
	global_position = to
	_ribbon.follow(to)

	if _flown >= _range - 0.01:
		_end(to, null)


## Who it flies through: who cast it and, past a body, that body.
func _spared() -> Node3D:
	return _passed if is_instance_valid(_passed) else live_caster()


func _strike(point: Vector3) -> void:
	var impact: Impact = Impact.new(point, _way, _radius, _energy)
	var size: float = _size * (0.6 if _is_rain else 1.0)

	impact.is_spell = true
	Destruction.strike(impact, self)
	BowFlash.burst(self, point, -_way, _color, size * STRIKE_FLASH, 62.0)

	if _weight >= CombatFeel.Weight.HEAVY:
		SpellBurst.strong(self, point, _way, _color, size, spell.dust).along(-_way * 2.0)
		SpellTouch.play(BURST, point, BURST_DB, self)
	else:
		SpellBurst.at(self, point, _way, _color, size, spell.dust).along(-_way)
		SpellTouch.play(HIT, point, RAIN_HIT_DB if _is_rain else HIT_DB, self)


func _end(point: Vector3, struck: Object) -> void:
	var fading: Tween = create_tween().set_parallel(true)
	var stays: bool = struck != null and not struck is Creature

	set_physics_process(false)
	_grains.emitting = false
	_ribbon.follow(point)
	global_position = point + _way * BURIED_METRES

	if struck != null:
		_strike(point)

	_call_rain(point)
	_shaft.visible = stays
	_tail.visible = false
	_star.visible = false
	fading.tween_method(_ribbon.fade, 1.0, 0.0, StarDart.BURST_SECONDS)
	fading.tween_property(_light, ^"light_energy", 0.0, StarDart.BURST_SECONDS)
	fading.tween_method(_burn_out, 1.0, 0.0, STUCK_SECONDS).set_ease(Tween.EASE_IN)
	fading.tween_callback(queue_free).set_delay(maxf(STUCK_SECONDS, GRAIN_SECONDS) + 0.05)


## Over the first body it goes through, or where it ends: once.
func _call_rain(point: Vector3) -> void:
	if _calls_rain:
		_calls_rain = false
		ArrowRain.call_down(spell, point)


func _burn_out(share: float) -> void:
	_shaft.set_instance_shader_parameter(&"heat", share)
	_shaft.set_instance_shader_parameter(&"undone", 1.0 - share)


static func _torn() -> ShaderMaterial:
	if _tail_look == null:
		_tail_look = ShaderMaterial.new()
		_tail_look.shader = TAIL
		_tail_look.set_shader_parameter(&"noise", SpiritBow.NOISE)

	return _tail_look


static func _along(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
