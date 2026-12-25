class_name BlowFlourish
extends RefCounted
## What the whole body does around a blow, over the clip of any weapon and grip: the same cut comes
## out spinning, leaping, stepping back from the enemy or aside round it. That is where the combos
## branch without a new button (Devil May Cry's pause and direction inputs, Genshin Impact's
## finishers): UnarmedFighter picks the kind, BlowTravel moves the body and the model shows the
## turn and the leap. The damage, the times and the reach are the blow's own. Numbers of Claude,
## the owner did not choose them.

## PLAIN: the clip alone. SPIN: a full turn into the strike (the third blow of a long combo, a press
## after a pause in it, or the answer to a timely defence). LEAP: off the ground and down on the
## strike (the last blow of a combo), so the body changes height along it as in Genshin Impact.
## AWAY and ASIDE: strikes and hops back, or cuts while going round (a direction held away from or
## across the locked target).
enum Kind { PLAIN, SPIN, LEAP, AWAY, ASIDE }

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
## The turn takes the last of these seconds before the strike.
const SPIN_SECONDS: float = 0.4
## The leap leaves the ground this long before the strike, at the most, and falls this fast (m/s2).
const LEAP_SECONDS: float = 0.42
const LEAP_GRAVITY: float = 26.0
## The blows that go from the left to the right of the body: the spin follows the blade.
const RIGHTWARD: Array[Move] = [
	Move.SLASH_HORIZONTAL,
	Move.GREAT_HORIZONTAL,
	Move.GREAT_SMASH_SIDE,
	Move.SMASH_SIDE,
	Move.TWIN_RETURN,
	Move.TWIN_OPEN,
	Move.TWIN_SMASH_RETURN,
	Move.CROSS,
]


## Turn (rad) of the body over its facing, `seconds` into a blow that strikes at `strike` (both in
## real seconds): a full turn that ends on the strike.
static func yaw(kind: Kind, seconds: float, strike: float, is_rightward: bool) -> float:
	var window: float = minf(strike, SPIN_SECONDS)
	var share: float = clampf((seconds - strike + window) / maxf(window, 0.01), 0.0, 1.0)

	if kind != Kind.SPIN or share <= 0.0 or share >= 1.0:
		return 0.0

	return TAU * (smoothstep(0.0, 1.0, share) - 1.0) * (-1.0 if is_rightward else 1.0)


## How high (m) the leap has the body at that instant.
static func lift(kind: Kind, seconds: float, strike: float) -> float:
	var window: float = minf(strike, LEAP_SECONDS)
	var left: float = strike - seconds

	if kind != Kind.LEAP or left <= 0.0 or left >= window:
		return 0.0

	return 0.5 * LEAP_GRAVITY * left * (window - left)


static func is_rightward(fighter: UnarmedFighter) -> bool:
	var is_right: bool = RIGHTWARD.has(fighter.current_move())

	return is_right != (fighter.current_attack() == UnarmedFighter.Attack.OFF_SLASH)
