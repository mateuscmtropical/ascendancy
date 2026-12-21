extends GutTest
## No blow turns the sword hand over within a frame. The first bake of the rising cut and of the
## cut out of the roll (P45) wound up with the blade straight down past the forearm: the fist went
## half a turn round to get there and the forearm flipped 179 degrees in a sixtieth of a second.

const FOREARM: StringName = &"lowerarm_r"
## Number of Claude: the old clips reach 58 (the pull back of the thrust).
const MAX_TURN_DEGREES: float = 80.0


func test_the_forearm_never_snaps(
	move: FighterMoves.Move = use_parameters(FighterMoves.SLASH_MOVES.keys())
) -> void:
	var clip: StringName = FighterMoves.ANIMATION_BY_MOVE[move]

	_assert_smooth(clip)

	if WeaponStyles.HEAVY_MOVE_CLIPS.has(move):
		_assert_smooth(WeaponStyles.HEAVY_MOVE_CLIPS[move])

	_assert_smooth(WeaponPoses.MOVE_CLIPS_BY_HOLD[WeaponPoses.Hold.FREE].get(move, clip))


func _assert_smooth(clip: StringName) -> void:
	var animation: Animation = MeleePoser.MELEE_LIBRARY.get_animation(clip.trim_prefix("melee/"))
	var track: int = _forearm_track(animation)
	var turns: Array = range(int(animation.length / MeleePoser.SAMPLE_SECONDS)).map(
		func(sample: int) -> float:
			var seconds: float = sample * MeleePoser.SAMPLE_SECONDS
			var from: Quaternion = animation.rotation_track_interpolate(track, seconds)
			var to: Quaternion = animation.rotation_track_interpolate(
				track, seconds + MeleePoser.SAMPLE_SECONDS
			)

			return rad_to_deg(from.angle_to(to))
	)

	assert_lt(turns.max(), MAX_TURN_DEGREES, "%s at sample %d" % [clip, turns.find(turns.max())])


func _forearm_track(animation: Animation) -> int:
	for track in animation.get_track_count():
		var is_forearm: bool = (
			animation.track_get_path(track).get_concatenated_subnames() == FOREARM
		)

		if is_forearm and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			return track

	return -1
