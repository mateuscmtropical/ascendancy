class_name GustWhirl
extends Node3D
## The whirlwind of the last level of the Gust: walks ahead along the ground, draws in everybody it
## passes near, cuts them a few times and, when it ends, throws them out in a last wave. Three
## sheaths of wind (the veils of GustWave closed in a circle), one over the other, each wider.

const SECONDS: float = 1.7
const SPEED: float = 4.2
const TICK_SECONDS: float = 0.28
const TICK_SHARE: float = 0.22
## How fast (m/s) it draws in, from how far (against its radius).
const PULL: float = 5.0
const PULL_REACH: float = 1.5
const THROW_METRES: float = 3.0
const CHEST: float = 0.9
const GROUND_PROBE: float = 1.6
const OPEN_SHARE: float = 0.12
## Radius, height of the foot and tallness of each sheath, against the whirlwind's radius.
const SHEATHS: Array[Vector3] = [
	Vector3(0.38, 0.0, 0.7), Vector3(0.55, 0.85, 0.8), Vector3(0.78, 1.9, 0.9)
]
const COPIES: int = 2
const LAPS: float = 1.7
const HUM_DB: float = -3.0

var spell: GustSpell

var _numbers: QuickSpellNumbers
var _way: Vector3 = Vector3.FORWARD
var _seconds: float = 0.0
var _tick: float = 0.0
var _veils: Array[MeshInstance3D] = []


static func send(
	from_spell: GustSpell, spot: Vector3, way: Vector3, numbers: QuickSpellNumbers
) -> GustWhirl:
	var whirl: GustWhirl = _build(numbers.color)
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	whirl.spell = from_spell
	whirl._numbers = numbers
	whirl._way = way
	whirl.position = spot
	voice.stream = GustSpell.HUM
	voice.bus = Destruction.SOUND_BUS
	voice.unit_size = SpellTouch.UNIT_SIZE
	voice.volume_db = HUM_DB
	voice.pitch_scale = 1.25
	voice.autoplay = true
	whirl.add_child(voice)
	from_spell.get_tree().root.add_child(whirl)
	whirl._show()

	return whirl


static func sample(color: Color) -> GustWhirl:
	var whirl: GustWhirl = _build(color)

	whirl.set_physics_process(false)

	return whirl


static func _build(color: Color) -> GustWhirl:
	var whirl: GustWhirl = GustWhirl.new()

	for index in SHEATHS.size() * COPIES:
		var veil: MeshInstance3D = MeshInstance3D.new()

		veil.mesh = GustWave._mesh(360.0)
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		veil.set_instance_shader_parameter(&"tint", color)
		whirl._veils.append(veil)
		whirl.add_child(veil)

	return whirl


func live_caster() -> Node3D:
	return spell.caster() if is_instance_valid(spell) else null


func land_on(creature: Creature, impact: Impact, point: Vector3) -> void:
	if is_instance_valid(spell):
		QuickContact.land(spell, creature, impact.direction, CombatFeel.Weight.SLASH)
		SpellBurst.at(self, point, impact.direction, _numbers.color, 0.7, spell.dust)
		SpellTouch.play(GustSpell.HIT, point, GustSpell.HIT_DB, self, 1.15)


func _physics_process(delta: float) -> void:
	var spot: Vector3

	if not is_instance_valid(spell):
		queue_free()

		return

	_seconds += delta
	_tick += delta
	spot = Destruction.ground_under(global_position + _way * SPEED * delta, GROUND_PROBE, self)

	if spot.is_finite():
		global_position = spot

	_draw_in(delta)
	_show()

	if _tick >= TICK_SECONDS:
		_tick = 0.0
		_strike(_numbers.finale_energy * TICK_SHARE, _way)

	if _seconds >= SECONDS:
		_end()


func _draw_in(delta: float) -> void:
	var reach: float = _numbers.finale_radius * PULL_REACH

	for creature in SpellTouch.living_near(global_position, reach, get_tree()):
		var way: Vector3 = (global_position - creature.global_position) * Vector3(1.0, 0.0, 1.0)

		if way.length() > 0.5:
			SpellTouch.shove(creature, way.normalized(), minf(PULL * delta, way.length()))


func _strike(energy: float, way: Vector3) -> void:
	var impact: Impact = Impact.new(
		global_position + Vector3.UP * CHEST, way, _numbers.finale_radius, energy
	)

	impact.is_spell = true
	Destruction.strike(impact, self)


func _end() -> void:
	var caught: Array[Creature] = SpellTouch.living_near(
		global_position, _numbers.finale_radius, get_tree()
	)

	_strike(_numbers.finale_energy, _way)

	for creature in caught:
		var out: Vector3 = (creature.global_position - global_position) * Vector3(1.0, 0.0, 1.0)

		SpellTouch.shove(creature, (out.normalized() + _way * 0.5).normalized(), THROW_METRES)
		SpellTouch.daze(creature, GustSpell.DAZE_SECONDS)

	GustWave.blow(self, global_position, _way, _numbers)
	SpellTouch.play(GustSpell.BURST, global_position + Vector3.UP, GustSpell.BURST_DB, self, 0.85)
	queue_free()


## Each sheath is two copies half a life apart: the streaks of one are whole while the other's thin.
func _show() -> void:
	var opened: float = smoothstep(0.0, OPEN_SHARE, _seconds / SECONDS)

	for index in _veils.size():
		@warning_ignore("integer_division")
		var sheath: Vector3 = SHEATHS[index / COPIES]
		var life: float = fposmod(
			_seconds * LAPS + float(index % COPIES) / COPIES + index * 0.13, 1.0
		)
		var radius: float = maxf(_numbers.finale_radius * sheath.x * opened, 0.01)

		_veils[index].position.y = sheath.y + life * 0.3
		_veils[index].rotation.y = _seconds * (11.0 - index) + index * 1.7
		_veils[index].scale = Vector3(radius, maxf(sheath.z * opened, 0.01), radius)
		_veils[index].set_instance_shader_parameter(&"progress", life * 0.62)
