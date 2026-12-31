class_name ComboFinish
extends Node
## The way back after the last blow of a combo: the end of the blow is held for a third of a
## second and then the hero makes the gesture of the weapon and settles in the guard: the sword is
## flicked clean (tools_src/sword_finish.py), the spear knocks its butt on the ground,
## the dagger snaps off low and the club is heaved onto the shoulder (tools_src/weapon_finish.py).
## Only what the body shows: the fighter's times are the ones of the blow, so the next attack, a
## roll, a jump, a spell or a step comes as early as before and takes the body.
## Asked by the owner (26/12, video of reference); poses and numbers of Claude.

## By the clip of the last blow: when it holds its end (seconds of that clip) and what follows. A
## blow that is not here has its own way back. The first keys of a clip are the held pose itself.
const HELD_ONE_HAND: float = 15.0 / 30.0
const HELD_THRUST: float = 14.0 / 30.0
const HELD_BACKHAND: float = 16.0 / 30.0
const HELD_TWO_HANDS: float = 19.0 / 30.0
const HELD_SPEAR: float = 13.0 / 30.0
const HELD_SPEAR_TWO_HANDS: float = 16.0 / 30.0
const HELD_SPEARS: float = 15.0 / 30.0
const HELD_DAGGER: float = 12.0 / 30.0
const HELD_CLUB: float = 17.0 / 30.0
const HELD_CLUB_TWO_HANDS: float = 15.0 / 30.0
const HELD_CLUBS: float = 18.0 / 30.0
const FINISHES: Dictionary[StringName, Array] = {
	&"melee/Chop_High": [HELD_ONE_HAND, &"finish/Finish_Chop"],
	&"melee/Chop_High_Free": [HELD_ONE_HAND, &"finish/Finish_Chop_Free"],
	&"melee/Chop_High_Dual": [HELD_ONE_HAND, &"finish/Finish_Chop_Dual"],
	&"links/Driving_Thrust": [HELD_THRUST, &"finish/Finish_Thrust"],
	&"links/Driving_Thrust_Free": [HELD_THRUST, &"finish/Finish_Thrust_Free"],
	&"links/Driving_Thrust_Dual": [HELD_THRUST, &"finish/Finish_Thrust_Dual"],
	&"links/Falling_Backhand": [HELD_BACKHAND, &"finish/Finish_Backhand"],
	&"links/Falling_Backhand_Free": [HELD_BACKHAND, &"finish/Finish_Backhand_Free"],
	&"links/Falling_Backhand_Dual": [HELD_BACKHAND, &"finish/Finish_Backhand_Dual"],
	&"links/Falling_Backhand_Long": [HELD_BACKHAND, &"finish/Finish_Backhand"],
	&"links/Falling_Backhand_Free_Long": [HELD_BACKHAND, &"finish/Finish_Backhand_Free"],
	&"melee/Great_Chop_High": [HELD_TWO_HANDS, &"finish/Finish_Great_Chop"],
	&"melee/Twin_Cross": [HELD_TWO_HANDS, &"finish/Finish_Twin_Cross"],
	&"melee/Thrust_Long": [HELD_SPEAR, &"finish/Finish_Spear"],
	&"melee/Thrust_Long_Free": [HELD_SPEAR, &"finish/Finish_Spear_Free"],
	&"melee/Thrust_Long_Dual": [HELD_SPEAR, &"finish/Finish_Spear_Dual"],
	&"melee/Great_Thrust_Long": [HELD_SPEAR_TWO_HANDS, &"finish/Finish_Great_Thrust"],
	&"melee/Twin_Lunge": [HELD_SPEARS, &"finish/Finish_Twin_Spears"],
	&"melee/Slash_Horizontal": [HELD_DAGGER, &"finish/Finish_Dagger"],
	&"melee/Slash_Horizontal_Free": [HELD_DAGGER, &"finish/Finish_Dagger_Free"],
	&"melee/Slash_Horizontal_Dual": [HELD_DAGGER, &"finish/Finish_Dagger_Dual"],
	&"melee/Twin_Stab": [HELD_DAGGER, &"finish/Finish_Twin_Daggers"],
	&"melee/Smash_Side": [HELD_CLUB, &"finish/Finish_Club"],
	&"melee/Smash_Side_Free": [HELD_CLUB, &"finish/Finish_Club_Free"],
	&"melee/Smash_Side_Dual": [HELD_CLUB, &"finish/Finish_Club_Dual"],
	&"melee/Twin_Smash_Return": [HELD_CLUBS, &"finish/Finish_Twin_Clubs"],
	&"melee/Heavy_Side_2H": [HELD_CLUB_TWO_HANDS, &"finish/Finish_Heavy_Side"],
	&"melee/Heavy_Chop_High_2H": [HELD_TWO_HANDS, &"finish/Finish_Heavy_Chop"],
}
## The blow is already in the pose the clip starts on: this only hides what little is left between.
const BLEND_SECONDS: float = 0.08

var _model: CharacterModel
var _fighter: UnarmedFighter
var _hands: WeaponHands
var _clip: StringName = &""
## The posture the body goes to after the clip, as the walk asked for it.
var _rest: StringName = &""
var _hold: WeaponPoses.Hold


func setup(model: CharacterModel, fighter: UnarmedFighter, hands: WeaponHands) -> void:
	_model = model
	_fighter = fighter
	_hands = hands


## The body is in the held end or in the gesture after it. Whoever plays another clip ends it.
func is_showing() -> bool:
	return _clip != &"" and _model.current_animation() == _clip


## Each step of the walk, with the posture already chosen; a hero with a direction held goes on.
func advance(is_still: bool) -> void:
	if is_showing():
		_go_to_rest_at_the_end()
	elif is_still:
		_start_at_the_held_end()


## Whether the body still owes the gesture before the posture `rest` (one of standing).
func leads_to(rest: StringName) -> bool:
	if not is_showing():
		return false

	_rest = rest

	return true


func _start_at_the_held_end() -> void:
	var finish: Array = []
	var blow: StringName

	if not _fighter.is_attacking() or not _fighter.is_combo_end:
		return

	blow = _fighter.animation_of(_fighter.current_move())
	finish = FINISHES.get(blow, SwordFlow.finish_of(blow))

	if finish.is_empty() or _model.current_animation() != blow or _model.is_held:
		return

	if _model.animation_seconds() >= finish[0]:
		_clip = finish[1]
		_rest = &""
		_hold = _hands.hold()
		_model.play_animation(_clip, 1.0, BLEND_SECONDS)


## With the blade put away or the grip changed in the middle, the gesture is of another hold.
func _go_to_rest_at_the_end() -> void:
	var is_over: bool = _model.animation_seconds() >= _model.animation_length(_clip) - 0.001
	var is_out_of_hold: bool = _hands.is_switching() or _hands.hold() != _hold

	if _rest != &"" and (is_over or is_out_of_hold):
		_clip = &""
		_model.play_animation(_hands.animation_for(_rest), 1.0, _model.stance_blend)
