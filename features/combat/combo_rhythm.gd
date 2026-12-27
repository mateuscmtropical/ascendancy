class_name ComboRhythm
extends RefCounted
## The beat of a combo (UnarmedFighter): how long the next blow has been possible, and so whether a
## press goes on with the combo, branches it (after a pause, as in Devil May Cry) or starts over;
## and how each blow of it comes out (BlowFlourish). Numbers of Claude, the owner did not choose
## them.

## The combo waits this long for its next blow, from the instant it could start (a roll does not
## count).
const COMBO_SECONDS: float = 0.8
## Pressed this long after the next blow could already start, it is the branch of the combo: its
## last blow at once, spinning.
const PAUSE_SECONDS: float = 0.35
## A blow already asked cuts this much of the way from the strike to where the next one may start:
## in the sword combos the owner gave as the example, one cut follows the other in 0.27 to 0.4 s,
## and waiting out the held pose ours took 0.65 s. Kicks keep theirs: the leg has to come down.
const LINK_SHARE: float = 0.5

## A cut that took the place of another before its time carries this much of its force: the combo is
## faster, and a fight lasts about what it did (test_creature_balance). 0.88 when a landed blow
## stopped the whole world; now it stops only him and whom he struck, and the others go on.
const LINKED_FORCE: float = 0.96

## The blow that waits was pressed after the pause.
var is_press_late: bool = false

var _open_seconds: float = INF


## A blow starts, or is cut short: the count starts over.
func open() -> void:
	_open_seconds = 0.0
	is_press_late = false


## A blow pressed now, to wait for the one under way.
func press_late() -> void:
	is_press_late = is_paused()


## `can_go_on`: the next blow could start now. A blow taken loses the combo.
func advance(delta: float, can_go_on: bool, is_staggered: bool) -> void:
	if is_staggered:
		_open_seconds = INF
	elif can_go_on:
		_open_seconds += delta


func is_paused() -> bool:
	return _open_seconds > PAUSE_SECONDS


func is_over() -> bool:
	return _open_seconds > COMBO_SECONDS


## The instant (s of its clip) a blow already asked takes the place of `move`.
static func link_seconds(move: FighterMoves.Move) -> float:
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	var chain: float = MoveTimes.CHAIN_SECONDS_BY_MOVE[move]

	if not FighterMoves.SLASH_MOVES.has(move) or FighterMoves.HEAVY_MOVES.has(move):
		return chain

	return lerpf(strike, chain, LINK_SHARE)


## How `move` of that combo comes out: answering a timely defence it spins, then the direction held
## decides (`asked`).
static func flourish_of(
	chain: Array, move: FighterMoves.Move, asked: BlowFlourish.Kind, is_answer: bool
) -> BlowFlourish.Kind:
	if not chain.has(move):
		return BlowFlourish.Kind.PLAIN

	if is_answer:
		return BlowFlourish.Kind.SPIN

	if asked == BlowFlourish.Kind.PLAIN and BlowFlourish.TURNING.has(move):
		return BlowFlourish.Kind.SPIN

	return asked
