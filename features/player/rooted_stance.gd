class_name RootedStance
extends RefCounted
## The hero's legs between two blows struck on the spot (Footwork). The clips bring the front foot
## back only to lunge again, and the hips with it: chained, he kicked the air before each cut and
## rocked on a back leg that dragged on its toes. Here the front foot stays where the last lunge put
## it when the leg can hold it, the hips keep over the feet as they stand and the back heel comes
## down, so the weight goes from one leg to the other.
## Numbers of Claude, the owner did not choose them.

## A front foot asked back lets the clip's go this far (m) before it steps; any other, STEP_ERROR.
const PATIENCE: float = 0.5
## The hips go with the foot that stands furthest from the clip's by this share, no further (m).
const CARRY_SHARE: float = 0.8
const MAX_CARRY: float = 0.5
const CARRY_FOLLOW: float = 24.0
## A front foot that does come back skims the ground: this share of the arc of a step.
const LOW_ARC: float = 0.4
## How much of the clip's raised heel comes down.
const FLAT_SHARE: float = 0.5
const FADE_SECONDS: float = 0.1

var is_on: bool = false
## The blade is passing: only a foot far from its place leaves the ground now.
var is_striking: bool = false

var _share: float = 0.0
var _carry: Vector3 = Vector3.ZERO


## How far (m) the foot of side lets the clip's go before it steps to it; ahead, where he looks.
func patience(planted: Array[Transform3D], wanted: Transform3D, side: int, ahead: Vector3) -> float:
	var is_front: bool = (planted[side].origin - planted[1 - side].origin).dot(ahead) > 0.0
	var is_asked_back: bool = (wanted.origin - planted[side].origin).dot(ahead) < 0.0

	return (
		PATIENCE if is_on and (is_striking or is_front and is_asked_back) else Footwork.STEP_ERROR
	)


## The hips over the feet: away, from the clip's foot to where it stands (world); size, the leg's
## against the hero's.
func carry_hips(skeleton: Skeleton3D, hips: int, away: Vector3, size: float, delta: float) -> void:
	var asked: Vector3 = Vector3.ZERO
	var parent: int = skeleton.get_bone_parent(hips)
	var above: Basis = skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis()

	if is_on:
		asked = skeleton.global_basis.inverse() * Vector3(away.x, 0.0, away.z) * CARRY_SHARE
		asked = asked.limit_length(MAX_CARRY * size)

	_share = move_toward(_share, float(is_on), delta / FADE_SECONDS)
	_carry = _carry.lerp(asked, 1.0 - exp(-CARRY_FOLLOW * delta))

	if not _carry.is_zero_approx():
		skeleton.set_bone_pose_position(
			hips, skeleton.get_bone_pose_position(hips) + above.inverse() * _carry
		)


## Where the foot of leg (its bones, Footwork.LEGS) goes with the heel nearer the ground; the toes
## stay flat.
func flatten(skeleton: Skeleton3D, leg: Array, target: Transform3D, up: Vector3) -> Transform3D:
	var rest: Basis = skeleton.get_bone_global_rest(skeleton.find_bone(leg[2])).basis
	var along: Vector3 = target.basis.y.normalized()
	var axis: Vector3 = along.slide(up).normalized().cross(up).normalized()
	var turn: float = _slope(rest.y.normalized(), up) - _slope(along, up)

	turn *= FLAT_SHARE * _share

	if turn <= 0.0 or skeleton.find_bone(leg[3]) < 0 or not axis.is_normalized():
		return target

	CastTension.turn_in_body(skeleton, leg[3], axis, -turn)

	return Transform3D(Basis(axis, turn) * target.basis, target.origin)


static func _slope(along: Vector3, up: Vector3) -> float:
	return asin(clampf(along.dot(up), -1.0, 1.0))
