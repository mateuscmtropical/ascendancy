class_name CombatFeel
extends RefCounted
## What a blow that lands gives back by how much it meant: sparks and sound here, the stop of the two
## bodies in HitFreeze, the camera in ImpactTuning. Drawing and sound only: damage and the clock of
## the blows stay where they were. The numbers of the sparks and the sound are Claude's.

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

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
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
static func weight_of(fighter: UnarmedFighter, is_kill: bool, is_critical: bool = false) -> Weight:
	var move: FighterMoves.Move = fighter.current_move()
	var chain: Array = fighter._chain_of(fighter.current_attack())

	if is_kill:
		return Weight.KILL

	if is_critical or FighterMoves.HEAVY_MOVES.has(move) or move == FighterMoves.Move.SLASH_PLUNGE:
		return Weight.HEAVY

	if fighter.is_countering or (chain.size() > 1 and chain.back() == move):
		return Weight.FINISHER

	return Weight.SLASH if _is_full_cut(fighter, move) else Weight.LIGHT


static func _is_full_cut(fighter: UnarmedFighter, move: FighterMoves.Move) -> bool:
	var is_swung: bool = fighter.current_attack() not in PUNCHED

	return is_swung and move not in QUICK_MOVES


## How far (m) the view is thrown by a blow of that weight.
static func throw_of(weight: Weight) -> float:
	if weight == Weight.LIGHT:
		return TUNING.throw_light

	return TUNING.throw_slash * (TUNING.throw_heavy_scale if weight >= Weight.FINISHER else 1.0)
