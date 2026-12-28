class_name StarDartSpell
extends QuickSpell
## Star Darts, the starter spell from afar: a flick of the left hand looses a few darts of light
## that open and close on the enemy (the locked one, the one in front, or the closest to the middle
## of the screen). Weak one by one and cheap: the shot to keep up while running, rolling and
## jumping. In a chain the first cast opens like a fan lying down, the second standing up, and the
## third is a whole crown of them, thrown with the body.
##
## Charged: II, five darts that burst wider. III, seven, one after the other, and each leaps on to
## a second enemy. IV, nine, and a comet behind them that bursts over everybody there.

const THROW: AudioStream = preload("res://art/audio/star_dart_throw.tres")
const STORM: AudioStream = preload("res://art/audio/star_storm.wav")
const HUM: AudioStream = preload("res://art/audio/star_charge.wav")
const LEVEL: AudioStream = preload("res://art/audio/star_level.wav")
const THROW_DB: float = -6.0
const STORM_DB: float = -3.0
## How wide the fan opens (degrees, end to end) at FULL_FAN_METRES or more; closer, less, or the
## outer darts would go round the enemy.
const FAN_DEGREES: float = 46.0
const FULL_FAN_METRES: float = 9.0
const FAN_LIFT_DEGREES: float = 9.0
## The lean of the fan of the second cast, and how far off the aim the crown opens (degrees).
const STANDING_DEGREES: float = 62.0
const CROWN_DEGREES: float = 27.0
## Darts more in the third cast of a chain.
const FINISHER_DARTS: int = 2
## A crown leaves one after the other, this far apart (s); the comet, this long after the last.
const STAGGER_SECONDS: float = 0.028
const COMET_SECONDS: float = 0.12
## With nobody locked, the cone (degrees) round the aim where a dart finds an enemy by itself.
const SEEK_CONE_DEGREES: float = 24.0


func charge_look() -> ChargeLook:
	var look: ChargeLook = ChargeLook.new()

	look.mote = StarDart._star_quad()
	look.mote_size = 0.3
	look.hum = HUM
	look.level_sound = LEVEL

	# As many stars round the hand as darts will leave it.
	for of_level in range(1, level_count() + 1):
		look.motes.append(numbers.at(of_level).count)

	return look


func _prepare() -> void:
	EffectPrewarm.keep(StarDart.sample(numbers.color), self)
	EffectPrewarm.keep(SpellBurst.sample(numbers.color), self)
	EffectPrewarm.keep(SpellDust.sample(numbers.color), self)


func _strike(from: Vector3, way: Vector3) -> void:
	var goal: Vector3 = from + way * power.reach
	var target: Node3D = aim_body
	var count: int = power.count + (FINISHER_DARTS if is_finisher() else 0)
	var stagger: float = STAGGER_SECONDS if is_heavy() else 0.0

	if not is_instance_valid(target):
		target = SpellTouch.nearest_to_line(from, way, power.reach, SEEK_CONE_DEGREES, get_tree())

	if target != null:
		goal = target.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
		way = from.direction_to(goal)

	var opening: float = clampf(from.distance_to(goal) / FULL_FAN_METRES, 0.0, 1.0)

	for index in count:
		var dart: StarDart = StarDart.new_from(self, goal, target)

		dart.loose(from, _way_of(index, count, way, opening), index * stagger)

	if power.finale_energy > 0.0:
		StarDart.new_comet(self, goal, target).loose(
			from, way, count * STAGGER_SECONDS + COMET_SECONDS
		)

	_play(STORM if is_heavy() else THROW, from, STORM_DB if is_heavy() else THROW_DB)


## The way out of dart index of count: a fan (lying, or standing up in the second cast), or a crown
## all round the aim for the big ones.
func _way_of(index: int, count: int, way: Vector3, opening: float) -> Vector3:
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var share: float = float(index) / maxi(count - 1, 1) - 0.5
	var lean: float = deg_to_rad(STANDING_DEGREES) if step == 1 else 0.0
	var across: Vector3
	var lift: float

	if is_heavy():
		across = side.rotated(way, TAU * index / count)

		return way.rotated(way.cross(across).normalized(), deg_to_rad(CROWN_DEGREES) * opening)

	across = side.rotated(way, lean)
	lift = deg_to_rad(FAN_LIFT_DEGREES * opening) * (1.0 - absf(share))

	return (
		way
		. rotated(way.cross(across).normalized(), deg_to_rad(FAN_DEGREES * opening) * share)
		. rotated(side, lift)
	)
