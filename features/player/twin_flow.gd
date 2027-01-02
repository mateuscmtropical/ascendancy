class_name TwinFlow
extends RefCounted
## The blows of two weapons of a kind struck together (UnarmedFighter.Attack.TWIN), after the power
## stance of Elden Ring studied frame by frame (the way of moving only): both weapons go in every
## blow, and a blow goes on with what is left of the swing of the one before it, turned into its own
## wind-up, so there is no stop between them; the heavy one goes on with the wind-up of the light
## one that the same press began. Before, he stood and crossed both arms before the chest and back
## (the owner, 2027-01-01: "o combo atual não está legal"). Each kind of weapon has its own. Written
## by tools_src/twin_flow.py out of the tables of tools_src/twin_blows.py; poses and numbers of
## Claude. As in SwordFlow, only what the body shows: times, reach and damage are the blow's. Who
## shows a blow asks FlowClips.

const PREFIX: String = "twin_flow/"
## Of each kind: its combo, and what it does held, at a sprint and out of a dodge.
const CLIPS_BY_MOVESET: Dictionary[FighterMoves.Moveset, Dictionary] = {
	FighterMoves.Moveset.CUT:
	{
		FighterMoves.Move.TWIN_CROSS: "Fall",
		FighterMoves.Move.TWIN_RETURN: "Part",
		FighterMoves.Move.TWIN_SWEEP: "Scythe",
		FighterMoves.Move.TWIN_WHEEL: "Wheel",
		FighterMoves.Move.TWIN_HEAVY_CUT: "Heavy_Cut",
		FighterMoves.Move.TWIN_RUNNING_CUT: "Run_Cut",
		FighterMoves.Move.TWIN_ROLL_CUT: "Roll_Cut",
	},
	FighterMoves.Moveset.THRUST:
	{
		FighterMoves.Move.TWIN_THRUST: "Spit",
		FighterMoves.Move.TWIN_JAB: "Fangs",
		FighterMoves.Move.TWIN_LUNGE: "Drive",
		FighterMoves.Move.TWIN_HEAVY_THRUST: "Heavy_Spear",
		FighterMoves.Move.TWIN_RUNNING_THRUST: "Run_Spear",
		FighterMoves.Move.TWIN_ROLL_THRUST: "Roll_Spear",
	},
	FighterMoves.Moveset.SMASH:
	{
		FighterMoves.Move.TWIN_SMASH: "Hew",
		FighterMoves.Move.TWIN_SMASH_SWEEP: "Hack",
		FighterMoves.Move.TWIN_SMASH_RETURN: "Drop",
		FighterMoves.Move.TWIN_QUAKE: "Quake",
		FighterMoves.Move.TWIN_HEAVY_SMASH: "Heavy_Axe",
		FighterMoves.Move.TWIN_RUNNING_CUT: "Run_Axe",
		FighterMoves.Move.TWIN_ROLL_CUT: "Roll_Axe",
	},
	FighterMoves.Moveset.STAB:
	{
		FighterMoves.Move.TWIN_SCISSOR: "Lash",
		FighterMoves.Move.TWIN_OPEN: "Rise",
		FighterMoves.Move.TWIN_FLAT: "Flat",
		FighterMoves.Move.TWIN_REEL: "Reel",
		FighterMoves.Move.TWIN_HEAVY_THRUST: "Heavy_Stab",
		FighterMoves.Move.TWIN_RUNNING_THRUST: "Run_Stab",
		FighterMoves.Move.TWIN_ROLL_THRUST: "Roll_Stab",
	},
	FighterMoves.Moveset.CLUB:
	{
		FighterMoves.Move.TWIN_FELL: "Fell",
		FighterMoves.Move.TWIN_HEAVE: "Heave",
		FighterMoves.Move.TWIN_MILL: "Mill",
		FighterMoves.Move.TWIN_HEAVY_SMASH: "Heavy_Club",
		FighterMoves.Move.TWIN_RUNNING_CUT: "Run_Club",
		FighterMoves.Move.TWIN_ROLL_CUT: "Roll_Club",
	},
}
## The swords worn on the back are twice as long and have their own: no other kind is worn there.
const LONG_END: String = "_Long"
## The first blow of each combo starts in the guard; with this at the end of its name, where the
## last one leaves him (FlowClips.Entry).
const LINK_END: String = "_On"
const FIRST_BLOWS: Array[String] = ["Fall", "Spit", "Hew", "Lash", "Fell"]
## The others start in the swing of the one before them; with this, asked late, in the guard.
const ANEW_END: String = "_Anew"
const NEXT_BLOWS: Array[String] = [
	"Part",
	"Scythe",
	"Wheel",
	"Fangs",
	"Drive",
	"Hack",
	"Drop",
	"Quake",
	"Rise",
	"Flat",
	"Reel",
	"Heave",
	"Mill",
]
## The last blow of each combo: when its end is held (s of the clip; FINISHES of the script) and the
## clip that goes on from there to the guard (ComboFinish): both blades crossed before his face and
## thrown out low, both butts on the ground, both heads dropped on his shoulders.
const FINISHES: Dictionary[String, Array] = {
	"Wheel": [22.0 / 30.0, "Finish_Wheel"],
	"Drive": [17.0 / 30.0, "Finish_Drive"],
	"Quake": [22.0 / 30.0, "Finish_Quake"],
	"Reel": [17.0 / 30.0, "Finish_Reel"],
	"Mill": [21.0 / 30.0, "Finish_Mill"],
}
## How long (s) before each blow lands the right blade is on its way, and the left one: the ribbon
## of each starts there. In some of them one comes down after the other.
const LEADS: Dictionary[String, Array] = {
	"Fall": [0.05, 0.05],
	"Part": [0.05, 0.05],
	"Scythe": [0.07, 0.05],
	"Wheel": [0.05, 0.05],
	"Heavy_Cut": [0.07, 0.05],
	"Run_Cut": [0.08, 0.08],
	"Roll_Cut": [0.07, 0.07],
	"Lash": [0.05, 0.17],
	"Rise": [0.17, 0.05],
	"Flat": [0.05, 0.17],
	"Reel": [0.05, 0.17],
	"Heavy_Stab": [0.13, 0.12],
	"Run_Stab": [0.07, 0.07],
	"Roll_Stab": [0.2, 0.1],
	"Spit": [0.1, 0.1],
	"Fangs": [0.18, 0.1],
	"Drive": [0.1, 0.1],
	"Heavy_Spear": [0.07, 0.13],
	"Run_Spear": [0.12, 0.1],
	"Roll_Spear": [0.15, 0.13],
	"Hew": [0.23, 0.05],
	"Hack": [0.05, 0.22],
	"Drop": [0.08, 0.07],
	"Quake": [0.08, 0.08],
	"Heavy_Axe": [0.05, 0.05],
	"Run_Axe": [0.08, 0.07],
	"Roll_Axe": [0.08, 0.08],
	"Fell": [0.07, 0.07],
	"Heave": [0.07, 0.07],
	"Mill": [0.07, 0.07],
	"Heavy_Club": [0.05, 0.05],
	"Run_Club": [0.08, 0.07],
	"Roll_Club": [0.08, 0.08],
}
const HANDS: Array[ItemCatalog.Slot] = [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND]
## He steps with both feet (0 left, 1 right) before a blow lands, for LungeSteps, but in these: out
## of a dodge he is already low over one of them.
const STEPS: Array = [0, 1]
const ONE_STEP: Dictionary[String, Array] = {
	"Roll_Cut": [1],
	"Roll_Stab": [0],
	"Roll_Spear": [0],
	"Roll_Axe": [0],
	"Roll_Club": [0],
}
## The body goes round by itself in these: nobody spins it again (BlowFlourish).
const TURNING: Array[String] = ["Wheel", "Reel"]
## The part of the lean of each cut in a row (StrikeShape) that these take, by whether the blades
## are long ones: with one out to each side, any lean takes a point to the ground.
const LEAN: Dictionary[bool, float] = {false: 0.3, true: 0.2}


## The clips of two weapons of that kind, by move. is_long: a sword of the back is one of them.
static func move_clips(
	moveset: FighterMoves.Moveset, is_long: bool = false
) -> Dictionary[FighterMoves.Move, StringName]:
	var clips: Dictionary[FighterMoves.Move, StringName] = {}
	var end: String = LONG_END if is_long and moveset == FighterMoves.Moveset.CUT else ""

	for move: FighterMoves.Move in CLIPS_BY_MOVESET[moveset]:
		clips[move] = StringName(PREFIX + CLIPS_BY_MOVESET[moveset][move] + end)

	return clips


## The clip of a first blow that goes on from the combo before it; of any other, itself.
static func linked(clip: StringName) -> StringName:
	return _with_end(blow_of(clip) + LINK_END, clip) if blow_of(clip) in FIRST_BLOWS else clip


## The clip of a blow inside a combo that finds him back in the guard; of any other, itself.
static func anew(clip: StringName) -> StringName:
	return _with_end(blow_of(clip) + ANEW_END, clip) if blow_of(clip) in NEXT_BLOWS else clip


## The clip of a blow is one of these.
static func has(clip: StringName) -> bool:
	return clip.begins_with(PREFIX)


## When the end of that blow is held and the clip that follows it; empty for any other clip.
static func finish_of(clip: StringName) -> Array:
	var finish: Array = FINISHES.get(blow_of(clip), [])

	return [] if finish.is_empty() else [finish[0], _with_end(finish[1], clip)]


## How long before the strike the first ribbon of that blow starts (s).
static func lead_of(clip: StringName) -> float:
	return LEADS[blow_of(clip)].max()


## And how long after it that of the weapon in that hand.
static func lag_of(clip: StringName, hand: ItemCatalog.Slot) -> float:
	return lead_of(clip) - LEADS[blow_of(clip)][HANDS.find(hand)]


## The feet that blow lifts by itself.
static func steps_of(clip: StringName) -> Array:
	return ONE_STEP.get(blow_of(clip), STEPS)


static func turns_by_itself(clip: StringName) -> bool:
	return blow_of(clip) in TURNING


static func lean_of(clip: StringName) -> float:
	return LEAN[clip.ends_with(LONG_END)]


## The clips of that blow for each place where it may find him, itself the first.
static func ways_into(clip: StringName) -> Array[StringName]:
	var ways: Array[StringName] = [clip]

	for other: StringName in [linked(clip), anew(clip)]:
		if not ways.has(other):
			ways.append(other)

	return ways


## The name of the blow without the ends that say how it starts and how long the blades are; empty
## for any other clip.
static func blow_of(clip: StringName) -> String:
	if not has(clip):
		return ""

	var blow: String = String(clip).trim_prefix(PREFIX).trim_suffix(LONG_END)

	return blow.trim_suffix(LINK_END).trim_suffix(ANEW_END)


## Every clip two weapons can ask for here (the tests look for them in the library).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = []

	for moveset in CLIPS_BY_MOVESET:
		for is_long: bool in [false, true]:
			for clip: StringName in move_clips(moveset, is_long).values():
				for part: StringName in ways_into(clip) + finish_of(clip).slice(1):
					if not clips.has(part):
						clips.append(part)

	return clips


static func _with_end(blow: String, clip: StringName) -> StringName:
	return StringName(PREFIX + blow + (LONG_END if clip.ends_with(LONG_END) else ""))
