class_name ArrowRain
extends Node3D
## What the arrow of the last level of BowSpell calls over the first body it meets, or where it
## ends: a seal opens in the sky and another on the ground, and arrows fall between them, on the
## enemies there first and all around after. Numbers in BowSpell.

const SEAL_SECONDS: float = 0.35
## How far down (m) the ground is looked for, and how close to a ceiling the rain opens.
const GROUND_PROBE: float = 30.0
const HEADROOM: float = 0.4
const GROUND_LIFT: float = 0.07
const LIGHT_ENERGY: float = 3.0
## A shot leans this much (m) as it falls, so that the rain does not look like bars.
const LEAN_METRES: float = 1.1
const CALL: AudioStream = preload("res://art/audio/bow_rain.wav")
const CALL_DB: float = 0.0

var _spell: BowSpell
var _seconds: float = 0.0
var _fallen: int = 0
var _radius: float = 3.0
var _height: float = 9.0
var _energy: float = 0.0
var _color: Color = Color.WHITE
var _sky: MeshInstance3D = MeshInstance3D.new()
var _ground: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


static func call_down(spell: BowSpell, point: Vector3) -> ArrowRain:
	var rain: ArrowRain = ArrowRain.new()
	var space: PhysicsDirectSpaceState3D = spell.get_world_3d().direct_space_state
	var above: Vector3 = point + Vector3.UP * HEADROOM
	var ground: Vector3 = PlayerCamera.ray_aim_point(space, above, Vector3.DOWN, GROUND_PROBE)
	var power: QuickSpellNumbers = spell.numbers.at(spell.level_count())

	rain._spell = spell
	rain._radius = power.finale_radius
	rain._energy = power.finale_energy
	rain._color = power.color
	rain.position = ground
	rain._height = (
		PlayerCamera.ray_aim_point(space, above, Vector3.UP, spell.rain_height).y - ground.y
	)
	rain._height -= HEADROOM
	spell.get_tree().root.add_child(rain)
	SpellTouch.play(CALL, rain.position + Vector3.UP * 2.0, CALL_DB, spell)

	return rain


func _ready() -> void:
	for seal: MeshInstance3D in [_sky, _ground]:
		seal.mesh = SpiritBow.sigil()
		seal.rotation.x = -PI / 2.0
		seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seal.set_instance_shader_parameter(&"tint", _color)
		seal.set_instance_shader_parameter(&"detail", 4.0)
		add_child(seal)

	_ground.position.y = GROUND_LIFT
	_ground.set_instance_shader_parameter(&"spin", -0.8)
	_sky.position.y = _height
	_light.light_color = _color
	_light.omni_range = _radius * 2.6
	_light.position.y = 1.6
	add_child(_light)
	_show(0.0)


func _physics_process(delta: float) -> void:
	var ends: float
	var due: int

	if not is_instance_valid(_spell):
		queue_free()

		return

	_seconds += delta
	ends = _spell.rain_wait + _spell.rain_seconds
	due = ceili(
		clampf((_seconds - _spell.rain_wait) / _spell.rain_seconds, 0.0, 1.0) * _spell.rain_arrows
	)

	while _fallen < due:
		_drop()

	_show(minf(_seconds / SEAL_SECONDS, 1.0) * clampf((ends + 0.6 - _seconds) / 0.5, 0.0, 1.0))

	if _seconds > ends + 0.6:
		queue_free()


## Every other one goes for somebody there; the others where they may.
func _drop() -> void:
	var there: Array[Creature] = SpellTouch.living_near(global_position, _radius, get_tree())
	var spot: Vector3 = global_position
	var from: Vector3
	var arrow: MagicArrow

	if _fallen % 2 == 0 and not there.is_empty():
		spot = there[(_fallen / 2) % there.size()].global_position
	else:
		spot += (
			Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU)
			* _radius
			* sqrt(_random.randf())
		)

	_fallen += 1
	from = (
		spot * Vector3(1.0, 0.0, 1.0)
		+ Vector3.UP * (global_position.y + _height)
		+ Vector3(_random.randf_range(-1.0, 1.0), 0.0, _random.randf_range(-1.0, 1.0)) * LEAN_METRES
	)
	arrow = MagicArrow.from_rain(_spell, _energy, _spell.numbers.radius, _height * 2.0)
	arrow.loose(from, from.direction_to(spot))


func _show(share: float) -> void:
	var opened: float = 1.0 - pow(1.0 - share, 3.0)

	for seal: MeshInstance3D in [_sky, _ground]:
		seal.scale = Vector3.ONE * _radius * 2.0 * lerpf(0.3, 1.0, opened)
		seal.set_instance_shader_parameter(&"fade", share)

	_light.light_energy = LIGHT_ENERGY * share
