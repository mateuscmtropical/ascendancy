class_name SoftAim
extends RefCounted
## With nobody locked, a blow finds its own enemy: the nearest inside a cone around where the hero
## goes (or looks, standing) and within reach of a lunge. Until the strike he turns to it, softly,
## and BlowStep closes the gap. A locked target always comes first, and a blow with nobody in the
## cone goes where it always went. The cone and the range are ImpactTuning's.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")

var _foe: Node3D


## A blow starts: who it goes to and how far it lunges to get there. `locked` is the flat way to the
## locked target and `asked` the ground velocity the player asks for (both may be zero).
func begin(
	fighter: UnarmedFighter, body: Node3D, locked: Vector3, asked: Vector3, model: Node3D
) -> void:
	var is_locked: bool = not locked.is_zero_approx()
	var ahead: Vector3 = model.global_basis.z if asked.is_zero_approx() else asked

	_foe = null if is_locked else nearest(body, ahead)
	fighter.lunge_metres = BlowStep.metres_to(
		locked.length() if is_locked else distance_from(body), is_locked
	)


## Flat way from `body` to the enemy found, until the blow strikes; zero with none.
func way_from(body: Node3D, fighter: UnarmedFighter) -> Vector3:
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()]

	if not fighter.is_attacking() or fighter.move_seconds() >= strike or not _is_there():
		return Vector3.ZERO

	return _flat(_foe.global_position - body.global_position)


## How far (m) from `body` the enemy found is; INF with none.
func distance_from(body: Node3D) -> float:
	if not _is_there():
		return INF

	return _flat(_foe.global_position - body.global_position).length()


## reach: how far (m); the starter spells look further than a blow (QuickCast).
static func nearest(body: Node3D, ahead: Vector3, reach: float = TUNING.aim_range) -> Node3D:
	var way: Vector3 = _flat(ahead).normalized()
	var cosine: float = cos(deg_to_rad(TUNING.aim_cone_degrees * 0.5))
	var found: Node3D = null
	var found_at: float = reach

	if way.is_zero_approx() or not body.is_inside_tree():
		return null

	for foe: Node in body.get_tree().get_nodes_in_group(TargetLock.GROUP):
		var there: Node3D = foe as Node3D
		var away: Vector3

		if there == null:
			continue

		away = _flat(there.global_position - body.global_position)

		if away.length() < found_at and away.normalized().dot(way) >= cosine:
			found = there
			found_at = away.length()

	return found


func _is_there() -> bool:
	return is_instance_valid(_foe) and _foe.is_inside_tree() and _foe.is_in_group(TargetLock.GROUP)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
