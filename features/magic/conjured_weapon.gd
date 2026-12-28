class_name ConjuredWeapon
extends QuickSpell
## A weapon made of magic (the spirit bow is one). Picked in the wheel, the hero calls it with a
## gesture of his own and from then on it is the weapon in his hands (WeaponHands.conjured): the
## buttons of the weapons are its buttons, and the key of the weapons undoes it. To have it again
## he goes back to the wheel (the owner, 28/12). The weapons he had come back to where they were.
##
## While it is out it drinks mana (drain_per_second) and the bar does not fill by itself; each
## blow costs too, and a held one pours mana into it all the while it is held, so the bar goes
## down as the blow grows. With no mana left the weapon comes undone in his hands.
##
## Another spell of the hand, a mount, flying, the walls of the village and a fall undo it as well.
## A roll or a jump does not. Who extends it draws it: _come_out, _show_out, _go_away.

signal taken_out
signal put_away

## The button of the blow, that of the weapons, and the one that eases a held blow.
const CAST_ACTION: StringName = &"attack_punch"

@export_group("Mana")
## What it drinks while it is out (mana a second).
@export var drain_per_second: float = 2.0
## Below this much of the bar (0 to 1) it flickers: it is about to go.
@export var faint_from: float = 0.12

@export_group("Call")
## The gesture that calls it: when the weapon is whole in the hand and may strike, and all of it.
@export var call_seconds: float = 0.62
@export var call_gesture_seconds: float = 1.3
## How long it takes to come undone (s).
@export var undo_seconds: float = 0.6

var is_out: bool = false

## Since it was called and since it was undone (s).
var _out_for: float = 0.0
var _gone_for: float = INF
## A press during the call waits for it to end.
var _is_asked: bool = false
var _was_armed: bool = false
## Mana already in the blow being held.
var _poured: float = 0.0

@onready var _player: PlayerController = get_parent() as PlayerController
@onready var _cast: QuickCast = get_node_or_null(^"../QuickCast") as QuickCast


func _init() -> void:
	# Its gestures have no other version for an empty hand.
	has_own_hands = true


func _ready() -> void:
	super()
	set_process(false)

	if _player == null or _cast == null:
		return

	_cast.cast_started.connect(_on_cast_started)
	(_player.get_node(^"SpellWheel") as SpellWheel).spell_chosen.connect(_on_spell_chosen)


func _process(delta: float) -> void:
	if is_out:
		_out_for += delta

		if _has_to_go():
			put_it_away(false)
		elif _mana_left() <= 0.0:
			put_it_away()
		elif _is_asked and is_whole():
			_is_asked = false
			_ask()
	else:
		_gone_for += delta

	_show_out(delta)

	if not is_out and _gone_for >= undo_seconds:
		set_process(false)
		_vanish()


## What WeaponHands gets while this is the weapon in his hands.
func take_input(event: InputEvent) -> void:
	if _wheel().is_busy():
		return

	if event.is_action_pressed(WeaponHands.TOGGLE_ACTION):
		put_it_away()
	elif event.is_action_pressed(CAST_ACTION):
		_is_asked = not is_whole()

		if is_whole():
			_ask()


## Whole in the hand: it may strike.
func is_whole() -> bool:
	return is_out and _out_for >= call_seconds


## How much of it is made (0 to 1).
func made_share() -> float:
	return clampf(_out_for / call_seconds, 0.0, 1.0) if is_out else 0.0


## How much of it is already gone (0 to 1).
func undone_share() -> float:
	return 0.0 if is_out else clampf(_gone_for / undo_seconds, 0.0, 1.0)


## The hero calls it; the weapons go back to their places.
func take_out() -> void:
	var hands: WeaponHands = _hands()

	if is_out:
		return

	is_out = true
	_out_for = 0.0
	_gone_for = INF
	_is_asked = false
	_was_armed = hands != null and hands.is_armed()

	if hands != null:
		hands.set_armed(false)
		hands.conjured = self

	_drain(drain_per_second)
	set_process(true)
	_come_out()
	taken_out.emit()


## It comes undone. gives_back: the weapons he had in his hands come back to them.
func put_it_away(gives_back: bool = true) -> void:
	var hands: WeaponHands = _hands()

	if not is_out:
		return

	is_out = false
	_gone_for = 0.0
	_drain(0.0)

	if _cast.is_casting_of(self) and (_cast.is_charging() or _cast.is_winding_up()):
		_cast.give_up()

	_cast.forget(self)

	if hands != null:
		hands.conjured = null

		if gives_back and _was_armed:
			hands.set_armed(true)

	_go_away()
	put_away.emit()


## Picked in the wheel: it comes out and strikes nothing.
func comes_out() -> bool:
	if is_out:
		return false

	take_out()

	return true


## Mana goes into a held blow as it grows; with none left it grows no more.
func hold_to(seconds: float) -> float:
	var vitals: Vitals = _vitals()
	var due: float = mana_after(seconds) - _poured

	if vitals == null or due <= 0.0:
		return seconds

	if vitals.value(Vitals.Pool.MANA) <= due or not vitals.spend(Vitals.Pool.MANA, due):
		return held_seconds

	_poured += due

	return seconds


## What a blow held that long costs: from the price of one level to that of the next, bit by bit.
func mana_after(seconds: float) -> float:
	return _between(seconds, func(step: QuickSpellNumbers) -> float: return step.mana)


## What is still to pay as it strikes.
func mana_due() -> float:
	var due: float = maxf(power.mana - _poured, 0.0)

	_poured = 0.0

	return due


## Given up: what was in it comes back.
func on_dropped() -> void:
	var vitals: Vitals = _vitals()

	if vitals != null and _poured > 0.0:
		vitals.restore(Vitals.Pool.MANA, _poured)

	_poured = 0.0


## A number of the levels, sliding from one to the next with the time it was held.
func _between(seconds: float, number_of: Callable) -> float:
	var step: int = mini(numbers.reached_after(seconds), top)
	var now: QuickSpellNumbers = numbers.at(step)
	var next: QuickSpellNumbers = numbers.at(mini(step + 1, top))
	var span: float = next.charge_seconds - now.charge_seconds

	if span <= 0.0:
		return number_of.call(now)

	return lerpf(
		number_of.call(now),
		number_of.call(next),
		clampf((seconds - now.charge_seconds) / span, 0.0, 1.0)
	)


## The call: its gesture, what gathers and the sound.
func _come_out() -> void:
	pass


## Every frame from the call until nothing is left of it.
func _show_out(_delta: float) -> void:
	pass


func _go_away() -> void:
	pass


## Nothing of it is left to draw.
func _vanish() -> void:
	pass


func _ask() -> void:
	_cast.pick(self)
	_cast.ask(CAST_ACTION)


func _drain(amount: float) -> void:
	var vitals: Vitals = _vitals()

	if vitals != null:
		vitals.set_drain(Vitals.Pool.MANA, amount)


func _mana_left() -> float:
	var vitals: Vitals = _vitals()

	return vitals.value(Vitals.Pool.MANA) if vitals != null else INF


## 0, all is well; 1, the mana is about to end.
func _faintness() -> float:
	var vitals: Vitals = _vitals()

	if vitals == null or faint_from <= 0.0 or vitals.god_mode:
		return 0.0

	return clampf(1.0 - vitals.share(Vitals.Pool.MANA) / faint_from, 0.0, 1.0)


func _has_to_go() -> bool:
	return (
		_player.is_riding()
		or _player.is_flying
		or PlayerCombat.is_at_peace(_player)
		or PlayerCombat.is_fallen(_player)
	)


func _on_cast_started(spell: QuickSpell) -> void:
	if spell != self:
		put_it_away(false)


func _on_spell_chosen(index: int) -> void:
	if _wheel().spells[index] != self:
		put_it_away()


func _vitals() -> Vitals:
	return get_node_or_null(^"../Vitals") as Vitals


func _hands() -> WeaponHands:
	return _player.get_node_or_null(^"WeaponHands") as WeaponHands


func _wheel() -> SpellWheel:
	return _player.get_node(^"SpellWheel") as SpellWheel


func _exit_tree() -> void:
	_drain(0.0)
