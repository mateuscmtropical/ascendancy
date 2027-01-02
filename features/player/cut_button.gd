class_name CutButton
extends RefCounted
## The button of the blades (with a weapon in each hand, both buttons), told as held or as clicked:
## held for UnarmedFighter.HEAVY_HOLD_SECONDS, it turns the light blow on its way into the charged
## one. Clicks made fast were taken for that:
## - the ticks of the frame a press arrives in tell of the time before it. A slow frame has up to
##   eight of them, most of a hold by themselves, so they do not count;
## - clicking at the pace of the blows, a finger rests on the button for almost as long as a hold:
##   in a row of clicks the button must stay down longer;
## - a release that never came (another screen or the window ate it) is looked for before each tick,
##   and not after all those of a slow frame.

## A press this soon (s) after the one before is one more click of a row. Numbers of Claude.
const ROW_SECONDS: float = 0.5
## In a row, the time down (s) that does not count yet.
const ROW_HOLD_SECONDS: float = 0.07

## The button counts as held: from the press on, until the ticks tell better.
var is_held: bool = false

var _is_down: bool = false
var _has_just_come: bool = false
var _is_in_a_row: bool = false
var _since_press: float = INF
var _action: StringName = &""


func owner_action() -> StringName:
	return _action


func take(event: InputEvent, action: StringName = &"") -> void:
	if event.is_echo():
		return

	if event.is_pressed():
		_action = action
		_is_down = true
		is_held = true
		_is_in_a_row = _since_press < ROW_SECONDS
		_has_just_come = true
		_since_press = 0.0
	elif action == &"" or action == _action:
		_is_down = false
		is_held = false
		_action = &""


## One tick more, with what the system says of the button now. Returns whether is_held changed.
func advance(delta: float, is_really_down: bool, fighter: UnarmedFighter) -> bool:
	var was_held: bool = is_held

	if fighter.is_rolling or fighter.is_staggered:
		_is_down = _is_down and is_really_down
		is_held = false

		if not _is_down:
			_action = &""

		return is_held != was_held

	if not _has_just_come and not HitFreeze.is_held(fighter.runner):
		_since_press += delta

	_is_down = _is_down and is_really_down

	if not _is_down:
		_action = &""

	is_held = (
		_is_down and not _has_just_come and (not _is_in_a_row or _since_press > _row_hold(fighter))
	)

	return is_held != was_held


## ROW_HOLD_SECONDS, or as much of it as fits before the blow on its way strikes: two daggers are
## too quick for it, and holding would never charge them in a combo.
func _row_hold(fighter: UnarmedFighter) -> float:
	var move: UnarmedFighter.Move = fighter.current_move()
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move]
	var hold: float = UnarmedFighter.HEAVY_HOLD_SECONDS + UnarmedFighter.HEAVY_HOLD_MARGIN
	var speed: float = maxf(fighter.animation_speed_of(move), 0.001)

	return clampf(strike / speed - hold, 0.0, ROW_HOLD_SECONDS)


## The frame is over: the ticks of the next one tell of the time after the press.
func end_frame() -> void:
	_has_just_come = false
