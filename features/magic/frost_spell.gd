class_name FrostSpell
extends QuickSpell
## Frost Spikes, the starter spell of control: the hand comes down and teeth of ice break out of the
## ground one after the other in a line, up to the aim. They hurt more than a dart, once however
## many touch the same body, and whoever they catch goes slow for a while: the wolf that no longer
## reaches you, the brute whose blow gives you time to roll.

const CAST_SOUND: AudioStream = preload("res://art/audio/frost_rise.tres")
const CAST_DB: float = -4.0
## The first spike (m from the feet), the time between them and how far each one leans off the line.
const FIRST_AT: float = 1.7
const STEP_SECONDS: float = 0.045
const SWAY: float = 0.22
## How far up and down the ground of the next spike is looked for.
const GROUND_PROBE: float = 1.6
const CHEST: float = 0.7


func _prepare() -> void:
	EffectPrewarm.keep(FrostSpike.sample(), self)


func _strike(_from: Vector3, _way: Vector3) -> void:
	var feet: Vector3 = caster().global_position
	var way: Vector3 = flat_way_from(feet)
	var side: Vector3 = way.cross(Vector3.UP)
	var whole: Impact = Impact.new(feet, way, numbers.radius, numbers.energy)
	var before: Vector3 = feet

	for index in numbers.count:
		var along: float = lerpf(FIRST_AT, numbers.reach, float(index) / maxi(numbers.count - 1, 1))
		var sway: float = SWAY if index % 2 == 0 else -SWAY
		var spot: Vector3 = feet + way * along + side * sway

		spot.y = before.y
		spot = Destruction.ground_under(spot, GROUND_PROBE, self)

		# A wall or a drop ends the line.
		if not spot.is_finite() or _is_walled(before, spot):
			break

		FrostSpike.rise(self, spot, way, index * STEP_SECONDS, whole)
		before = spot

	_play(CAST_SOUND, feet + way * FIRST_AT, CAST_DB)


func _is_walled(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from + Vector3.UP * CHEST, to + Vector3.UP * CHEST, Destruction.WORLD_LAYER
	)

	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
