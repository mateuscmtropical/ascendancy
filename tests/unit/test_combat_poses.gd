extends GutTest
## The poses fixed on 2026-12-20 against Elden Ring's, measured on the skeleton (MeleePoser): the
## shield struck (A09), the way up from the last cut (A02, A03), the dive of the roll (A17) and the
## landing of the plunge (A18). Every limit is Claude's number, between the old pose and the new.

const CHEST: StringName = &"spine_03"
const HIPS: StringName = &"pelvis"
const NECK: StringName = &"neck_01"
## The arm driven back on the shield: frame 4 of the clip.
const STRUCK_SECONDS: float = 4.0 / 30.0
const STRUCK_MIN_METERS: float = 0.12
const STRUCK_LEAN_DEGREES: float = 10.0
## The cuts that end a combo: [move, guard].
const LAST_CUTS: Dictionary[StringName, Array] = {
	&"melee/Chop": [FighterMoves.Move.SLASH_CHOP, &"melee/Sword_Idle"],
	&"melee/Great_Chop": [FighterMoves.Move.GREAT_CHOP, &"melee/Sword_Idle_2H"],
}
const LAST_CUT_MAX_SUNK: float = 0.08
const ROLL_CLIPS: Array[StringName] = [
	&"melee/Roll_Armed", &"melee/Roll_Armed_Free", &"melee/Roll_Armed_2H"
]
const DIVE_KNEE_MAX_DEGREES: float = 150.0
## Cut on foot and plunge of each grip.
const PLUNGE_BY_CUT: Dictionary[StringName, StringName] = {
	&"melee/Chop": &"melee/Jump_Chop",
	&"melee/Chop_Free": &"melee/Jump_Chop_Free",
	&"melee/Great_Chop": &"melee/Jump_Chop_2H",
}
const PLUNGE_MIN_DEEPER: float = 0.08

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_a_blow_held_on_the_shield_drives_the_arm_and_the_trunk_back(
	clip: StringName = use_parameters(ShieldPoses.HIT_BY_TWO_HAND.values())
) -> void:
	var guard_hand: Vector3
	var guard_lean: float

	_poser.pose(clip, PlayerCombat.GUARD_HIT_FROM_SECONDS)
	guard_hand = _poser.bone_origin(WeaponHands.OFF_BONE)
	guard_lean = _trunk_lean_degrees()
	_poser.pose(clip, STRUCK_SECONDS)

	assert_gt(
		_poser.bone_origin(WeaponHands.OFF_BONE).distance_to(guard_hand), STRUCK_MIN_METERS, clip
	)
	assert_gt(guard_lean - _trunk_lean_degrees(), STRUCK_LEAN_DEGREES, "%s: trunk" % clip)


func test_the_last_cut_of_a_combo_is_back_up_when_the_next_blow_may_start(
	clip: StringName = use_parameters(LAST_CUTS.keys())
) -> void:
	var guard_hips: float

	_poser.pose(LAST_CUTS[clip][1], 0.0)
	guard_hips = _poser.bone_origin(HIPS).y
	_poser.pose(clip, FighterMoves.CHAIN_SECONDS_BY_MOVE[LAST_CUTS[clip][0]])

	assert_lt(guard_hips - _poser.bone_origin(HIPS).y, LAST_CUT_MAX_SUNK, "%s: sunk" % clip)


func test_the_roll_dives_on_bent_knees(clip: StringName = use_parameters(ROLL_CLIPS)) -> void:
	var straightest: float = 0.0

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)

		# head lower than the hips: from the dive until the back is on the ground
		if _poser.bone_origin(NECK).y < _poser.bone_origin(HIPS).y:
			straightest = maxf(straightest, minf(_knee_degrees("l"), _knee_degrees("r")))

	assert_between(straightest, 1.0, DIVE_KNEE_MAX_DEGREES, "%s: bent double on its legs" % clip)


func test_the_plunge_lands_deeper_than_the_cut_on_foot(
	cut: StringName = use_parameters(PLUNGE_BY_CUT.keys())
) -> void:
	assert_gt(_lowest_hips(cut) - _lowest_hips(PLUNGE_BY_CUT[cut]), PLUNGE_MIN_DEEPER, cut)


func _lowest_hips(clip: StringName) -> float:
	var lowest: float = INF

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		lowest = minf(lowest, _poser.bone_origin(HIPS).y)

	return lowest


## 180 with the leg straight.
func _knee_degrees(side: String) -> float:
	var knee: Vector3 = _poser.bone_origin(StringName("calf_" + side))
	var thigh: Vector3 = _poser.bone_origin(StringName("thigh_" + side)) - knee
	var shin: Vector3 = _poser.bone_origin(StringName("foot_" + side)) - knee

	return rad_to_deg(thigh.angle_to(shin))


## How far the trunk leans forward, in degrees; negative back.
func _trunk_lean_degrees() -> float:
	var trunk: Vector3 = _poser.bone_origin(CHEST) - _poser.bone_origin(HIPS)

	return rad_to_deg(atan2(trunk.z, trunk.y))
