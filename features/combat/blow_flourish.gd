class_name BlowFlourish
extends RefCounted
## What the whole body does around a blow, over the clip of any weapon and grip: the same cut comes
## out turning, stepping back from the enemy or aside round it. That is where the combos branch
## without a new button (the pause and direction inputs of Devil May Cry): ComboRhythm picks the
## kind, BlowTravel moves the body and the model shows the turn. The plain combo stays on the
## ground and faces the enemy (owner: no jump in the combo, take the technique and not the moves).
## The damage, the times and the reach are the blow's own. Numbers of Claude, the owner did not
## choose them.

## PLAIN: the clip alone. SPIN: a full turn into the strike (a press after a pause in the combo, or
## the answer to a timely defence). AWAY and ASIDE: strikes and hops back, or cuts while going round
## (a direction held away from or across the locked target).
enum Kind { PLAIN, SPIN, AWAY, ASIDE }

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
## The turn takes the last of these seconds before the strike.
const SPIN_SECONDS: float = 0.4
## The blows that go from the left to the right of the body: the spin follows the blade.
const RIGHTWARD: Array[Move] = [
	Move.SLASH_HORIZONTAL,
	Move.GREAT_HORIZONTAL,
	Move.GREAT_SMASH_SIDE,
	Move.SMASH_SIDE,
	Move.TWIN_RETURN,
	Move.TWIN_SWEEP,
	Move.TWIN_SMASH_SWEEP,
	Move.TWIN_QUAKE,
	Move.TWIN_HEAVE,
	Move.CROSS,
	Move.BACKHAND_FALL,
	Move.SNAP_UP,
	Move.FALLING_BACKHAND,
]

## The cuts that are a turn by themselves: the clip winds and opens the arm, the body goes round.
const TURNING: Array[Move] = [Move.TURNING_CUT, Move.TWIN_WHEEL, Move.TWIN_REEL]


## Turn (rad) of the body over its facing, `seconds` into a blow that strikes at `strike` (both in
## real seconds): a full turn that ends on the strike.
static func yaw(kind: Kind, seconds: float, strike: float, is_rightward: bool) -> float:
	var window: float = minf(strike, SPIN_SECONDS)
	var share: float = clampf((seconds - strike + window) / maxf(window, 0.01), 0.0, 1.0)

	if kind != Kind.SPIN or share <= 0.0 or share >= 1.0:
		return 0.0

	return TAU * (smoothstep(0.0, 1.0, share) - 1.0) * (-1.0 if is_rightward else 1.0)


static func is_rightward(fighter: UnarmedFighter) -> bool:
	var is_right: bool = RIGHTWARD.has(fighter.current_move())

	return is_right != (fighter.current_attack() == UnarmedFighter.Attack.OFF_SLASH)
