class_name WholeClips
extends RefCounted
## The clips of a body, made whole. The importer drops the track of a bone that stays at its rest
## all through a clip, and the AnimationPlayer leaves a bone that no track turns where the clip
## before put it: out of a cut the dash ran with the collar bone of the cut, the right arm up to 20
## degrees off. Here such a bone gets its track back, still.

const DONE: StringName = &"whole_clips"
## The bones that some clip keeps still and another one turns (test_whole_clips finds the ones that
## are missing here).
const BONES: Array[StringName] = [&"spine_01", &"clavicle_l", &"clavicle_r", &"ball_l", &"ball_r"]
## UAL1/UAL2 come from a rig whose rest for these bones differs from the hero mesh (spine_01 is
## 3.12 deg forward of the hero's rest); Godot drops constant tracks at the source file's own rest,
## so filling them with the target skeleton's rest would snap spine_01 back at the end of a stop.
const UAL_PATHS: Array[String] = [
	"res://art/animations/ual1.glb",
	"res://art/animations/ual2.glb",
]
const UAL_REST: Dictionary[StringName, Quaternion] = {
	&"spine_01": Quaternion(-0.06470262, 0.0, 0.0, 0.9979046),
	&"clavicle_l": Quaternion(-0.6040206, -0.34510303, -0.35671768, 0.62355077),
	&"clavicle_r": Quaternion(-0.6040206, 0.34510303, 0.35671768, 0.62355077),
	&"ball_l": Quaternion(0.00013713, -0.9643068, 0.2647871, 0.00049943),
	&"ball_r": Quaternion(0.00013713, -0.9643068, 0.2647871, 0.00049943),
}


## Every clip of library holds at its source rest the bones it does not turn. Once for each
## library: the bodies share them.
static func complete(library: AnimationLibrary, skeleton: Skeleton3D) -> void:
	if library.has_meta(DONE):
		return

	library.set_meta(DONE, true)
	var is_ual: bool = library.resource_path in UAL_PATHS

	for clip in library.get_animation_list():
		_hold_still(library.get_animation(clip), skeleton, is_ual)


static func _hold_still(clip: Animation, skeleton: Skeleton3D, is_ual: bool) -> void:
	var body: StringName = clip.track_get_path(0).get_concatenated_names()

	for bone in BONES:
		var path: NodePath = NodePath("%s:%s" % [body, bone])

		if clip.find_track(path, Animation.TYPE_ROTATION_3D) >= 0:
			continue

		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		var rotation: Quaternion = (
			UAL_REST[bone]
			if is_ual and UAL_REST.has(bone)
			else skeleton.get_bone_rest(skeleton.find_bone(bone)).basis.get_rotation_quaternion()
		)

		clip.track_set_path(track, path)
		clip.rotation_track_insert_key(track, 0.0, rotation)
