class_name FlowClips
extends RefCounted
## The blows whose clips move the whole body by themselves: those of a sword (SwordFlow), those of a
## great one in both hands (GreatFlow) and those of two weapons struck together (TwinFlow). Who
## shows a blow asks here, and does not care which of them it is.

## Where a blow finds him: in the guard, in what is left of the swing of the one before it, or in
## the held end of another combo.
enum Entry { GUARD, SWING, COMBO_END }
## Past this part of the way home from a blow he is in the guard for the next one.
const NEARLY_HOME: float = 0.4


static func has(clip: StringName) -> bool:
	return SwordFlow.has(clip) or GreatFlow.has(clip) or TwinFlow.has(clip)


## Where the next blow of that fighter would find him now.
static func entry_after(fighter: UnarmedFighter) -> Entry:
	var move: FighterMoves.Move = fighter.current_move()
	var open: float = MoveTimes.CHAIN_SECONDS_BY_MOVE[move]
	var home: float = lerpf(open, MoveTimes.LENGTH_SECONDS_BY_MOVE[move], NEARLY_HOME)

	if not fighter.is_attacking() or fighter.move_seconds() > home:
		return Entry.GUARD

	if fighter.is_combo_end and fighter.move_seconds() < open:
		return Entry.COMBO_END

	return Entry.SWING


## The clip of that blow for where it finds him: itself, when it has none of its own for there.
static func at(clip: StringName, entry: Entry) -> StringName:
	if entry == Entry.COMBO_END:
		return _book_of(clip).linked(clip)

	if entry == Entry.GUARD:
		return GreatFlow.anew(clip) if GreatFlow.has(clip) else TwinFlow.anew(clip)

	return clip


static func finish_of(clip: StringName) -> Array:
	return _book_of(clip).finish_of(clip)


static func lead_of(clip: StringName) -> float:
	return _book_of(clip).lead_of(clip)


## How long after the first ribbon that of the weapon in that hand starts (s).
static func lag_of(clip: StringName, hand: ItemCatalog.Slot) -> float:
	return TwinFlow.lag_of(clip, hand) if TwinFlow.has(clip) else 0.0


static func steps_of(clip: StringName) -> Array:
	return _book_of(clip).steps_of(clip)


static func turns_by_itself(clip: StringName) -> bool:
	return _book_of(clip).turns_by_itself(clip)


static func lean_of(clip: StringName) -> float:
	return _book_of(clip).lean_of(clip)


## Who knows that clip. SwordFlow answers for all the others.
static func _book_of(clip: StringName) -> GDScript:
	if TwinFlow.has(clip):
		return TwinFlow

	return GreatFlow if GreatFlow.has(clip) else SwordFlow
