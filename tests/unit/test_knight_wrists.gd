extends GutTest
## No dagger blow of the knight throws a hand half round between two samples. In fang_flurry the
## left dagger was cocked behind the shoulder 4 frames before its cut: the hand stood still and
## then turned 164 degrees in two samples. Measured in the body's space, with the arm's own turn.

const BODY: PackedScene = preload("res://features/floor/knight_model.tscn")
const HANDS: Array[StringName] = [&"hand_l", &"hand_r"]
const SAMPLE_SECONDS: float = 1.0 / 60.0
## Number of Claude: the strikes themselves reach 57 and the old flurry 90.
const MAX_TURN_DEGREES: float = 70.0

var _skeleton: Skeleton3D


func before_each() -> void:
	var body: Node = BODY.instantiate()

	add_child_autofree(body)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]


func test_no_hand_snaps_round_in_a_dagger_blow() -> void:
	for clip: StringName in [
		&"fang_flurry", &"twin_fangs", &"low_rake", &"falling_scissors", &"forsworn_rush"
	]:
		for hand in HANDS:
			var turns: Array[float] = _turns_of(_clip_of(clip), hand)

			assert_lt(
				turns.max(),
				MAX_TURN_DEGREES,
				"%s, %s at sample %d" % [clip, hand, turns.find(turns.max())]
			)


func _clip_of(clip: StringName) -> Animation:
	var library: AnimationLibrary = (
		KnightModel.RUSH if KnightModel.RUSH.has_animation(clip) else KnightModel.MOVES
	)

	return library.get_animation(clip)


func _turns_of(clip: Animation, hand: StringName) -> Array[float]:
	var turns: Array[float] = []
	var tracks: Dictionary[int, int] = _rotation_tracks(clip)
	var before: Quaternion = _turned(clip, tracks, hand, 0.0)

	for sample in range(1, int(clip.length / SAMPLE_SECONDS)):
		var now: Quaternion = _turned(clip, tracks, hand, sample * SAMPLE_SECONDS)

		turns.append(rad_to_deg(before.angle_to(now)))
		before = now

	return turns


## How `bone` is turned in the body at that time, down the chain of its parents.
func _turned(
	clip: Animation, tracks: Dictionary[int, int], bone: StringName, seconds: float
) -> Quaternion:
	var turned: Quaternion = Quaternion.IDENTITY
	var index: int = _skeleton.find_bone(bone)

	while index >= 0:
		var own: Quaternion = (
			clip.rotation_track_interpolate(tracks[index], seconds)
			if tracks.has(index)
			else _skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
		)

		turned = own * turned
		index = _skeleton.get_bone_parent(index)

	return turned


func _rotation_tracks(clip: Animation) -> Dictionary[int, int]:
	var tracks: Dictionary[int, int] = {}

	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var bone: String = clip.track_get_path(track).get_concatenated_subnames()

			tracks[_skeleton.find_bone(bone)] = track

	return tracks
