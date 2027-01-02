class_name GreatFlow
extends RefCounted
## The blows of a great sword (WeaponMounts.BACK_WEAPONS) in both hands, after the warrior of the
## video the owner sent, studied frame by frame (the way of moving only): the blade never stops
## between two blows nor comes back before his face; what is left of a swing carries it behind him
## and is the wind-up of the next one. Down across him, once round with it, ripped up off the
## ground, and a leap that lays it flat on the floor. Written by tools_src/great_flow.py out of the
## tables of tools_src/great_blows.py; poses and numbers of Claude. As in SwordFlow, only what the
## body shows: times, reach and damage are the blow's. Who shows a blow asks FlowClips.

const PREFIX: String = "great_flow/"
const CLIP_BY_MOVE: Dictionary[FighterMoves.Move, String] = {
	FighterMoves.Move.GREAT_DIAGONAL: "Great_Diagonal",
	FighterMoves.Move.GREAT_HORIZONTAL: "Great_Horizontal",
	FighterMoves.Move.GREAT_RISING: "Great_Rising",
	FighterMoves.Move.GREAT_CHOP_HIGH: "Great_Chop_High",
	FighterMoves.Move.GREAT_HEAVY: "Great_Heavy",
	FighterMoves.Move.GREAT_RUNNING: "Great_Run_Slash",
	FighterMoves.Move.GREAT_ROLL: "Great_Roll_Slash",
}
## The first blow starts in the guard; with this at the end of its name, where the last one leaves
## him. The others start in the swing of the one before; with ANEW_END, in the guard
## (FlowClips.Entry).
const LINK_END: String = "_On"
const FIRST_BLOW: String = "Great_Diagonal"
const ANEW_END: String = "_Anew"
const NEXT_BLOWS: Array[String] = ["Great_Horizontal", "Great_Rising", "Great_Chop_High"]
## The last blow: when its end is held (s of the clip; FINISHES of the script) and the clip that
## goes on from there to the guard (ComboFinish): the blade scrapes off the floor and up behind him.
const LAST_BLOW: String = "Great_Chop_High"
const HELD_SECONDS: float = 21.0 / 30.0
const FINISH: StringName = &"great_flow/Finish_Great_Chop_High"
## How long (s) before each blow lands the blade is on its way: the ribbon starts there.
const LEADS: Dictionary[String, float] = {
	"Great_Diagonal": 0.11,
	"Great_Horizontal": 0.12,
	"Great_Rising": 0.1,
	"Great_Chop_High": 0.1,
	"Great_Heavy": 0.1,
	"Great_Run_Slash": 0.08,
	"Great_Roll_Slash": 0.11,
}
## He steps with both feet (0 left, 1 right) before a blow lands, for LungeSteps, but out of a
## dodge, already low over one of them.
const STEPS: Array = [0, 1]
const WITHOUT_A_STEP: String = "Great_Roll_Slash"
## The body goes round by itself in this one: nobody spins it again (BlowFlourish).
const TURNING: String = "Great_Horizontal"
## The part of the lean of each cut in a row (StrikeShape) that these take: he is so low and the
## blade so long that more of it puts the point in the ground.
const LEAN: float = 0.2


## The clips of the blows with that weapon, by move; none when it is not one of these.
static func move_clips(
	hold: WeaponPoses.Hold, weapon_name: String
) -> Dictionary[FighterMoves.Move, StringName]:
	var clips: Dictionary[FighterMoves.Move, StringName] = {}

	if takes(hold, weapon_name):
		for move in CLIP_BY_MOVE:
			clips[move] = StringName(PREFIX + CLIP_BY_MOVE[move])

	return clips


static func takes(hold: WeaponPoses.Hold, weapon_name: String) -> bool:
	return hold == WeaponPoses.Hold.TWO_HAND and WeaponMounts.BACK_WEAPONS.has(weapon_name)


## The clip of a blow is one of these.
static func has(clip: StringName) -> bool:
	return clip.begins_with(PREFIX)


## The clip of the first blow that goes on from the combo before it; of any other, itself.
static func linked(clip: StringName) -> StringName:
	return StringName(PREFIX + FIRST_BLOW + LINK_END) if blow_of(clip) == FIRST_BLOW else clip


## The clip of a blow inside the combo that finds him back in the guard; of any other, itself.
static func anew(clip: StringName) -> StringName:
	var blow: String = blow_of(clip)

	return StringName(PREFIX + blow + ANEW_END) if blow in NEXT_BLOWS else clip


## When the end of that blow is held and the clip that follows it; empty for any other clip.
static func finish_of(clip: StringName) -> Array:
	return [HELD_SECONDS, FINISH] if blow_of(clip) == LAST_BLOW else []


static func lead_of(clip: StringName) -> float:
	return LEADS[blow_of(clip)]


## The feet that blow lifts by itself.
static func steps_of(clip: StringName) -> Array:
	return [] if blow_of(clip) == WITHOUT_A_STEP else STEPS


static func turns_by_itself(clip: StringName) -> bool:
	return blow_of(clip) == TURNING


static func lean_of(_clip: StringName) -> float:
	return LEAN


## The name of the blow without the end that says how it starts; empty for any other clip.
static func blow_of(clip: StringName) -> String:
	if not has(clip):
		return ""

	return String(clip).trim_prefix(PREFIX).trim_suffix(LINK_END).trim_suffix(ANEW_END)


## Every clip a blow can ask for here (the tests look for them in the library).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = [FINISH]

	for blow: String in CLIP_BY_MOVE.values():
		var clip: StringName = StringName(PREFIX + blow)

		for way: StringName in [clip, linked(clip), anew(clip)]:
			if not clips.has(way):
				clips.append(way)

	return clips
