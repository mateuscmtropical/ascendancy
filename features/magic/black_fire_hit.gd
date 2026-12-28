class_name BlackFireHit
extends Impact
## Uncharged swings burn too. Only the three released cuts leave a plane of separation.

enum Stroke { SWING, THRUST, CRESCENT, SUNDER }

const WIDTH: Array[float] = [0.79, 0.15, 4.3, 2.6]
const ROLL: Array[float] = [0.0, PI * 0.27, 0.0, PI * 0.5]
const HEIGHT: Array[float] = [0.97, 1.13, 0.86, 1.06]

var stroke: Stroke = Stroke.SWING


## The edge may only graze a capsule. Keep the offset, but inside the visible flesh.
## A thrust cuts along the blade, with a slight cant to distinguish it from the drop.
func through(creature: Creature) -> Plane:
	var blade: Plane = blade_plane()
	var size: Vector2 = creature.body_size()
	var center: Vector3 = creature._body.global_position + Vector3.UP * size.y * 0.5
	var margin: float = size.x * 0.48

	if creature.species in CreatureShape.LYING_SPECIES:
		var belly: float = CreatureStats.BELLY_BY_SPECIES.get(creature.species, 0.0)
		center.y = creature._body.global_position.y + maxf(belly * creature.size, size.x)
	elif stroke == Stroke.CRESCENT:
		margin = size.y * 0.2

	var offset: float = clampf(blade.distance_to(center), -margin, margin)

	return Plane(blade.normal, center - blade.normal * offset)


static func launch(spell: QuickSpell, kind: Stroke, way: Vector3) -> BlackFireHit:
	var power: QuickSpellNumbers = spell.power
	var origin: Vector3 = spell.caster().global_position + Vector3.UP * HEIGHT[kind] + way * 0.49
	var hit: BlackFireHit = BlackFireHit.new(
		origin, way, power.radius, spell.energy_now(), power.reach
	)

	hit.is_spell = true
	hit.is_edged = true
	hit.stroke = kind
	hit.half_width = WIDTH[kind]
	hit.roll = ROLL[kind]
	Destruction.strike(hit, spell)

	if kind != Stroke.SWING:
		var wave: EclipseWave = EclipseWave.new()
		wave.release(spell, hit)

	return hit
