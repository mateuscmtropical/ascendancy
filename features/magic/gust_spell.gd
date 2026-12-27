class_name GustSpell
extends QuickSpell
## Gust, the starter spell for when they are on top of you: the open palm throws a wall of wind that
## hurts little and shoves everyone in front of the body away, breaking the blow they were about to
## give. The room it opens is what it is for: a dart, a charge or a roll fits in it.

const SOUND: AudioStream = preload("res://art/audio/gust.tres")
const SOUND_DB: float = -4.0
## The whole angle (degrees) it opens in front of the body.
const CONE_DEGREES: float = 100.0
## It starts at the chest (m from the ground) and this far in front of the body.
const HEIGHT: float = 1.0
const AHEAD: float = 0.6
## Who is at the end of it goes this share of the shove.
const FAR_SHARE: float = 0.55


func _prepare() -> void:
	EffectPrewarm.keep(GustWave.sample(numbers.color), self)


func _strike(_from: Vector3, _way: Vector3) -> void:
	var feet: Vector3 = caster().global_position
	var way: Vector3 = flat_way_from(feet)
	var origin: Vector3 = feet + Vector3.UP * HEIGHT + way * AHEAD
	var span: float = maxf(numbers.reach - AHEAD - numbers.radius, 0.1)
	var impact: Impact = Impact.new(origin, way, numbers.radius, numbers.energy, span)
	var caught: Array[Creature] = SpellTouch.living_near(feet, numbers.reach, get_tree()).filter(
		_is_in_front.bind(feet, way)
	)

	impact.is_spell = true
	Destruction.strike(impact, self)

	for creature in caught:
		var out: Vector3 = (creature.global_position - feet) * Vector3(1.0, 0.0, 1.0)
		var share: float = lerpf(1.0, FAR_SHARE, clampf(out.length() / numbers.reach, 0.0, 1.0))

		out = out.normalized().lerp(way, 0.5).normalized()
		SpellTouch.shove(creature, out, numbers.shove * share)

	GustWave.blow(self, feet, way)
	_play(SOUND, origin, SOUND_DB)


static func _is_in_front(creature: Creature, feet: Vector3, way: Vector3) -> bool:
	var out: Vector3 = (creature.global_position - feet) * Vector3(1.0, 0.0, 1.0)

	return out.length() < 0.6 or way.angle_to(out) <= deg_to_rad(CONE_DEGREES * 0.5)
