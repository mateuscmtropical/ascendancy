class_name QuickCast
extends Node
## The hero casting the starter spells (QuickSpell), part of the fight and not a stop in it: he
## casts walking, running and in the air; a blow that already struck gives way to a cast, and as
## soon as the spell left the hand a blow, a roll or a jump gives way to the next thing. Pressed too
## early, it waits the same short time a blow waits (AttackWindows). A roll or a hit before the
## spell leaves the hand takes it away and no mana is spent; only a charged one already let go
## leaves all the same, so that a blow in its last instant does not waste the whole charge.
##
## A tap on Q (SpellWheel.tapped) or quick_cast (the thumb button of the mouse, or C) casts the
## spell picked last in the wheel. Kept down, quick_cast (or the click that picked it in the wheel)
## holds the spell in the hand and charges it, up to the level the hero's Intelligence opened and
## his mana pays (QuickSpellNumbers.higher); letting go casts it, the right button gives it up.
## Three casts one after the other are a chain: each gesture is another one and the third is the
## big one. With nobody locked, the body turns to the enemy in front of it (SoftAim's cone). The
## gesture is SpellCaster's; here are the time, the mana and the light in the hand.

signal cast_started(spell: QuickSpell)
signal level_reached(spell: QuickSpell, level: int)
signal cast_struck(spell: QuickSpell)

const ACTION: StringName = &"quick_cast"
## The right button lets go of a held spell without casting it, as with the great ones.
const CANCEL_ACTION: StringName = &"attack_kick"
## How many casts in the same jump hold the fall.
const AIR_HANGS: int = 3
## A cast this long (s) after the last one left the hand still belongs to its chain.
const CHAIN_MEMORY: float = 1.0
## The clips for a hand that holds nothing, and the holds of the weapons that leave it so.
const EMPTY_SUFFIX: String = "_Free"
const EMPTY_HOLDS: Array[WeaponPoses.Hold] = [WeaponPoses.Hold.FREE, WeaponPoses.Hold.TWO_HAND]
const GLOW_SCENE: PackedScene = preload("res://features/player/hand_glow.tscn")
## How bright the hand is when a tap leaves it and at the top of the charge (HandGlow, 0 to 1).
const FULL_GLOW: Vector2 = Vector2(0.55, 1.0)
## Its light and its sparks, against those of the great spells (HandGlow.strength).
const GLOW_STRENGTH: float = 0.25
const FACE_SECONDS: float = 0.25
## How far (m) the enemy the body turns to by itself can be.
const TURN_REACH: float = 7.0
## The camera feels a level reached this much (0 to 1).
const LEVEL_KICK: float = 0.12
## Slower than this (m/s) he is standing, and the body steps into the cast.
const STANDING_PACE: float = 0.3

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
## What a tap goes back to when a conjured weapon is undone (forget).
var _picked_before: QuickSpell
## The gesture of this cast, and the coil its charge is held in.
var _gesture: QuickGesture
var _held_clip: StringName = &""

var _casting: QuickSpell
var _seconds: float = 0.0
var _strike_at: float = 0.0
## Where the step into the cast goes: not the front of the body, that is still turning.
var _step_way: Vector3 = Vector3.ZERO
var _has_struck: bool = false
var _is_charging: bool = false
var _ask_left: float = 0.0
## The button that holds the spell of now, or the one asked for: none, a tap.
var _held_action: StringName = &""
var _casts: int = 0
var _rest_seconds: float = INF
var _air_hangs_left: int = AIR_HANGS
var _glow: HandGlow
var _signs: ChargeSigns = ChargeSigns.new()


func _ready() -> void:
	picked = spells[0]
	_picked_before = spells[0]
	# Before the controller: the blow asked with the cast comes out on the same step it ends.
	process_physics_priority = player.process_physics_priority - 1
	wheel.tapped.connect(ask)
	fighter.move_started.connect(_on_blow_started)
	dodge.rolled.connect(drop)
	stagger.staggered.connect(_on_staggered.unbind(1))
	_glow = GLOW_SCENE.instantiate()
	_glow.strength = GLOW_STRENGTH
	add_child(_glow)
	add_child(_signs)
	model.posed.connect(_follow_hand)
	_loop_charges()


## Before the fighter: the right button of a held spell is not a kick.
func _input(event: InputEvent) -> void:
	if _is_charging and event.is_action_pressed(CANCEL_ACTION):
		give_up()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		ask(ACTION)


func _process(delta: float) -> void:
	if _signs.is_on() and _casting != null:
		_signs.follow(_casting.hand_point(), player.global_position, delta)


func _physics_process(delta: float) -> void:
	if player.is_on_floor():
		_air_hangs_left = AIR_HANGS

	if HitFreeze.is_held(player):
		return

	_ask_left = maxf(_ask_left - UnarmedFighter.AttackWindows.elapsed(delta), 0.0)
	_rest_seconds += delta

	if _casting != null:
		_advance(delta)

	if _ask_left > 0.0 and _can_begin():
		_begin()


func pick(spell: QuickSpell) -> void:
	picked = spell

	if not spell is ConjuredWeapon:
		_picked_before = spell


## The weapon was undone: only the wheel calls it again, not a tap.
func forget(spell: QuickSpell) -> void:
	if picked == spell:
		picked = _picked_before


## Asks for a cast: now, or as soon as the body can in the next moment. While `held` (an action) is
## down the spell stays in the hand and charges.
func ask(held: StringName = &"") -> void:
	if _can_begin() and picked.comes_out():
		return

	_ask_left = fighter.windows.buffer_seconds()

	if _can_begin():
		_held_action = held
		_begin()
	elif not _is_charging:
		_held_action = held


func is_casting() -> bool:
	return _casting != null


func is_casting_of(spell: QuickSpell) -> bool:
	return _casting == spell


## The hand is on its way and nothing left it yet.
func is_winding_up() -> bool:
	return _casting != null and not _has_struck


## How far (0 to 1) the gesture is from the spell leaving the hand.
func wind_up_share() -> float:
	return _seconds / _strike_at if is_winding_up() else 0.0


func is_charging() -> bool:
	return _is_charging


## The cast ends here (a roll, a hit, a blow): what already left the hand goes on by itself.
func drop() -> void:
	_ask_left = 0.0
	_stop_charge()

	if _casting == null:
		return

	if not _has_struck:
		_glow.clear()
		_casting.on_dropped()

	_casting = null
	fighter.is_casting = false


## The spell in the hand goes out, nothing spent.
func give_up() -> void:
	caster.give_body_up()
	drop()


func _advance(delta: float) -> void:
	_seconds += delta

	if not _is_free():
		give_up()

		return

	if _is_charging:
		_charge(delta)

		return

	if not _has_struck:
		_glow.set_charge(FULL_GLOW.x * _seconds / _strike_at)
		_step_in(delta)

		if _seconds >= _strike_at:
			_strike_or_hold()

	if _seconds >= _gesture.seconds:
		drop()


## The body steps into the cast (QuickGesture.strode), only when he was standing.
func _step_in(delta: float) -> void:
	var now: float = clampf(_seconds / _strike_at, 0.0, 1.0)
	var before: float = maxf(now - delta / _strike_at, 0.0)
	var metres: float = _gesture.strode(now) - _gesture.strode(before)
	var foe: Node3D = _casting.aim_body
	var pace: Vector2 = Vector2(player.velocity.x, player.velocity.z)
	var hit: KinematicCollision3D

	metres *= _gesture.step_metres if _gesture.step_metres >= 0.0 else _casting.numbers.step_metres

	if _gesture.keeps_off > 0.0 and is_instance_valid(foe):
		var away: Vector3 = foe.global_position - player.global_position

		metres = minf(metres, Vector2(away.x, away.z).length() - _gesture.keeps_off)

	if metres <= 0.0 or not player.is_on_floor() or pace.length() > STANDING_PACE:
		return

	hit = player.move_and_collide(_step_way * metres)

	# The ground he stands on counts as a touch: the rest of the step slides along it.
	if hit != null:
		player.move_and_collide(hit.get_remainder().slide(hit.get_normal()))


## The hand is out: a button still down keeps the spell in it (with only the first level open too,
## it waits for the button to come up).
func _strike_or_hold() -> void:
	if _casting.level > 1 or not _is_key_held():
		_strike()

		return

	_is_charging = true
	_casting.held_seconds = _seconds
	_hold_body()
	_signs.begin(_casting)
	wheel.show_charge(_casting)


func _charge(delta: float) -> void:
	var before: int = _casting.level_now()
	var level: int

	if wheel.is_busy():
		give_up()

		return

	# At the top of what he can reach it waits, ready.
	_casting.held_seconds = _casting.hold_to(
		minf(_casting.held_seconds + delta, _casting.numbers.at(_casting.top).charge_seconds + 0.05)
	)
	level = _casting.level_now()
	_glow.set_charge(lerpf(FULL_GLOW.x, FULL_GLOW.y, _casting.charge_ratio()))

	if level > before:
		_casting.level = level

		if _coil() != _held_clip:
			_hold_body()

		_casting.level = 1
		_signs.reach(level)
		caster.jolt(LEVEL_KICK * level)
		level_reached.emit(_casting, level)

	if not _is_key_held():
		_let_go(level)


## The button came up: the gesture of the level reached, and the spell leaves with it.
func _let_go(level: int) -> void:
	_stop_charge()
	_casting.level = level
	_seconds = 0.0
	_throw_hand()


func _stop_charge() -> void:
	if not _is_charging:
		return

	_is_charging = false
	_signs.end()
	wheel.hide_charge()


func _can_begin() -> bool:
	var is_hand_free: bool = _casting == null and caster.can_chain()
	var is_chaining: bool = _casting != null and _has_struck and _seconds >= _gesture.chain_seconds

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

	_casts = _casts + 1 if _rest_seconds <= CHAIN_MEMORY else 0
	_ask_left = 0.0
	_casting = picked
	_casting.level = 1
	_casting.held_seconds = 0.0
	_casting.top = _top_level(numbers)
	_casting.step = _casts % picked.chain_length
	_seconds = 0.0
	_rest_seconds = 0.0
	_has_struck = false
	_is_charging = false
	fighter.cancel()
	fighter.is_casting = true
	_turn_to(_foe_ahead())
	# A conjured weapon shows its own power: a ball of fire over the fist would hide it.
	_glow.visible = _casting.lights_hand
	_glow.set_element(numbers.ramp, numbers.color, not _casting.has_own_hands)
	_glow.ignite()
	_throw_hand()
	_follow_hand()
	cast_started.emit(_casting)


## The gesture that throws the spell, and when in it the spell leaves the hand.
func _throw_hand() -> void:
	_casting.on_thrown()
	_gesture = _casting.gesture()
	_strike_at = _gesture.strike_seconds
	caster.flick(_casting, _suited(_gesture.clip), _strike_at, _gesture.seconds)


func _hold_body() -> void:
	_held_clip = _coil()
	caster.hold(_casting, _suited(_held_clip))


func _coil() -> StringName:
	var coils: Array[StringName] = _casting.charge_clips()

	return coils[mini(_casting.level, coils.size()) - 1]


## The highest level the hero knows and pays for now.
func _top_level(numbers: QuickSpellNumbers) -> int:
	var combat: PlayerCombat = player.get_node_or_null(^"PlayerCombat") as PlayerCombat
	var known: int = numbers.level_count()

	if combat != null:
		known = numbers.unlocked_by(combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE))

	return clampi(mini(known, numbers.paid_by(vitals.value(Vitals.Pool.MANA))), 1, known)


## With nobody locked, who stands in front of him, in the cone where a blow finds its enemy.
func _foe_ahead() -> Node3D:
	if picked.is_free_aimed:
		return null

	return SoftAim.nearest(player, _look_way(), TURN_REACH)


func _turn_to(foe: Node3D) -> void:
	var way: Vector3 = _look_way()

	if foe != null:
		way = foe.global_position - player.global_position

	_step_way = Vector3(way.x, 0.0, way.z).normalized()
	caster.turn_to(foe)


func _look_way() -> Vector3:
	var camera: PlayerCamera = caster.camera
	var way: Vector3 = -camera.get_look_basis().z if camera != null else model.global_basis.z

	return Vector3(way.x, 0.0, way.z).normalized()


## The clip for a full or an empty left hand.
func _suited(clip: StringName) -> StringName:
	if _casting.has_own_hands:
		return clip

	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands
	var is_empty: bool = hands == null or not hands.is_armed() or hands.hold() in EMPTY_HOLDS

	return StringName(String(clip) + EMPTY_SUFFIX) if is_empty else clip


func _strike() -> void:
	_has_struck = true
	_rest_seconds = 0.0
	fighter.is_casting = false

	if not player.is_on_floor() and _air_hangs_left > 0:
		_air_hangs_left -= 1
		player.velocity.y = maxf(player.velocity.y, _casting.numbers.air_lift)

	vitals.spend(Vitals.Pool.MANA, _casting.mana_due())
	model.show_expression(FaceAnimator.Mood.EFFORT, FACE_SECONDS)
	_glow.discharge()
	_casting.strike()
	cast_struck.emit(_casting)


func _on_staggered() -> void:
	if is_winding_up() and not _is_charging and _casting.level > 1:
		_strike()

	drop()


## A blow took the body: the gesture lets go of it at once, with no way back in between.
func _on_blow_started(_move: UnarmedFighter.Move) -> void:
	if _casting == null:
		return

	caster.hand_over()
	drop()


func _is_key_held() -> bool:
	return not _held_action.is_empty() and Input.is_action_pressed(_held_action)


func _follow_hand() -> void:
	if _glow.is_awake() and _casting != null:
		_glow.global_position = _casting.hand_point()
	elif _glow.is_awake():
		_glow.global_position = model.hand_point(QuickSpell.HAND)


## The coil is held as long as the button is: its clip goes round.
func _loop_charges() -> void:
	for spell in spells:
		for coil in spell.charge_clips():
			for suffix: String in ["", EMPTY_SUFFIX]:
				var clip: StringName = StringName(String(coil) + suffix)

				if model._animation_player.has_animation(clip):
					model._animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
