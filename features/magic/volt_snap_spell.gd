class_name VoltSnapSpell
extends QuickSpell
## Volt Snap, the starter spell that does not travel: the arm whips out and the lightning is already
## there, on the first body or wall of the line. Nothing to dodge and nothing to lead, but it stops
## at whoever is in front and reaches half as far as a dart. In a chain it goes over one shoulder,
## back over the other, and the third comes down like a whip, with a bolt from above.
##
## Charged: II, it shoves and leaps on to a second enemy. III, on to two, and a pillar comes down
## where it hit. IV, on to three, and the pillar is a thunderbolt as tall as a tower, that hurts
## everybody round it and leaves the ground crackling. The light is VoltArc's (the owner liked it:
## blue and cyan, 27/12); numbers of Claude and Astra.

const SNAP: AudioStream = preload("res://art/audio/volt_snap.tres")
const HIT: AudioStream = preload("res://art/audio/volt_hit.tres")
const FORK: AudioStream = preload("res://art/audio/volt_fork.wav")
const STRIKE: AudioStream = preload("res://art/audio/volt_strike.wav")
const THUNDER: AudioStream = preload("res://art/audio/volt_thunder.wav")
const HUM: AudioStream = preload("res://art/audio/volt_charge.wav")
const LEVEL: AudioStream = preload("res://art/audio/volt_level.wav")
const SNAP_DB: float = -4.0
const HIT_DB: float = 0.0
const FORK_DB: float = -3.0
const STRIKE_DB: float = 3.0
const THUNDER_DB: float = 3.0
const TRACE_RADIUS: float = 0.055
## With nobody locked, the cone (degrees) round the aim where it finds an enemy by itself.
const SEEK_CONE_DEGREES: float = 60.0
## A leap: how far (m), what is left of the energy and how long after the one before (s).
const LEAP_METRES: float = 4.5
const LEAP_FORCE: float = 0.62
const LEAP_SECONDS: float = 0.055
const LEAP_SIZE: float = 1.0
## The arc of the last cast of a chain, over that of the others.
const FINISHER_SIZE: float = 0.82
## The bolt from above: from how high (m) and how wide, in the third cast of a chain, on the third
## level and on the last one.
const SKY_BOLTS: Array[Vector2] = [Vector2(2.5, 1.45), Vector2(7.0, 1.9), Vector2(16.0, 2.9)]
const GROUND_PROBE: float = 2.5

var _coil: VoltArc
var _struck: Array[Creature] = []


func charge_look() -> ChargeLook:
	var look: ChargeLook = ChargeLook.new()

	look.hum = HUM
	look.level_sound = LEVEL
	look.has_dust = false

	return look


## The lightning gathers in the hand and runs over the body.
func show_charge(is_held: bool) -> void:
	if not is_held:
		if _coil != null:
			_coil.queue_free()

		_coil = null

		return

	if _coil == null:
		_coil = VoltArc.sample()
		_coil.top_level = true
		add_child(_coil)
		_coil.set_process(false)

	_coil.global_position = hand_point()
	_coil.coil(caster().global_position, front(), level_now() - 1, held_seconds)


func land_on(creature: Creature, impact: Impact, point: Vector3) -> void:
	super(creature, impact, point)
	_struck.append(creature)
	SpellTouch.shove(creature, impact.direction.slide(Vector3.UP).normalized(), power.shove)


func weight() -> CombatFeel.Weight:
	return CombatFeel.Weight.HEAVY if power.finale_energy > 0.0 else super()


func _prepare() -> void:
	EffectPrewarm.keep(VoltArc.sample(), self)
	EffectPrewarm.keep(VoltField.echo(1.0), self)


## The lightning has its own (VoltField).
func _flash_hand(_from: Vector3, _way: Vector3) -> void:
	pass


func _strike(from: Vector3, way: Vector3) -> void:
	var goal: Vector3 = _goal_from(from, way)
	var size: float = power.size + (FINISHER_SIZE if is_finisher() else 0.0)
	var hit: Dictionary
	var end: Vector3

	way = from.direction_to(goal)
	hit = _trace(from, from + way * power.reach, caster())
	end = hit.get("position", from + way * power.reach)
	_struck.clear()
	VoltArc.flash(self, from, end, not hit.is_empty(), size, step if level == 1 else 2)
	_play(SNAP, from, SNAP_DB + level)

	if hit.is_empty():
		return

	_hurt(end, way, power.radius, energy_now())
	_play(HIT, end, HIT_DB + level)
	_come_down(end)

	if power.repeats > 0 and hit.collider is Creature:
		_leap(end, power, _struck.duplicate())


## Where it goes: the locked one, the closest in front of the aim, or the aim.
func _goal_from(from: Vector3, way: Vector3) -> Vector3:
	var target: Node3D = aim_body

	if not is_instance_valid(target):
		target = SpellTouch.nearest_to_line(from, way, power.reach, SEEK_CONE_DEGREES, get_tree())

	if target == null:
		return from + way * power.reach

	return target.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT


func _trace(from: Vector3, end: Vector3, except: Node3D) -> Dictionary:
	return FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, end, TRACE_RADIUS, except
	)


func _hurt(point: Vector3, way: Vector3, radius: float, energy: float) -> void:
	var impact: Impact = Impact.new(point, way, radius, energy)

	impact.is_spell = true
	Destruction.strike(impact, self)


## The bolt from above, on the point of the contact.
func _come_down(end: Vector3) -> void:
	var bolt: Vector2 = SKY_BOLTS[clampi(level - 2, 0, SKY_BOLTS.size() - 1)]
	var ground: Vector3

	if not is_finisher() and level < 3:
		return

	VoltArc.flash(self, end + Vector3.UP * bolt.x, end, true, bolt.y, 3)

	if power.finale_energy <= 0.0:
		_play(STRIKE, end, STRIKE_DB)

		return

	ground = Destruction.ground_under(end, GROUND_PROBE, self)
	ground = ground if ground.is_finite() else end
	_play(THUNDER, end, THUNDER_DB)
	_hurt(ground + Vector3.UP * 0.5, Vector3.DOWN, power.finale_radius, power.finale_energy)
	VoltStorm.break_out(self, ground, bolt.x, power.finale_radius)


## From the one it hit on to others near it, each once and never through a wall.
func _leap(origin: Vector3, of_now: QuickSpellNumbers, passed: Array[Creature]) -> void:
	var left: int = of_now.repeats
	var energy: float = of_now.energy * LEAP_FORCE

	for creature in SpellTouch.living_near(origin, LEAP_METRES, get_tree()):
		if left <= 0:
			break

		if creature in passed:
			continue

		var goal: Vector3 = creature.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
		var hit: Dictionary = _trace(origin, goal, passed[0] if not passed.is_empty() else null)

		if hit.get("collider") != creature:
			continue

		left -= 1
		VoltArc.flash(self, origin, hit.position, true, LEAP_SIZE, left % 3)
		_hurt(hit.position, origin.direction_to(goal), of_now.radius, energy)
		_play(FORK, hit.position, FORK_DB, 1.0 + 0.08 * left)
