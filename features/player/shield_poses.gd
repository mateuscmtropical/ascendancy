class_name ShieldPoses
extends RefCounted
## The clips of the two holds of the buckler without a sword in the fist (melee.glb, written by
## tools_src/shield_holds.py). WeaponPoses and WeaponHands plug these tables into their holds:
## - ONLY: the buckler on the left arm, the right hand a fist. Standing, walking, running and
##   blocking are the sword-and-buckler clips (their right arm already hangs and swings as an
##   empty one would); the fight idle, the four punches and the draw are its own;
## - TWO_HAND: both hands on the buckler, standing, moving, jumping, blocking and bashing.
## tests/unit/test_shield_holds.gd checks every clip named here against melee.glb.

const ONLY_STANCE_CLIPS: Dictionary[StringName, StringName] = {
	&"combat/Fight_Idle": &"melee/Sword_Idle_Shield_Only",
	&"ual1/Idle": &"melee/Idle_Armed",
	&"ual1/Walk": &"melee/Walk_Armed",
	&"ual1/Jog_Fwd": &"melee/Run_Armed",
	&"ual1/Sprint": &"melee/Sprint_Armed",
}
## The punch chain with the right hand alone (UnarmedFighter.clip_by_move): the unarmed chain
## alternates hands, and the left one is behind the buckler. Same times as the unarmed punches.
const ONLY_MOVE_CLIPS: Dictionary[FighterMoves.Move, StringName] = {
	FighterMoves.Move.JAB: &"melee/Punch_Shield_1",
	FighterMoves.Move.CROSS: &"melee/Punch_Shield_2",
	FighterMoves.Move.HOOK: &"melee/Punch_Shield_3",
	FighterMoves.Move.UPPERCUT: &"melee/Punch_Shield_4",
}
## The buckler comes off the back and goes back on: the frames of melee/Draw and melee/Sheathe
## (WeaponPoses.DRAW_GRAB_SECONDS and SHEATHE_GRAB_SECONDS hold), the right arm left hanging.
const ONLY_DRAW: StringName = &"melee/Draw_Shield_Only"
const ONLY_SHEATHE: StringName = &"melee/Sheathe_Shield_Only"
const TWO_HAND_STANCE_CLIPS: Dictionary[StringName, StringName] = {
	&"combat/Fight_Idle": &"melee/Sword_Idle_Shield_2H",
	&"ual1/Idle": &"melee/Idle_Shield_2H",
	&"ual1/Walk": &"melee/Walk_Shield_2H",
	&"ual1/Jog_Fwd": &"melee/Run_Shield_2H",
	&"ual1/Sprint": &"melee/Sprint_Shield_2H",
	&"combat/Jump_Air": &"melee/Jump_Air_Shield_2H",
	&"ual1/Jump_Land": &"melee/Jump_Land_Shield_2H",
}
## Both hands push the buckler out in front of the face; on the move the legs walk and run.
const TWO_HAND_BLOCK: StringName = &"melee/Block_Shield_2H"
const TWO_HAND_BLOCK_CLIP_BY_ANIMATION: Dictionary[StringName, StringName] = {
	&"ual1/Walk": &"melee/Block_Walk_Shield_2H",
	&"ual1/Jog_Fwd": &"melee/Block_Run_Shield_2H",
}
## The block and the blocking step by whether the buckler is in both hands (WeaponHands).
const BLOCK_BY_TWO_HAND: Dictionary = {false: WeaponPoses.BLOCK_ANIMATION, true: TWO_HAND_BLOCK}
## A blow held on it: the buckler is driven back and up, the trunk thrown back, the guard still up.
const HIT_BY_TWO_HAND: Dictionary[bool, StringName] = {
	false: &"melee/Shield_Hit", true: &"melee/Shield_Hit_2H"
}
const BLOCK_STEPS_BY_TWO_HAND: Dictionary = {
	false: WeaponPoses.BLOCK_CLIP_BY_ANIMATION,
	true: TWO_HAND_BLOCK_CLIP_BY_ANIMATION,
}
## The bashes are moves of their own (UnarmedFighter.Attack.BASH), so they need no table here:
## melee/Bash_Shield_1, melee/Bash_Shield_2 and melee/Bash_Shield_Heavy.


static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = [ONLY_DRAW, ONLY_SHEATHE, TWO_HAND_BLOCK]
	var tables: Array[Dictionary] = [
		ONLY_STANCE_CLIPS, ONLY_MOVE_CLIPS, TWO_HAND_STANCE_CLIPS, TWO_HAND_BLOCK_CLIP_BY_ANIMATION
	]

	clips.append_array(HIT_BY_TWO_HAND.values())

	for table in tables:
		clips.append_array(table.values())

	return clips
