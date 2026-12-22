class_name MovesetBlows
extends RefCounted
## The one blow each weapon class has outside its combo (FighterMoves.CHAIN_BY_MOVESET), by grip:
## held, out of a roll and at a sprint. A spear and a dagger lunge in all three: the sword cut they
## shared there was part of what made every weapon feel the same (P45).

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
