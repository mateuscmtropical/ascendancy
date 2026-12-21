extends GutTest
## A thrust goes at the target. The long one of the spear leaned the trunk 36 degrees into it and
## the blade went down with it: it struck pointing 28 degrees at the ground, the hand by the belly
## (P45, the owner on 21/12: the attacks of our weapons are strange).

const THRUSTS: Array[FighterMoves.Move] = [
	FighterMoves.Move.THRUST,
	FighterMoves.Move.STAB_QUICK,
	FighterMoves.Move.THRUST_LONG,
	FighterMoves.Move.THRUST_HEAVY,
	FighterMoves.Move.GREAT_THRUST,
	FighterMoves.Move.GREAT_STAB,
	FighterMoves.Move.GREAT_THRUST_LONG,
	FighterMoves.Move.GREAT_THRUST_HEAVY,
]
## Number of Claude: what reads as level from the camera.
const MAX_TILT_DEGREES: float = 12.0


func test_a_thrust_strikes_level(move: FighterMoves.Move = use_parameters(THRUSTS)) -> void:
	var clip: StringName = FighterMoves.ANIMATION_BY_MOVE[move]

	_assert_level(move, clip)
	_assert_level(move, WeaponPoses.MOVE_CLIPS_BY_HOLD[WeaponPoses.Hold.FREE].get(move, clip))


func _assert_level(move: FighterMoves.Move, clip: StringName) -> void:
	var poser: MeleePoser = MeleePoser.new()
	var tilt: float

	add_child_autofree(poser)
	poser.pose(clip, FighterMoves.STRIKE_SECONDS_BY_MOVE[move])
	tilt = rad_to_deg(asin(poser.blade_direction().normalized().y))
	gut.p("%s tilts %.1f degrees" % [clip, tilt])

	assert_between(tilt, -MAX_TILT_DEGREES, MAX_TILT_DEGREES)
