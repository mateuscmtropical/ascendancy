extends GutTest
## The clips of a body turn the same bones (WholeClips): one that another clip turned does not stay
## where that clip left it.

const HERO: PackedScene = preload("res://features/player/player.tscn")
const BANDIT: PackedScene = preload("res://features/mobs/bandit_model.tscn")
const KNIGHT: PackedScene = preload("res://features/floor/knight_model.tscn")
const CUT: StringName = &"flow/Slash_Horizontal"
## What may come after it, in which the collar bones do not move.
const STILL: Array[StringName] = [&"dash/Dash_Armed", &"bow/Bow_Away"]
const COLLAR: StringName = &"clavicle_r"


func test_every_clip_turns_the_bones_another_one_turns(
	scene: PackedScene = use_parameters([HERO, BANDIT, KNIGHT])
) -> void:
	var body: Node = add_child_autofree(scene.instantiate())
	var player: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	var bones: Dictionary[StringName, bool] = {}
	var lacking: Dictionary[String, Array] = {}

	for clip in player.get_animation_list():
		for bone in _turned_by(player.get_animation(clip)):
			bones[bone] = true

	for clip in player.get_animation_list():
		var turned: Array[StringName] = _turned_by(player.get_animation(clip))
		var still: Array = bones.keys().filter(
			func(bone: StringName) -> bool: return bone not in turned
		)

		if not still.is_empty():
			lacking[clip] = still

	assert_gt(player.get_animation_list().size(), 5)
	assert_eq(lacking, {}, "bones that stay where another clip left them")


func test_what_comes_after_a_cut_has_its_own_collar_bone(
	after: StringName = use_parameters(STILL)
) -> void:
	var hero: Node = add_child_autofree(HERO.instantiate())
	var model: CharacterModel = hero.find_children("*", "CharacterModel", true, false)[0]
	var player: AnimationPlayer = model._animation_player
	var skeleton: Skeleton3D = model.skeleton()
	var bone: int = skeleton.find_bone(COLLAR)
	var rest: Quaternion = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()

	player.play(CUT, 0.0)
	player.advance(player.current_animation_length * 0.5)
	assert_gt(rad_to_deg(rest.angle_to(skeleton.get_bone_pose_rotation(bone))), 5.0, "in the cut")

	player.play(after, 0.0)
	player.advance(0.1)
	assert_lt(rad_to_deg(rest.angle_to(skeleton.get_bone_pose_rotation(bone))), 0.5, after)


## Each file has its own rest: the clips of ual1 and ual2 were drawn on another body.
func test_a_bone_kept_still_stands_as_in_the_file_of_its_clip() -> void:
	var hero: Node = add_child_autofree(HERO.instantiate())
	var player: AnimationPlayer = hero.find_children("*", "AnimationPlayer", true, false)[0]
	var rest_by_file: Dictionary[String, Dictionary] = {}
	var kept: int = 0
	var wrong: Dictionary[String, float] = {}

	for title in player.get_animation_list():
		var clip: Animation = player.get_animation(title)
		var file: String = clip.resource_path.get_slice("::", 0)

		for track in clip.get_track_count():
			if clip.track_is_imported(track) or file.is_empty():
				continue

			if not rest_by_file.has(file):
				rest_by_file[file] = _rest_in_file(file)

			var bone: StringName = clip.track_get_path(track).get_concatenated_subnames()
			var held: Quaternion = clip.rotation_track_interpolate(track, 0.0)
			var off: float = rad_to_deg(held.angle_to(rest_by_file[file][bone]))

			kept += 1

			if off > 0.1:
				wrong["%s %s" % [title, bone]] = snappedf(off, 0.1)

	assert_gt(kept, 80, "the bones made whole")
	assert_eq(wrong, {}, "degrees off the rest of their file")


## The rest of the bones in the .glb itself: what the importer compares a track with to drop it.
func _rest_in_file(path: String) -> Dictionary[StringName, Quaternion]:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	var rest_by_bone: Dictionary[StringName, Quaternion] = {}

	file.seek(12)

	var size: int = file.get_32()

	file.seek(20)

	for node in JSON.parse_string(file.get_buffer(size).get_string_from_utf8())["nodes"]:
		if node.get("name", "") in WholeClips.BONES:
			var turn: Array = node.get("rotation", [0.0, 0.0, 0.0, 1.0])

			rest_by_bone[StringName(node["name"])] = Quaternion(turn[0], turn[1], turn[2], turn[3])

	return rest_by_bone


## The tips of the fingers are left out: no clip needs them.
func _turned_by(clip: Animation) -> Array[StringName]:
	var turned: Array[StringName] = []

	for track in clip.get_track_count():
		var bone: StringName = clip.track_get_path(track).get_concatenated_subnames()

		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and not bone.contains("_leaf"):
			turned.append(bone)

	return turned
