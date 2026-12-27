class_name QuickCast
extends Node
## The hero casting the starter spells (QuickSpell), part of the fight and not a stop in it: no
## charge and no planted feet. He casts walking, running and in the air; a blow that already struck
## gives way to a cast, and as soon as the spell left the hand a blow, a roll or a jump gives way to
## the next thing. Pressed too early, it waits the same short time a blow waits (AttackWindows). A
## roll or a hit before the spell leaves the hand takes it away and no mana is spent.
##
## A tap on Q (SpellWheel.tapped) or quick_cast (the thumb button of the mouse, or C) casts the
## spell picked last in the wheel; holding quick_cast goes on casting. The gesture is SpellCaster's;
## here are the time, the mana and the light in the hand.

signal cast_started(spell: QuickSpell)
signal cast_struck(spell: QuickSpell)

const ACTION: StringName = &"quick_cast"
## How many casts in the same jump hold the fall.
const AIR_HANGS: int = 3
## The clips for a hand that holds nothing, and the holds of the weapons that leave it so.
const EMPTY_SUFFIX: String = "_Free"
const EMPTY_HOLDS: Array[WeaponPoses.Hold] = [WeaponPoses.Hold.FREE, WeaponPoses.Hold.TWO_HAND]
const GLOW_SCENE: PackedScene = preload("res://features/player/hand_glow.tscn")
## How bright the hand is when the spell leaves it (HandGlow, 0 to 1).
const FULL_GLOW: float = 0.55
## Its light and its sparks, against those of the great spells (HandGlow.strength).
const GLOW_STRENGTH: float = 0.25
const FACE_SECONDS: float = 0.25

@export var player: PlayerController
@export var fighter: UnarmedFighter
@export var model: CharacterModel
@export var caster: SpellCaster
@export var vitals: Vitals
@export var wheel: SpellWheel
@export var dodge: PlayerDodge
@export var stagger: PlayerStagger
@export var spells: Array[QuickSpell] = []

## The spell a tap casts.
var picked: QuickSpell

var _casting: QuickSpell
var _seconds: float = 0.0
var _has_struck: bool = false
var _ask_left: float = 0.0
var _casts: int = 0
var _air_hangs_left: int = AIR_HANGS
var _glow: HandGlow


func _ready() -> void:
	picked = spells[0]
	# Before the controller: the blow asked with the cast comes out on the same step it ends.
	process_physics_priority = player.process_physics_priority - 1
	wheel.tapped.connect(ask)
	fighter.move_started.connect(_on_blow_started)
	dodge.rolled.connect(drop)
	stagger.staggered.connect(drop.unbind(1))
	_glow = GLOW_SCENE.instantiate()
	_glow.strength = GLOW_STRENGTH
	add_child(_glow)
	model.posed.connect(_follow_hand)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		ask()


func _physics_process(delta: float) -> void:
	if player.is_on_floor():
		_air_hangs_left = AIR_HANGS

	if HitFreeze.is_held(player):
		return

	_ask_left = maxf(_ask_left - UnarmedFighter.AttackWindows.elapsed(delta), 0.0)

	if _casting != null:
		_advance(delta)

	if _ask_left > 0.0 and _can_begin():
		_begin()


func pick(spell: QuickSpell) -> void:
	picked = spell


## Asks for a cast: now, or as soon as the body can in the next moment.
func ask() -> void:
	_ask_left = fighter.windows.buffer_seconds()

	if _can_begin():
		_begin()


func is_casting() -> bool:
	return _casting != null


## The hand is on its way and nothing left it yet.
func is_winding_up() -> bool:
	return _casting != null and not _has_struck


## The cast ends here (a roll, a hit, a blow): what already left the hand goes on by itself.
func drop() -> void:
	_ask_left = 0.0

	if _casting == null:
		return

	if not _has_struck:
		_glow.clear()

	_casting = null
	fighter.is_casting = false


func _advance(delta: float) -> void:
	var numbers: QuickSpellNumbers = _casting.numbers

	_seconds += delta

	if not _is_free():
		caster.give_body_up()
		drop()

		return

	if not _has_struck:
		_glow.set_charge(FULL_GLOW * _seconds / numbers.strike_seconds)

		if _seconds >= numbers.strike_seconds:
			_strike()

	if _seconds >= numbers.chain_seconds and _is_key_held():
		_ask_left = maxf(_ask_left, fighter.windows.buffer_seconds())

	if _seconds >= numbers.gesture_seconds:
		drop()


func _can_begin() -> bool:
	var is_hand_free: bool = _casting == null and caster.can_chain()
	var is_chaining: bool = (
		_casting != null and _has_struck and _seconds >= _casting.numbers.chain_seconds
	)

	return (
		(is_hand_free or is_chaining)
		and _is_free()
		and not wheel.is_busy()
		and fighter.windows.can_cancel_into_dash(fighter)
		and wheel.can_use(picked)
	)


func _is_free() -> bool:
	return (
		player.is_input_enabled
		and not player.is_riding()
		and not player.is_flying
		and not PlayerCombat.is_at_peace(player)
		and not PlayerCombat.is_fallen(player)
	)


func _begin() -> void:
	var numbers: QuickSpellNumbers = picked.numbers

	_ask_left = 0.0
	_casting = picked
	_seconds = 0.0
	_has_struck = false
	fighter.cancel()
	fighter.is_casting = true
	caster.flick(_casting, _clip(), numbers)
	_casts += 1
	_glow.set_element(numbers.ramp, numbers.color, true)
	_glow.ignite()
	_follow_hand()
	cast_started.emit(_casting)


## The clip of this cast: the next of the spell's, for a full or an empty left hand.
func _clip() -> StringName:
	var clips: Array[StringName] = _casting.numbers.clips
	var clip: String = clips[_casts % clips.size()]
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands
	var is_empty: bool = hands == null or not hands.is_armed() or hands.hold() in EMPTY_HOLDS

	return StringName(clip + EMPTY_SUFFIX if is_empty else clip)


func _strike() -> void:
	var numbers: QuickSpellNumbers = _casting.numbers

	_has_struck = true
	fighter.is_casting = false

	if not player.is_on_floor() and _air_hangs_left > 0:
		_air_hangs_left -= 1
		player.velocity.y = maxf(player.velocity.y, numbers.air_lift)

	vitals.spend(Vitals.Pool.MANA, numbers.mana)
	model.show_expression(FaceAnimator.Mood.EFFORT, FACE_SECONDS)
	_glow.discharge()
	_casting.strike()
	cast_struck.emit(_casting)


## A blow took the body: the gesture lets go of it at once, with no way back in between.
func _on_blow_started(_move: UnarmedFighter.Move) -> void:
	if _casting == null:
		return

	caster.hand_over()
	drop()


func _is_key_held() -> bool:
	return Input.is_action_pressed(ACTION)


func _follow_hand() -> void:
	if _glow.is_awake() and _casting != null:
		_glow.global_position = _casting.hand_point()
	elif _glow.is_awake():
		_glow.global_position = model.hand_point(QuickSpell.HAND)
