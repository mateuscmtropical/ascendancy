class_name GustSpell
extends QuickSpell
## Gust, the starter spell for when they are on top of you: the open palm throws a wall of wind that
## hurts little and shoves everyone in front of the body away, breaking the blow they were about to
## give. The room it opens is what it is for: a dart, a charge or a roll fits in it. In a chain the
## second cast sweeps them to the side and the third, thrown with the body, sends them further.
##
## Charged: II, a second wave behind the first, and both go further. III, all round the hero, and
## whoever it takes stays open for a moment. IV, that and a whirlwind that walks ahead, draws them
## in, cuts them and throws them out when it ends (GustWhirl).

const SOUND: AudioStream = preload("res://art/audio/gust.tres")
const BURST: AudioStream = preload("res://art/audio/gust_burst.wav")
const HIT: AudioStream = preload("res://art/audio/gust_hit.tres")
const HUM: AudioStream = preload("res://art/audio/gust_charge.wav")
const LEVEL: AudioStream = preload("res://art/audio/gust_level.wav")
const SOUND_DB: float = -2.0
const BURST_DB: float = 2.0
const HIT_DB: float = -1.0
## It starts at the chest (m from the ground) and this far in front of the body.
const HEIGHT: float = 1.0
const AHEAD: float = 0.6
## Who is at the end of it goes this share of the shove.
const FAR_SHARE: float = 0.55
## The second wave comes this long after the first.
const WAVE_SECONDS: float = 0.17
## How far to the side (degrees) the second cast of a chain sends them, and how much further the
## third one.
const SWEEP_DEGREES: float = 38.0
const FINISHER_SHOVE: float = 1.45
## Past this angle it goes all round the hero, and dazes for so long (s).
const ROUND_DEGREES: float = 300.0
const DAZE_SECONDS: float = 0.9
const WHIRL_AHEAD: float = 2.2


func _init() -> void:
	dust = SpellDust.Kind.WIND


func charge_look() -> ChargeLook:
	var look: ChargeLook = ChargeLook.new()

	look.gathers_wind = true
	look.hum = HUM
	look.level_sound = LEVEL

	return look


## A wave meets a body: its thud and the burst of air at the point of the contact.
func land_on(creature: Creature, impact: Impact, point: Vector3) -> void:
	super(creature, impact, point)
	SpellBurst.at(self, point, impact.direction, power.color, 0.8 * power.size, dust)
	_play(HIT, point, HIT_DB)


func _prepare() -> void:
	EffectPrewarm.keep(GustWave.sample(numbers.color), self)
	EffectPrewarm.keep(GustWhirl.sample(numbers.color), self)


func _strike(_from: Vector3, _way: Vector3) -> void:
	var feet: Vector3 = caster().global_position
	var way: Vector3 = flat_way_from(feet)
	var of_now: QuickSpellNumbers = power

	_blow(feet, way, of_now, energy_now())
	_play(BURST if is_heavy() else SOUND, feet + Vector3.UP, BURST_DB if is_heavy() else SOUND_DB)

	if of_now.finale_energy > 0.0:
		GustWhirl.send(self, feet + way * WHIRL_AHEAD, way, of_now)

	for wave in range(1, of_now.repeats):
		await get_tree().create_timer(WAVE_SECONDS, false, true).timeout
		_blow(caster().global_position, way, of_now, energy_now())
		_play(SOUND, caster().global_position + Vector3.UP, SOUND_DB, 0.85)


## One wave: who it reaches is hurt and goes with it.
func _blow(feet: Vector3, way: Vector3, of_now: QuickSpellNumbers, energy: float) -> void:
	var is_round: bool = of_now.spread_degrees >= ROUND_DEGREES
	var metres: float = of_now.shove * (FINISHER_SHOVE if is_finisher() else 1.0)
	var caught: Array[Creature] = SpellTouch.living_near(feet, of_now.reach, get_tree()).filter(
		_is_in_front.bind(feet, way, of_now.spread_degrees)
	)

	_strike_air(feet, way, of_now, energy, caught)

	for creature in caught:
		var out: Vector3 = (creature.global_position - feet) * Vector3(1.0, 0.0, 1.0)
		var share: float = lerpf(1.0, FAR_SHARE, clampf(out.length() / of_now.reach, 0.0, 1.0))

		if not is_round:
			out = out.normalized().lerp(_pushed_way(way), 0.5)

		SpellTouch.shove(creature, out.normalized(), metres * share)

		if is_round:
			SpellTouch.daze(creature, DAZE_SECONDS)

	GustWave.blow(self, feet, way, of_now, _lean())


## The damage: a tube of air ahead, or a ring all round, which goes through each body outwards (one
## blow alone would push everybody the way the hero looks, those behind him into his back).
func _strike_air(
	feet: Vector3, way: Vector3, of_now: QuickSpellNumbers, energy: float, caught: Array[Creature]
) -> void:
	var origin: Vector3 = feet + Vector3.UP * HEIGHT
	var length: float = maxf(of_now.reach - AHEAD - of_now.radius, 0.1)
	var whole: Impact = Impact.new(origin + way * AHEAD, way, of_now.radius, energy, length)

	whole.is_spell = true

	if of_now.spread_degrees >= ROUND_DEGREES:
		whole = Impact.new(origin, way, of_now.reach, energy)
		whole.is_spell = true

		for creature in caught:
			var spot: Vector3 = creature.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
			var out: Vector3 = (spot - origin) * Vector3(1.0, 0.0, 1.0)
			var touch: Impact = Impact.new(spot, out.normalized(), 1.0, energy)

			touch.is_spell = true
			touch.whole = whole
			Destruction.strike(touch, self)

	Destruction.strike(whole, self)


## The second cast of a chain is a backhand: they go off to its side.
func _pushed_way(way: Vector3) -> Vector3:
	return way.rotated(Vector3.UP, deg_to_rad(SWEEP_DEGREES)) if step == 1 and level == 1 else way


func _lean() -> float:
	return 0.35 if step == 1 and level == 1 else 0.0


static func _is_in_front(creature: Creature, feet: Vector3, way: Vector3, spread: float) -> bool:
	var out: Vector3 = (creature.global_position - feet) * Vector3(1.0, 0.0, 1.0)

	if spread >= ROUND_DEGREES or out.length() < 0.6:
		return true

	return way.angle_to(out) <= deg_to_rad(spread * 0.5)
