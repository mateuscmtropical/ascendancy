class_name StrideTurn
extends SkeletonModifier3D
## The legs walk where the body goes while the chest keeps the locked enemy in front: round it,
## the hips turn to the way of the travel and the trunk turns back over them; backing off, the same
## step runs backward (is_backward). It is how a game with one forward run strafes in every
## direction (orientation warping); the run and the walk stay the ones the owner picked. Sprinting
## and unlocked, the body faces its way and this does nothing. Numbers of Claude.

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
const SMALL_TRUNK: Dictionary[StringName, float] = {&"spine": 0.55, &"chest": 0.45}
## On four legs the whole body turns to its way and the spine, chest and neck curve in an S to
## bring the eyes back to the prey (ref: wolf-movement-example.mp4 top/side views).
const BEAST_BODY: StringName = &"root"
const BEAST_PAW: StringName = &"forefoot.L"
const BEAST_TRUNK: Dictionary[StringName, float] = {
	&"spine": 0.16, &"chest": 0.22, &"neck": 0.34, &"head": 0.28
}

## A fighter who faces the enemy squarely can turn the legs through the full side step.
var hip_limit: float = MAX_HIP_TURN

## The step runs backward now.
var is_backward: bool = false

var _wanted: float = 0.0
var _shown: float = 0.0


func _ready() -> void:
	active = false


## The body goes along `way` (rad, from its front, positive to its left); 0 when it faces its way.
func travel(way: float) -> void:
	var limit: float = BACKWARD_ANGLE - (BACKWARD_HYSTERESIS if is_backward else 0.0)

	is_backward = absf(way) > limit
	_wanted = clampf(wrapf(way + PI, -PI, PI) if is_backward else way, -hip_limit, hip_limit)
	active = active or absf(_wanted) > REST


## How much (rad) the hips still have to turn to the way of now.
func left_to_turn() -> float:
	return absf(_wanted - _shown)


## Where the body looks (world, flat) going along `way` with the enemy along `target`: at it, a
## little turned to the side the legs go.
static func facing(target: Vector3, way: Vector3) -> Vector3:
	var angle: float = angle_from(target, way)
	var side: float = angle if absf(angle) <= BACKWARD_ANGLE else wrapf(angle + PI, -PI, PI)

	return target.rotated(Vector3.UP, side * BODY_SHARE)


## Signed angle (rad, positive to the left) from one flat direction to another.
static func angle_from(front: Vector3, way: Vector3) -> float:
	return angle_difference(atan2(front.x, front.z), atan2(way.x, way.z))


static func is_beast(skeleton: Skeleton3D) -> bool:
	return skeleton.find_bone(BEAST_PAW) >= 0 and skeleton.find_bone(BEAST_BODY) >= 0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	_shown = lerpf(_shown, _wanted, 1.0 - exp(-FOLLOW * delta))

	if absf(_shown) <= REST and absf(_wanted) <= REST:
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

	CastTension.turn_in_body(skeleton, hips, up, _shown)

	for bone in trunk:
		CastTension.turn_in_body(skeleton, bone, up, -_shown * trunk[bone])
