class_name LeapChop
extends RefCounted
## The clip of the blow out of a jump for what he holds (tools_src/leap_chop.py), after the jumping
## attacks of Elden Ring and the leap of Dark Souls 3, the way of moving only. "O pulo durante o
## ataque está muito ruim também, não tem preparação, antecipação, nem depois do pulo" (owner,
## 2027-01-02): he gathers in the air with the blade behind his head, falls on it, ends in a deep
## crouch with it in the ground and comes up through his legs. PlungeLegs tells it how he falls.

const PREFIX: String = "leap_chop/"
const CLIP_BY_HOLD: Dictionary[WeaponPoses.Hold, StringName] = {
	WeaponPoses.Hold.SHIELD: &"leap_chop/Leap",
	WeaponPoses.Hold.FREE: &"leap_chop/Leap_Free",
	WeaponPoses.Hold.TWO_HAND: &"leap_chop/Leap_2H",
	WeaponPoses.Hold.DUAL: &"leap_chop/Leap_Dual",
}
## With one of those worn on the back: its point is on the ground at the same height of the hands.
const LONG_BY_HOLD: Dictionary[WeaponPoses.Hold, StringName] = {
	WeaponPoses.Hold.SHIELD: &"leap_chop/Leap_Long",
	WeaponPoses.Hold.FREE: &"leap_chop/Leap_Long_Free",
	WeaponPoses.Hold.TWO_HAND: &"leap_chop/Leap_Great",
	WeaponPoses.Hold.DUAL: &"leap_chop/Leap_Dual_Long",
}
## An axe or a mace in both hands goes back to where it is carried.
const HEAVY: StringName = &"leap_chop/Leap_Heavy_2H"


static func move_clips(
	hold: WeaponPoses.Hold, weapon_name: String
) -> Dictionary[FighterMoves.Move, StringName]:
	var by_hold: Dictionary[WeaponPoses.Hold, StringName] = CLIP_BY_HOLD
	var clips: Dictionary[FighterMoves.Move, StringName] = {}

	if WeaponMounts.BACK_WEAPONS.has(weapon_name):
		by_hold = LONG_BY_HOLD

	if by_hold.has(hold):
		clips[FighterMoves.Move.SLASH_PLUNGE] = by_hold[hold]

	if hold == WeaponPoses.Hold.TWO_HAND and WeaponStyles.STYLE_BY_WEAPON.has(weapon_name):
		clips[FighterMoves.Move.SLASH_PLUNGE] = HEAVY

	return clips


static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = [HEAVY]

	clips.append_array(CLIP_BY_HOLD.values())
	clips.append_array(LONG_BY_HOLD.values())

	return clips
