extends GutTest
## The clips of a weapon in each hand (P50, tools_src/dual_moves.py) as they are in melee.glb: all
## of them there, each as long as its frames, moving the body and coming home to the guard of two
## weapons. The creatures strike with those of both (BladeArts); the hero's blows of one weapon are
## made out of the others (tools_src/twin_solo.py), and it is his left dagger that is looked at.

## Last frame of each clip in tools_src/dual_moves.py, at 30 a second.
const LAST_FRAME_BY_CLIP: Dictionary[StringName, float] = {
	&"Dual_Idle": 90.0,
	&"Twin_Sweep": 31.0,
	&"Twin_Return": 31.0,
	&"Twin_Cross": 40.0,
	&"Twin_Scissor": 24.0,
	&"Twin_Open": 25.0,
	&"Twin_Stab": 30.0,
	&"Twin_Thrust": 29.0,
	&"Twin_Jab": 27.0,
	&"Twin_Lunge": 36.0,
	&"Twin_Smash": 43.0,
	&"Twin_Smash_Sweep": 37.0,
	&"Twin_Smash_Return": 37.0,
	&"Twin_Heavy_Cut": 60.0,
	&"Twin_Heavy_Thrust": 60.0,
	&"Twin_Heavy_Smash": 60.0,
	&"Twin_Run_Cut": 38.0,
	&"Twin_Run_Thrust": 36.0,
	&"Twin_Roll_Cut": 30.0,
	&"Slash_Diagonal_Off": 27.0,
	&"Slash_Horizontal_Off": 26.0,
	&"Slash_Rising_Off": 32.0,
	&"Chop_Off": 38.0,
	&"Chop_High_Off": 36.0,
	&"Smash_Off": 39.0,
	&"Smash_Side_Off": 36.0,
	&"Thrust_Off": 26.0,
	&"Stab_Quick_Off": 23.0,
	&"Thrust_Long_Off": 32.0,
	&"Slice_Off": 24.0,
	&"Heavy_Slash_Off": 60.0,
	&"Heavy_Thrust_Off": 60.0,
	&"Heavy_Smash_Off": 60.0,
	&"Run_Slash_Off": 38.0,
	&"Roll_Slash_Off": 30.0,
	&"Slash_Diagonal_Dual": 27.0,
	&"Slash_Horizontal_Dual": 26.0,
	&"Slash_Rising_Dual": 32.0,
	&"Chop_Dual": 38.0,
	&"Chop_High_Dual": 36.0,
	&"Smash_Dual": 39.0,
	&"Smash_Side_Dual": 36.0,
	&"Thrust_Dual": 26.0,
	&"Stab_Quick_Dual": 23.0,
	&"Thrust_Long_Dual": 32.0,
	&"Slice_Dual": 24.0,
	&"Heavy_Slash_Dual": 60.0,
	&"Heavy_Thrust_Dual": 60.0,
	&"Heavy_Smash_Dual": 60.0,
	&"Run_Slash_Dual": 38.0,
	&"Roll_Slash_Dual": 30.0,
}
const FRAMES_PER_SECOND: float = 30.0
const GUARD: StringName = &"melee/Dual_Idle"
const HANDS: Array[StringName] = [&"hand_r", &"hand_l"]
## How far a hand may end from where the guard has it, and how far some hand has to travel (m).
const HOME_TOLERANCE: float = 0.01
const MIN_TRAVEL: float = 0.25
## The game's camera is behind the hero: the left dagger only shows with its hand out past the
## shoulder, from the cock to the end of the cut (first and last frame; metres to the left of the
## chest).
const DAGGER_CLIPS: Dictionary[StringName, Vector2] = {
	&"twin_solo/Stab_Quick_Off": Vector2(2.0, 13.0),
	&"twin_solo/Slice_Off": Vector2(0.0, 15.0),
}
const MIN_OUT_OF_THE_CHEST: float = 0.2

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_every_clip_is_there_as_long_as_its_frames() -> void:
	for clip in LAST_FRAME_BY_CLIP:
		assert_true(_poser.has_clip("melee/%s" % clip), "%s is in melee.glb" % clip)
		assert_almost_eq(
			_poser.length_of("melee/%s" % clip),
			LAST_FRAME_BY_CLIP[clip] / FRAMES_PER_SECOND,
			0.01,
			"%s" % clip
		)


func test_every_blow_swings_and_comes_home_to_the_guard() -> void:
	for clip: StringName in LAST_FRAME_BY_CLIP.keys().slice(1):
		var path: StringName = "melee/%s" % clip
		var home: Array = _hands_at(GUARD, 0.0)
		var ending: Array = _hands_at(path, _poser.length_of(path))
		var travels: Array = HANDS.map(_travel_of.bind(path))

		assert_almost_eq(ending[0], home[0], Vector3.ONE * HOME_TOLERANCE, "%s, right" % clip)
		assert_almost_eq(ending[1], home[1], Vector3.ONE * HOME_TOLERANCE, "%s, left" % clip)
		assert_gt(travels.max(), MIN_TRAVEL, "%s swings an arm" % clip)


func test_the_left_dagger_stays_out_of_the_heros_back() -> void:
	for clip in DAGGER_CLIPS:
		var span: Vector2 = DAGGER_CLIPS[clip] / FRAMES_PER_SECOND
		var moments: Array[float] = _poser.moments_of(clip)

		for moment in moments.filter(_is_within.bind(span)):
			_poser.pose(clip, moment)
			assert_gt(_left_of_the_chest(), MIN_OUT_OF_THE_CHEST, "%s at %.2f s" % [clip, moment])


func _is_within(moment: float, span: Vector2) -> bool:
	return moment >= span.x and moment <= span.y


func _left_of_the_chest() -> float:
	return _poser.bone_origin(&"hand_l").x - _poser.bone_origin(&"spine_03").x


func _hands_at(clip: StringName, seconds: float) -> Array:
	_poser.pose(clip, seconds)

	return HANDS.map(_poser.bone_origin)


## The furthest a hand gets from where it starts the clip.
func _travel_of(hand: StringName, clip: StringName) -> float:
	var places: Array = _poser.moments_of(clip).map(_place_at.bind(hand, clip))

	return places.map(places[0].distance_to).max()


func _place_at(seconds: float, hand: StringName, clip: StringName) -> Vector3:
	_poser.pose(clip, seconds)

	return _poser.bone_origin(hand)
