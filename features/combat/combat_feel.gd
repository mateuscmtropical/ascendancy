class_name CombatFeel
extends RefCounted
## The numbers of how the fight feels in the hand, all in one place to be tuned: what a blow that
## lands gives back (stop of the world, camera, sparks, sound), by how much the blow meant. In
## Genshin Impact the stop grows from 30 ms on a sword cut to 150 ms on the last blow of a charged
## greatsword; with the same stop on every blow (0.07 s until 23/12) the last cut of a combo weighed
## as much as the first. Drawing, sound and time only: damage and the clock of the blows stay where
## they were. The numbers are Claude's, the owner chose none.

## What a blow meant: a fist, a foot or a quick stab, a cut of the combo, the last cut of it (or the
## answer to a timely defence), a held (or falling) blow, a death.
enum Weight { LIGHT, SLASH, FINISHER, HEAVY, KILL }

## The blades that only flick: they weigh as a punch.
const QUICK_MOVES: Array[FighterMoves.Move] = [
	FighterMoves.Move.STAB_QUICK,
	FighterMoves.Move.SLICE,
	FighterMoves.Move.SNAP_DOWN,
	FighterMoves.Move.SNAP_UP,
	FighterMoves.Move.TWIN_JAB,
]
## The attacks with no weapon in them.
const PUNCHED: Array[UnarmedFighter.Attack] = [
	UnarmedFighter.Attack.PUNCH, UnarmedFighter.Attack.KICK
]

const STOP_BY_WEIGHT: Dictionary[Weight, float] = {
	Weight.LIGHT: 0.055,
	Weight.SLASH: 0.055,
	Weight.FINISHER: 0.09,
	Weight.HEAVY: 0.13,
	Weight.KILL: 0.15,
}
## Two hands on the hilt or a heavy weapon hold the world this much longer.
const HEAVY_WEAPON_STOP: float = 0.03
## The blow arrives, then time stops: it sells the hit.
const STOP_DELAY_SECONDS: float = 0.03
## The camera moves shake² * PlayerCamera.SHAKE_MAX_OFFSET.
const SHAKE_BY_WEIGHT: Dictionary[Weight, float] = {
	Weight.LIGHT: 0.32,
	Weight.SLASH: 0.32,
	Weight.FINISHER: 0.45,
	Weight.HEAVY: 0.58,
	Weight.KILL: 0.55,
}
## How far (m) the camera is thrown along the blow before it comes back.
const NUDGE_BY_WEIGHT: Dictionary[Weight, float] = {
	Weight.LIGHT: 0.03,
	Weight.SLASH: 0.03,
	Weight.FINISHER: 0.07,
	Weight.HEAVY: 0.11,
	Weight.KILL: 0.1,
}
## The size of the burst (HitSparks) against that of a light cut.
const BURST_BY_WEIGHT: Dictionary[Weight, float] = {
	Weight.LIGHT: 1.0,
	Weight.SLASH: 1.0,
	Weight.FINISHER: 1.3,
	Weight.HEAVY: 1.6,
	Weight.KILL: 1.75,
}
const VOLUME_BY_WEIGHT: Dictionary[Weight, float] = {
	Weight.LIGHT: -2.0,
	Weight.SLASH: -2.0,
	Weight.FINISHER: 0.0,
	Weight.HEAVY: 2.0,
	Weight.KILL: 2.0,
}


## What the blow `fighter` is striking means; is_kill: it took the last of a life.
static func weight_of(fighter: UnarmedFighter, is_kill: bool) -> Weight:
	var move: FighterMoves.Move = fighter.current_move()
	var chain: Array = fighter._chain_of(fighter.current_attack())

	if is_kill:
		return Weight.KILL

	if FighterMoves.HEAVY_MOVES.has(move) or move == FighterMoves.Move.SLASH_PLUNGE:
		return Weight.HEAVY

	if fighter.is_countering or (chain.size() > 1 and chain.back() == move):
		return Weight.FINISHER

	return Weight.SLASH if _is_full_cut(fighter, move) else Weight.LIGHT


static func _is_full_cut(fighter: UnarmedFighter, move: FighterMoves.Move) -> bool:
	var is_swung: bool = fighter.current_attack() not in PUNCHED

	return is_swung and move not in QUICK_MOVES


static func stop_seconds(fighter: UnarmedFighter, weight: Weight) -> float:
	var is_heavy_weapon: bool = fighter.is_two_handed or fighter.wields_heavy_weapon()

	return STOP_BY_WEIGHT[weight] + (HEAVY_WEAPON_STOP if is_heavy_weapon else 0.0)
