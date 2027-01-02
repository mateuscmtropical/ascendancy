class_name SwordFlow
extends RefCounted
## The three combos of the one-handed sword (FighterMoves.CUT_ROUTES), the one with both hands on
## the hilt (GREAT_CHAIN_BY_MOVESET), and the cuts of both on the run, out of a dodge and held, on
## clips that move as hand animators do: the hips lead and the chest follows, he sinks into a wide
## lunge, the free arm goes against the blade and the end of each cut is held. Written by
## tools_src/sword_flow.py out of the CC0 sword clips of Quaternius. Only what the body shows:
## times, reach and damage are the blow's.
## The other weapons and the creatures that strike with the same moves keep their own clips.

const PREFIX: String = "flow/"
const CLIP_BY_MOVE: Dictionary[FighterMoves.Move, String] = {
	FighterMoves.Move.SLASH_DIAGONAL: "Slash_Diagonal",
	FighterMoves.Move.SLASH_HORIZONTAL: "Slash_Horizontal",
	FighterMoves.Move.SLASH_RISING: "Slash_Rising",
	FighterMoves.Move.SLASH_CHOP_HIGH: "Chop_High",
	FighterMoves.Move.BACKHAND_FALL: "Backhand_Fall",
	FighterMoves.Move.LOW_SWEEP: "Low_Sweep",
	FighterMoves.Move.TURNING_CUT: "Turning_Cut",
	FighterMoves.Move.DRIVING_THRUST: "Driving_Thrust",
	FighterMoves.Move.SNAP_DOWN: "Snap_Down",
	FighterMoves.Move.SNAP_UP: "Snap_Up",
	FighterMoves.Move.ROUND_CUT: "Round_Cut",
	FighterMoves.Move.FALLING_BACKHAND: "Falling_Backhand",
	FighterMoves.Move.SLASH_RUNNING: "Run_Slash",
	FighterMoves.Move.SLASH_ROLL: "Roll_Slash",
	FighterMoves.Move.SLASH_HEAVY: "Heavy_Slash",
}
## With both hands on the hilt.
const GREAT_CLIP_BY_MOVE: Dictionary[FighterMoves.Move, String] = {
	FighterMoves.Move.GREAT_DIAGONAL: "Great_Diagonal",
	FighterMoves.Move.GREAT_HORIZONTAL: "Great_Horizontal",
	FighterMoves.Move.GREAT_RISING: "Great_Rising",
	FighterMoves.Move.GREAT_CHOP_HIGH: "Great_Chop_High",
	FighterMoves.Move.GREAT_RUNNING: "Great_Run_Slash",
	FighterMoves.Move.GREAT_ROLL: "Great_Roll_Slash",
	FighterMoves.Move.GREAT_HEAVY: "Great_Heavy",
}
const END_BY_HOLD: Dictionary[WeaponPoses.Hold, String] = {
	WeaponPoses.Hold.SHIELD: "",
	WeaponPoses.Hold.FREE: "_Free",
	WeaponPoses.Hold.DUAL: "_Dual",
	WeaponPoses.Hold.TWO_HAND: "",
}
## The swords worn on the back are twice as long: the wrist keeps their point off the ground. In
## both hands they have a way of their own (GreatFlow).
const LONG_END: String = "_Long"
## The first cut of each combo starts in the guard; this is at the end of the name of the one that
## goes on from the held end of the combo before it (FlowClips.Entry).
const LINK_END: String = "_On"
const FIRST_CUTS: Array[FighterMoves.Move] = [
	FighterMoves.Move.SLASH_DIAGONAL,
	FighterMoves.Move.BACKHAND_FALL,
	FighterMoves.Move.SNAP_DOWN,
	FighterMoves.Move.GREAT_DIAGONAL,
]
## The last cut of each combo: when its end is held (s of the clip; FINISHES of the script that
## writes them) and the clip that goes on from there to the guard (ComboFinish).
const FINISHES: Dictionary[String, Array] = {
	"Chop_High": [15.0 / 30.0, "Finish_Chop"],
	"Driving_Thrust": [15.0 / 30.0, "Finish_Thrust"],
	"Falling_Backhand": [17.0 / 30.0, "Finish_Backhand"],
	"Great_Chop_High": [19.0 / 30.0, "Finish_Great"],
}
## The blade is on its way this long (s) before each cut lands: the ribbon starts there, and not in
## the end of the wind-up, where the point turns back and folded it (the script prints them).
const LEADS: Dictionary[String, float] = {
	"Slash_Diagonal": 0.08,
	"Slash_Horizontal": 0.09,
	"Slash_Rising": 0.08,
	"Chop_High": 0.06,
	"Backhand_Fall": 0.09,
	"Low_Sweep": 0.13,
	"Turning_Cut": 0.09,
	"Driving_Thrust": 0.13,
	"Snap_Down": 0.09,
	"Snap_Up": 0.07,
	"Round_Cut": 0.13,
	"Falling_Backhand": 0.11,
	"Run_Slash": 0.1,
	"Roll_Slash": 0.08,
	"Heavy_Slash": 0.08,
	"Great_Diagonal": 0.08,
	"Great_Horizontal": 0.09,
	"Great_Rising": 0.09,
	"Great_Chop_High": 0.05,
	"Great_Run_Slash": 0.08,
	"Great_Roll_Slash": 0.1,
	"Great_Heavy": 0.05,
}
## The feet (0 left, 1 right) that leave the ground in the clip of each cut before it lands (STEPS
## of the script); the other cuts stand on both, and what the body lunges is for LungeSteps.
const STEPS: Dictionary[String, Array] = {
	"Slash_Diagonal": [0, 1],
	"Slash_Diagonal_On": [0, 1],
	"Chop_High": [1],
	"Backhand_Fall": [0, 1],
	"Backhand_Fall_On": [0],
	"Turning_Cut": [0, 1],
	"Driving_Thrust": [0, 1],
	"Snap_Down": [0, 1],
	"Snap_Up": [0, 1],
	"Round_Cut": [1],
	"Falling_Backhand": [0, 1],
	"Run_Slash": [0, 1],
	"Heavy_Slash": [0, 1],
	"Great_Diagonal": [0, 1],
	"Great_Diagonal_On": [0, 1],
	"Great_Horizontal": [0, 1],
	"Great_Rising": [0, 1],
	"Great_Chop_High": [0, 1],
	"Great_Run_Slash": [0, 1],
	"Great_Heavy": [0, 1],
}
## The body goes round by itself in this cut: nobody spins it again (BlowFlourish).
const TURNING: String = "Turning_Cut"
## The part of the lean of each cut in a row (StrikeShape) that these take, by whether the blade is
## a long one: he is so low in them that all of it put the point in the ground.
const LEAN: Dictionary[bool, float] = {false: 0.6, true: 0.4}


## The clips of the cuts with that weapon, by move; none when it does not cut as a sword (an axe has
## two of these cuts in its own combo, and all but the held one outside it).
static func move_clips(
	hold: WeaponPoses.Hold, weapon_name: String, moveset: FighterMoves.Moveset
) -> Dictionary[FighterMoves.Move, StringName]:
	var clips: Dictionary[FighterMoves.Move, StringName] = {}
	var is_sword: bool = weapon_name != "" and moveset == FighterMoves.Moveset.CUT
	var end: String

	if not is_sword or not END_BY_HOLD.has(hold) or GreatFlow.takes(hold, weapon_name):
		return clips

	end = END_BY_HOLD[hold]
	end += LONG_END if WeaponMounts.BACK_WEAPONS.has(weapon_name) else ""

	for move in cuts_of(hold):
		clips[move] = StringName(PREFIX + cuts_of(hold)[move] + end)

	return clips


## The clip of a first cut that goes on from the combo before it; of any other, itself.
static func linked(clip: StringName) -> StringName:
	var cut: String = _cut_of(clip)

	for move in FIRST_CUTS:
		if cut != "" and cut in [CLIP_BY_MOVE.get(move), GREAT_CLIP_BY_MOVE.get(move)]:
			return StringName(String(clip).insert((PREFIX + cut).length(), LINK_END))

	return clip


## The name of each cut in that hold, by move, without the end that says hold and length.
static func cuts_of(hold: WeaponPoses.Hold) -> Dictionary[FighterMoves.Move, String]:
	return GREAT_CLIP_BY_MOVE if hold == WeaponPoses.Hold.TWO_HAND else CLIP_BY_MOVE


## The clip of a blow is one of these.
static func has(blow: StringName) -> bool:
	return blow.begins_with(PREFIX)


## When the end of that blow is held and the clip that follows it; empty for any other clip.
static func finish_of(blow: StringName) -> Array:
	var cut: String = _cut_of(blow)
	var end: String = String(blow).trim_prefix(PREFIX + cut)

	if not FINISHES.has(cut):
		return []

	return [FINISHES[cut][0], StringName(PREFIX + FINISHES[cut][1] + end)]


## How long before the strike the ribbon of that blow starts (s).
static func lead_of(blow: StringName) -> float:
	return LEADS.get(_cut_of(blow), BladeTrail.LEAD_SECONDS)


## The feet that blow lifts by itself.
static func steps_of(blow: StringName) -> Array:
	var cut: String = _cut_of(blow)
	var is_link: bool = cut != "" and blow.begins_with(PREFIX + cut + LINK_END)

	return STEPS.get(cut + LINK_END if is_link else cut, [])


static func turns_by_itself(blow: StringName) -> bool:
	return blow.begins_with(PREFIX + TURNING)


static func lean_of(blow: StringName) -> float:
	return LEAN[blow.ends_with(LONG_END)]


## The name of the cut without the end that says hold and length; empty for any other clip.
static func _cut_of(blow: StringName) -> String:
	if has(blow):
		for cut: String in CLIP_BY_MOVE.values() + GREAT_CLIP_BY_MOVE.values():
			if blow.begins_with(PREFIX + cut):
				return cut

	return ""


## Every clip a sword can ask for here (the tests look for them in the library).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = []

	for hold in END_BY_HOLD:
		for length: String in [""] if hold == WeaponPoses.Hold.TWO_HAND else ["", LONG_END]:
			for move in cuts_of(hold):
				var cut: String = PREFIX + cuts_of(hold)[move]
				var end: String = END_BY_HOLD[hold] + length

				clips.append(StringName(cut + end))

				if move in FIRST_CUTS:
					clips.append(StringName(cut + LINK_END + end))

	for clip: StringName in clips.duplicate():
		if not finish_of(clip).is_empty():
			clips.append(finish_of(clip)[1])

	return clips
