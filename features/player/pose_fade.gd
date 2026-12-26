class_name PoseFade
extends SkeletonModifier3D
## Eases a change of who poses the body (the steps of StrideTree, the clips of the AnimationPlayer),
## which their own blends do not see: the pose that showed when it was asked goes smoothly to the
## new one. The first of the layers: the others add to it. Asleep the rest of the time.

var _bones: int = 0
var _from: Array[Quaternion] = []
var _shown: Array[Quaternion] = []
var _from_hips: Vector3
var _shown_hips: Vector3
var _hips: int = -1
var _seconds: float = 0.0
var _length: float = 0.0


func _init() -> void:
	name = &"PoseFade"
	active = false


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton == null:
		return

	_hips = new_skeleton.find_bone(Footwork.HIPS[0])
	_bones = new_skeleton.get_bone_count()
	_from.resize(_bones)
	_shown.resize(_bones)


## From the pose of now (the one before the layers) in seconds; in the middle of another change,
## from what it shows.
func start(seconds: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	if active:
		_from.assign(_shown)
		_from_hips = _shown_hips
	else:
		for bone in _bones:
			_from[bone] = skeleton.get_bone_pose_rotation(bone)

		_from_hips = skeleton.get_bone_pose_position(_hips)
		_shown.assign(_from)
		_shown_hips = _from_hips

	_seconds = 0.0
	_length = seconds
	active = seconds > 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var share: float

	_seconds += delta

	if _seconds >= _length:
		active = false

		return

	share = smoothstep(0.0, 1.0, _seconds / _length)
	_shown_hips = _from_hips.lerp(skeleton.get_bone_pose_position(_hips), share)
	skeleton.set_bone_pose_position(_hips, _shown_hips)

	for bone in _bones:
		_shown[bone] = _from[bone].slerp(skeleton.get_bone_pose_rotation(bone), share)
		skeleton.set_bone_pose_rotation(bone, _shown[bone])
