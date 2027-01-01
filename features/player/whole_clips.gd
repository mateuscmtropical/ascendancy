class_name WholeClips
extends RefCounted
## The clips of a body, made whole. The importer drops the track of a bone that stays at its rest
## all through a clip, and the AnimationPlayer leaves a bone that no track turns where the clip
## before put it: out of a cut the dash ran with the collar bone of the cut, the right arm up to 20
## degrees off. Here such a bone gets its track back, still, at the rest of the file of its clip.

const DONE: StringName = &"whole_clips"
## The bones that some clip keeps still and another one turns (test_whole_clips finds the ones that
## are missing here).
const BONES: Array[StringName] = [&"spine_01", &"clavicle_l", &"clavicle_r", &"ball_l", &"ball_r"]
## These were drawn on a mannequin that stands straighter than our bodies, and never turn these
## bones: at the rest of ours, whoever stopped leaned back 3 degrees as he came to his idle.
const MANNEQUIN_FILES: Array[String] = [
	"res://art/animations/ual1.glb", "res://art/animations/ual2.glb"
]
const MANNEQUIN_REST: Dictionary[StringName, Quaternion] = {
	&"spine_01": Quaternion(-0.064703, 0.0, 0.0, 0.997905),
}


## Every clip of library holds still the bones it does not turn. Once for each library: the bodies
## share them.
static func complete(library: AnimationLibrary, skeleton: Skeleton3D) -> void:
	if library.has_meta(DONE):
		return

	library.set_meta(DONE, true)

	for clip in library.get_animation_list():
		_hold_still(library.get_animation(clip), skeleton)


static func _hold_still(clip: Animation, skeleton: Skeleton3D) -> void:
	var body: StringName = clip.track_get_path(0).get_concatenated_names()

	for bone in BONES:
		var path: NodePath = NodePath("%s:%s" % [body, bone])

		if clip.find_track(path, Animation.TYPE_ROTATION_3D) >= 0:
			continue

		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)

		clip.track_set_path(track, path)
		clip.rotation_track_insert_key(track, 0.0, _rest_of(bone, clip, skeleton))


static func _rest_of(bone: StringName, clip: Animation, skeleton: Skeleton3D) -> Quaternion:
	if clip.resource_path.get_slice("::", 0) in MANNEQUIN_FILES and MANNEQUIN_REST.has(bone):
		return MANNEQUIN_REST[bone]

	return skeleton.get_bone_rest(skeleton.find_bone(bone)).basis.get_rotation_quaternion()
