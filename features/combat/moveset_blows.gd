class_name MovesetBlows
extends RefCounted
## The one blow each weapon class has outside its combo (FighterMoves.CHAIN_BY_MOVESET), by grip:
## held, out of a roll and at a sprint. A spear and a dagger lunge in all three: the sword cut they
## shared there was part of what made every weapon feel the same (P45).

## How a blow holds the weapons: one hand, both on one hilt, or one in each striking together.
enum Grip { ONE_HAND, TWO_HANDS, TWIN }

# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Moveset = FighterMoves.Moveset
# gdlint: enable=constant-name
const HEAVY: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.SLASH_HEAVY,
	Moveset.THRUST: Move.THRUST_HEAVY,
	Moveset.SMASH: Move.SMASH_HEAVY,
	Moveset.STAB: Move.THRUST_HEAVY,
	Moveset.CLUB: Move.SMASH_HEAVY,
}
const GREAT_HEAVY: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.GREAT_HEAVY,
	Moveset.THRUST: Move.GREAT_THRUST_HEAVY,
	Moveset.SMASH: Move.GREAT_HEAVY,
	Moveset.STAB: Move.GREAT_THRUST_HEAVY,
	Moveset.CLUB: Move.GREAT_HEAVY,
}
const ROLL: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.SLASH_ROLL,
	Moveset.THRUST: Move.THRUST_LONG,
	Moveset.SMASH: Move.SLASH_ROLL,
	Moveset.STAB: Move.THRUST_LONG,
	Moveset.CLUB: Move.SLASH_ROLL,
}
const GREAT_ROLL: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.GREAT_ROLL,
	Moveset.THRUST: Move.GREAT_THRUST_LONG,
	Moveset.SMASH: Move.GREAT_ROLL,
	Moveset.STAB: Move.GREAT_THRUST_LONG,
	Moveset.CLUB: Move.GREAT_ROLL,
}
const RUNNING: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.SLASH_RUNNING,
	Moveset.THRUST: Move.THRUST_RUNNING,
	Moveset.SMASH: Move.SLASH_RUNNING,
	Moveset.STAB: Move.THRUST_RUNNING,
	Moveset.CLUB: Move.SLASH_RUNNING,
}
const GREAT_RUNNING: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.GREAT_RUNNING,
	Moveset.THRUST: Move.GREAT_THRUST_RUNNING,
	Moveset.SMASH: Move.GREAT_RUNNING,
	Moveset.STAB: Move.GREAT_THRUST_RUNNING,
	Moveset.CLUB: Move.GREAT_RUNNING,
}
## ponytail: two weapons together play the blows of one. Their own clips are in melee.glb (Twin_*,
## and *_Off for the left hand alone) and wait for their Moves (P50, docs/nuvem/duas_armas.md).
const CHAIN_BY_GRIP: Dictionary[Grip, Dictionary] = {
	Grip.ONE_HAND: FighterMoves.CHAIN_BY_MOVESET,
	Grip.TWO_HANDS: FighterMoves.GREAT_CHAIN_BY_MOVESET,
	Grip.TWIN: FighterMoves.CHAIN_BY_MOVESET,
}
const HEAVY_BY_GRIP: Dictionary[Grip, Dictionary] = {
	Grip.ONE_HAND: HEAVY, Grip.TWO_HANDS: GREAT_HEAVY, Grip.TWIN: HEAVY
}
const ROLL_BY_GRIP: Dictionary[Grip, Dictionary] = {
	Grip.ONE_HAND: ROLL, Grip.TWO_HANDS: GREAT_ROLL, Grip.TWIN: ROLL
}
const RUNNING_BY_GRIP: Dictionary[Grip, Dictionary] = {
	Grip.ONE_HAND: RUNNING, Grip.TWO_HANDS: GREAT_RUNNING, Grip.TWIN: RUNNING
}


static func grip_of(is_twin: bool, is_two_handed: bool) -> Grip:
	if is_twin:
		return Grip.TWIN

	return Grip.TWO_HANDS if is_two_handed else Grip.ONE_HAND
