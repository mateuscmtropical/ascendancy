class_name TwinPoses
extends RefCounted
## The body with a weapon in each hand (Hold.DUAL), after a man with a blade in each (Cal Kestis, in
## Star Wars Jedi: Survivor) and the knight of Elden Ring in its power stance, the way of moving
## only: the arms hang open and both blades go ahead and down, standing or on the move. The steps he
## had were the buckler's, the left fist at the chest and both blades up beside his face (the owner,
## 2027-01-01: "olha esse jeito de andar com 2 espadas que ridículo"). The clips are those of
## twin.glb (tools_src/dual_steps.py); WeaponPoses, MoveShift and PlayerDodge ask here.

const LIBRARY: String = "twin/"
## The ground (m) his feet cover in a cycle of the walk (WALK.metres in tools_src/dual_steps.py):
## longer steps than with one weapon.
const WALK_GROUND: float = 1.6
## The ending of the clips for who has a spear in a hand: it goes level at his side.
const SPEARS: String = "_Spears"
const STANCE_CLIPS: Dictionary[StringName, StringName] = {
	&"combat/Fight_Idle": &"twin/Guard",
	&"ual1/Idle": &"twin/Rest",
	&"ual1/Walk": &"twin/Walk_Dual",
	&"ual1/Jog_Fwd": &"twin/Run_Dual",
	&"ual1/Sprint": &"twin/Sprint_Dual",
}
## Round a locked enemy both points stay at him. Two spears already are.
const FACING_CLIPS: Dictionary[StringName, StringName] = {
	&"ual1/Walk": &"twin/Walk_Dual_Facing",
	&"ual1/Jog_Fwd": &"twin/Run_Dual_Facing",
}
const DASH: StringName = &"dash/Dash_Dual"
const HIT: StringName = &"twin/Hit"
## Both hands cross to the opposite hips and come out together. They take the hilts and leave them
## when a hand alone does (WeaponPoses.DRAW_GRAB_SECONDS and SHEATHE_GRAB_SECONDS).
const DRAW: StringName = &"twin/Draw"
const SHEATHE: StringName = &"twin/Sheathe"


## What ends the names of the clips of these weapons: the right one's way of striking and the
## left one's.
static func ending(right: FighterMoves.Moveset, left: FighterMoves.Moveset) -> String:
	return SPEARS if FighterMoves.Moveset.THRUST in [right, left] else ""


static func stance_clip(
	animation: StringName, weapons: String = "", faces_foe: bool = false
) -> StringName:
	if faces_foe and weapons == "" and FACING_CLIPS.has(animation):
		return FACING_CLIPS[animation]

	if not STANCE_CLIPS.has(animation):
		return animation

	return StringName(STANCE_CLIPS[animation] + weapons)


## Every clip named here (for the tests to look for them).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = [DASH, StringName(DASH + SPEARS), HIT, DRAW, SHEATHE]

	clips.append_array(FACING_CLIPS.values())

	for clip: StringName in STANCE_CLIPS.values():
		clips.append_array([clip, StringName(clip + SPEARS)])

	return clips
