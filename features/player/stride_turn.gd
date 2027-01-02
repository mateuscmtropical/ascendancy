class_name StrideTurn
extends SkeletonModifier3D
## The legs walk where the body goes while the chest keeps the locked enemy in front: round it,
## the hips turn to the way of the travel and the trunk turns back over them; backing off, the same
## step runs backward (is_backward). It is how a game with one forward run strafes in every
## direction (orientation warping); the run and the walk stay the ones the owner picked. Sprinting
## and unlocked, the body faces its way and this does nothing. Numbers of Claude.
## The hero goes with his whole body (the owner, 2027-01-02: "a movimentação do tronco está errada
## ao andar mirando, só as pernas que se movem"): with the hips alone turned, 64 to 110 degrees
## under a chest that stood still, he was two men cut at the waist. Now the hips take part of the
## way (hip_share) and the feet the rest, and the chest goes with the hips part of theirs
## (chest_kept); the eyes stay on the enemy.

## Past this angle (rad) from the body's front the step runs backward, and it goes back to forward
## this much earlier, so a way along the side does not flicker.
const BACKWARD_ANGLE: float = 1.75
const BACKWARD_HYSTERESIS: float = 0.3
## How much of the turn the whole body takes (the rest is the hips') and the hips' limit (rad).
const BODY_SHARE: float = 0.22
const MAX_HIP_TURN: float = 1.15
const FOLLOW: float = 14.0
const REST: float = 0.005
## The hips and the trunk over them, with the share of the turn each piece gives back: the hero's
## skeleton and the goblins'.
const TRUNK: Dictionary[StringName, float] = {&"spine_01": 0.55, &"spine_02": 0.45}
const NECK: StringName = &"neck_01"
const SMALL_TRUNK: Dictionary[StringName, float] = {&"spine": 0.55, &"chest": 0.45}
## On four legs the whole body turns to its way and the neck brings the eyes back to the prey, as a
## wolf goes round it: side on, looking at it.
const BEAST_BODY: StringName = &"root"
const BEAST_PAW: StringName = &"forefoot.L"
const BEAST_TRUNK: Dictionary[StringName, float] = {
	&"spine": 0.1, &"chest": 0.15, &"neck": 0.35, &"head": 0.3
}

## A fighter who faces the enemy squarely can turn the legs through the full side step.
var hip_limit: float = MAX_HIP_TURN
## Of the turn of the legs, what the hips take (the feet go the rest of it under them); of that of
## the hips, what the chest keeps.
var hip_share: float = 1.0
var chest_kept: float = 0.0
## How much (rad) the trunk comes up from the lean of the clip, which is that of who goes ahead.
var upright: float = 0.0

## The step runs backward now.
var is_backward: bool = false

var _wanted: float = 0.0
var _shown: float = 0.0
var _hips_shown: float = 1.0
var _kept_shown: float = 0.0
var _upright_shown: float = 0.0


func _ready() -> void:
	active = false


## The body goes along `way` (rad, from its front, positive to its left); 0 when it faces its way.
func travel(way: float) -> void:
	var limit: float = BACKWARD_ANGLE - (BACKWARD_HYSTERESIS if is_backward else 0.0)

	is_backward = absf(way) > limit
	upright = upright if is_backward else 0.0
	_wanted = clampf(wrapf(way + PI, -PI, PI) if is_backward else way, -hip_limit, hip_limit)
	active = active or absf(_wanted) > REST or upright > REST


## How much (rad) the hips still have to turn to the way of now.
func left_to_turn() -> float:
	return absf(_wanted - _shown)


## Where the body looks (world, flat) going along `way` with the enemy along `target`: at it, a
## little turned to the side the legs go.
## share: how much of the turn the whole body takes.
static func facing(target: Vector3, way: Vector3, share: float = BODY_SHARE) -> Vector3:
	var angle: float = angle_from(target, way)
	var side: float = angle if absf(angle) <= BACKWARD_ANGLE else wrapf(angle + PI, -PI, PI)

	return target.rotated(Vector3.UP, side * share)


## Signed angle (rad, positive to the left) from one flat direction to another.
static func angle_from(front: Vector3, way: Vector3) -> float:
	return angle_difference(atan2(front.x, front.z), atan2(way.x, way.z))


static func is_beast(skeleton: Skeleton3D) -> bool:
	return skeleton.find_bone(BEAST_PAW) >= 0 and skeleton.find_bone(BEAST_BODY) >= 0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var follow: float = 1.0 - exp(-FOLLOW * delta)
	var hip_turn: float
	var legs: Array[PackedInt32Array] = []
	var feet: Array[Transform3D] = []

	_shown = lerpf(_shown, _wanted, follow)
	_hips_shown = lerpf(_hips_shown, hip_share, follow)
	_kept_shown = lerpf(_kept_shown, chest_kept, follow)
	_upright_shown = lerpf(_upright_shown, upright, follow)

	if maxf(absf(_shown), _upright_shown) <= REST and maxf(absf(_wanted), upright) <= REST:
		_shown = 0.0
		active = false

		return

	var is_man: bool = skeleton.find_bone(Footwork.HIPS[0]) >= 0
	var trunk: Dictionary[StringName, float] = TRUNK if is_man else SMALL_TRUNK
	var hips: StringName = Footwork.HIPS[0 if is_man else 1]
	# Some skeletons lie down inside their model.
	var up: Vector3 = (skeleton.global_basis.inverse() * Vector3.UP).normalized()

	if is_beast(skeleton):
		trunk = BEAST_TRUNK
		hips = BEAST_BODY

	hip_turn = _shown * _hips_shown

	if is_man and _hips_shown < 1.0:
		legs = _legs_of(skeleton)
		feet = _feet_turned(skeleton, legs, skeleton.find_bone(hips), Basis(up, _shown))

	CastTension.turn_in_body(skeleton, hips, up, hip_turn)

	for bone in trunk:
		CastTension.turn_in_body(skeleton, bone, up, -hip_turn * (1.0 - _kept_shown) * trunk[bone])

	for side in legs.size():
		LegReach.plant_bones(skeleton, legs[side][0], legs[side][1], legs[side][2], feet[side])

	if not is_man:
		return

	# the chest comes up, and the eyes go back to where the body looks
	for bone in trunk:
		CastTension.turn_in_body(skeleton, bone, Vector3.LEFT, _upright_shown * trunk[bone])

	CastTension.turn_in_body(skeleton, NECK, Vector3.RIGHT, _upright_shown)
	CastTension.turn_in_body(skeleton, NECK, up, -hip_turn * _kept_shown)


static func _legs_of(skeleton: Skeleton3D) -> Array[PackedInt32Array]:
	var legs: Array[PackedInt32Array] = []

	for leg: Array in RunLean.LEGS:
		legs.append(PackedInt32Array(leg.map(skeleton.find_bone)))

	return legs


## The feet of the clip, all the way round to where he goes, about the line of the hips.
static func _feet_turned(
	skeleton: Skeleton3D, legs: Array[PackedInt32Array], hips: int, turn: Basis
) -> Array[Transform3D]:
	var middle: Vector3 = skeleton.get_bone_global_pose(hips).origin
	var feet: Array[Transform3D] = []

	for leg in legs:
		var foot: Transform3D = skeleton.get_bone_global_pose(leg[2])

		feet.append(Transform3D(turn * foot.basis, middle + turn * (foot.origin - middle)))

	return feet
