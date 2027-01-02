class_name PackSpread
extends RefCounted
## The small slimes come at the hero from all round: near him each one bears away from the friends
## that come by the same side, and between blows it steps to the side with room. All in one heap in
## front of him, a single raised shield held every blow of the pack while each cut went through all
## five of them. The living armours close their ring round him the same way (ArmorBand). Wolves and
## bandits have PackHunt. Numbers of Claude.

## Who opens out, and how far round the prey each keeps from the next (rad).
const ROOM: Dictionary[Creature.Species, float] = {
	Creature.Species.SLIME: TAU / 5.0,
	Creature.Species.LIVING_ARMOR: TAU / 3.4,
}
## From how far to the prey (m) they do it.
const NEAR: float = 8.0
## How much of the way goes round instead of straight in, at most.
const ROUND: float = 1.4
## Less crowded than this, it keeps the side it had.
const SETTLED: float = 0.15


## Where to walk to reach the prey: straight at it, or bearing away from the crowd.
static func way_in(creature: Creature, to_prey: Vector3) -> Vector3:
	var ahead: Vector3 = to_prey.normalized()

	if to_prey.length() > NEAR:
		return ahead

	return ahead + ahead.cross(Vector3.UP) * clampf(crowding(creature), -1.0, 1.0) * ROUND


## The side to step to while it waits: 1 or -1, as Creature._strafe_side.
static func side(creature: Creature) -> float:
	var crowd: float = crowding(creature)

	return signf(crowd) if absf(crowd) > SETTLED else creature._strafe_side


## How much the living friends near the prey press it to one side of the ring (positive, towards
## the side 1 of _strafe_side); 0 for who does not spread, or with room on both sides.
static func crowding(creature: Creature) -> float:
	var press: float = 0.0
	var prey_at: Vector3 = creature.prey.global_position

	if not ROOM.has(creature.species):
		return press

	for member in creature.group:
		if not is_instance_valid(member) or member == creature or member.vitals.is_dead():
			continue

		if member.global_position.distance_to(prey_at) > NEAR:
			continue

		var apart: float = angle_difference(
			_bearing(member.global_position - prey_at), _bearing(creature.global_position - prey_at)
		)

		press += signf(apart) * maxf(1.0 - absf(apart) / ROOM[creature.species], 0.0)

	return press


static func _bearing(way: Vector3) -> float:
	return atan2(way.x, way.z)
