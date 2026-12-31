class_name PoseFade
extends SkeletonModifier3D
## Eases a change of who poses the body (the steps of StrideTree, the clips of the AnimationPlayer),
## which their own blends do not see: the pose that showed goes on turning as it was, slower and
## slower, while it becomes the new one. From a pose held still the legs stopped for a frame at
## every change. The first of the layers: the others add to it.

## The pose that leaves goes this part of the way to the new one by itself, at most; a bone that
## was turning away from it only this long (s).
const OWN_WAY: float = 0.7
const AWAY_SECONDS: float = 0.015
const STILL: float = 0.01
## A leg with a long way to go (folded behind him when he brakes on it) takes longer than the rest:
## on average no faster than this (rad/s).
const LEG_SPEED: float = 14.0

var _hips: int = -1
var _bones: int = 0
var _leg_bones: PackedInt32Array = []
## What this layer let through in the last frame and in the one before it, and how long that took.
var _shown: Array[Quaternion] = []
var _before: Array[Quaternion] = []
var _shown_hips: Vector3
var _before_hips: Vector3
var _frame: float = 1.0
## The pose that leaves, how fast each bone of it turns (rad/s round this axis, in its parent) and
## for how long (s) it goes on.
var _from: Array[Quaternion] = []
var _turns: PackedVector3Array = []
var _lasts: PackedFloat32Array = []
var _from_hips: Vector3
var _hips_speed: Vector3
var _seconds: float = 0.0
## How long each bone takes, and the one that takes longest.
var _lengths: PackedFloat32Array = []
var _length: float = 0.0
## Nobody has seen the new pose yet.
var _is_new: bool = false


func _init() -> void:
	name = &"PoseFade"


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton == null:
		return

	_hips = new_skeleton.find_bone(Footwork.HIPS[0])
	_bones = new_skeleton.get_bone_count()

	for poses: Array[Quaternion] in [_shown, _before, _from]:
		poses.resize(_bones)

	_turns.resize(_bones)
	_lasts.resize(_bones)
	_lengths.resize(_bones)
	_leg_bones.clear()

	for bone: StringName in Footwork.LEGS[0] + Footwork.LEGS[1]:
		if new_skeleton.find_bone(bone) >= 0:
			_leg_bones.append(new_skeleton.find_bone(bone))

	_note(new_skeleton)
	_note(new_skeleton)


## From the pose that showed last (before the other layers) to the one that comes now, in seconds;
## asked twice for the same pose, the longer time.
func start(seconds: float) -> void:
	_from.assign(_shown)
	_from_hips = _shown_hips
	_hips_speed = (_shown_hips - _before_hips) / _frame

	for bone in _bones:
		_turns[bone] = _turn_between(_before[bone], _shown[bone]) / _frame

	_seconds = 0.0
	_length = maxf(seconds, _length) if _is_new else seconds
	_is_new = true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	_seconds += delta

	if _seconds < _length:
		_ease(skeleton)

	if delta > 0.0:
		_note(skeleton)
		_frame = delta


func _ease(skeleton: Skeleton3D) -> void:
	if _is_new:
		_is_new = false
		_time(skeleton)

	var leaving_hips: Vector3 = _from_hips + _hips_speed * _gone(_lengths[_hips] * OWN_WAY * 0.5)

	skeleton.set_bone_pose_position(
		_hips, leaving_hips.lerp(skeleton.get_bone_pose_position(_hips), _share_of(_hips))
	)

	for bone in _bones:
		var leaving: Quaternion = _from[bone]
		var angle: float = _turns[bone].length() * _gone(_lasts[bone])

		if angle > STILL:
			leaving = Quaternion(_turns[bone].normalized(), angle) * leaving

		skeleton.set_bone_pose_rotation(
			bone, leaving.slerp(skeleton.get_bone_pose_rotation(bone), _share_of(bone))
		)


func _share_of(bone: int) -> float:
	return smoothstep(0.0, 1.0, _seconds / _lengths[bone])


## Seen the new pose: how long each bone takes to it, and how long it goes on by itself.
func _time(skeleton: Skeleton3D) -> void:
	_lengths.fill(_length)

	for bone in _leg_bones:
		var way: float = _from[bone].angle_to(skeleton.get_bone_pose_rotation(bone))

		_lengths[bone] = maxf(_length, way / LEG_SPEED)

	for bone in _bones:
		_lasts[bone] = _last_of(bone, skeleton.get_bone_pose_rotation(bone))
		_length = maxf(_length, _lengths[bone])


## How long (s) that bone goes on turning by itself towards its place in the new pose.
func _last_of(bone: int, place: Quaternion) -> float:
	var speed: float = _turns[bone].length()
	var way: float

	if speed < STILL:
		return AWAY_SECONDS

	way = _turn_between(_from[bone], place).dot(_turns[bone]) / (speed * speed)

	return clampf(way * OWN_WAY, AWAY_SECONDS, maxf(_lengths[bone], AWAY_SECONDS))


## The seconds at full speed that what slows down over last (s) has gone by now.
func _gone(last: float) -> float:
	return last * (1.0 - exp(-_seconds / last))


func _note(skeleton: Skeleton3D) -> void:
	var oldest: Array[Quaternion] = _before

	_before = _shown
	_shown = oldest
	_before_hips = _shown_hips
	_shown_hips = skeleton.get_bone_pose_position(_hips)

	for bone in _bones:
		_shown[bone] = skeleton.get_bone_pose_rotation(bone)


## The turn (axis by angle, rad) that takes one to other the short way.
static func _turn_between(one: Quaternion, other: Quaternion) -> Vector3:
	var turn: Quaternion = other * one.inverse()

	if turn.w < 0.0:
		turn = -turn

	return turn.get_axis() * turn.get_angle() if turn.get_angle() > 1e-4 else Vector3.ZERO
