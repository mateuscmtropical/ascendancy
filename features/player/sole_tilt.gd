class_name SoleTilt
extends SkeletonModifier3D
## After the knees bent to the ground (SlopeFeet, TwoBoneIK3D), each foot gets the turn that lays
## its sole on it: the bones above it moved, and it would have turned with them.

const FEET: Array[StringName] = [&"foot_l", &"foot_r"]

## Turn of each foot in the skeleton's space, set by SlopeFeet in the same frame.
var turns: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]

var _bones: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	name = &"SoleTilt"


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton != null:
		_bones = PackedInt32Array(FEET.map(new_skeleton.find_bone))


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	for side in _bones.size():
		var parent: int = skeleton.get_bone_parent(_bones[side])
		var above: Quaternion = (
			skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
		)

		skeleton.set_bone_pose_rotation(_bones[side], above.inverse() * turns[side])
