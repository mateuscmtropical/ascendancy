class_name PlayerStagger
extends Node
## The player taking a blow that passed: the whole body plays the hit clip and is pushed back along
## the blow, and for an instant it can neither strike nor roll (the price of being hit). With it
## come a short hit stop, a camera shake and red at the edges of the screen (HurtFlash). A blow of
## HEAVY_HEALTH_SHARE of the health bar or more holds longer and pushes farther. While another
## owner moves the body (roll, mount, flight) only the stop, the shake and the red happen.
## A blow the raised shield held (hold) is felt too: a shorter stop, a lighter shake, sparks on the
## shield, and the feet slide back a little with the guard still up and nothing cancelled.
## A scratch too small to stagger (graze) still shows: the red edges and a light shake, nothing
## cancelled (a 5-damage bite used to leave no sign on the screen, report of 2026-12-09, A14).

signal staggered(is_heavy: bool)

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const LIGHT_SECONDS: float = 0.25
const HEAVY_SECONDS: float = 0.5
const HEAVY_HEALTH_SHARE: float = 0.25
const LIGHT_RECOIL: float = 0.3
const HEAVY_RECOIL: float = 0.6
const HIT_STOP_SECONDS: float = 0.085
## How far the trunk goes (HitBend) for each: a light blow is 1.
const HEAVY_BEND: float = 1.6
const GUARD_BEND: float = 0.45
const GRAZE_BEND: float = 0.35
const FALL_GRAVITY: float = 20.0
const UNARMED_CLIP: StringName = &"melee/Hit"
const GUARD_SECONDS: float = 0.15
const GUARD_RECOIL: float = 0.3
## An attack pressed behind the shield comes out when this part of the slide is still to go.
const GUARD_ANSWER_SHARE: float = 0.34
const GUARD_HIT_STOP_SECONDS: float = 0.09
## Where the blow meets the shield, from the feet: the burst of a blow caught on a shield
## (HitSparks; the dissolve's little squares read as a white bubble, review of 13/12).
const GUARD_SPARK_SPOT: Vector3 = Vector3(0.0, 1.15, 0.45)

@export var player: PlayerController
@export var model: CharacterModel
@export var fighter: UnarmedFighter
@export var vitals: Vitals
@export var dodge: PlayerDodge
@export var camera: PlayerCamera
@export var flash: HurtFlash

var _seconds: float = 0.0
var _seconds_left: float = 0.0
var _recoil: float = 0.0
var _direction: Vector3 = Vector3.ZERO
var _is_guard_slide: bool = false


func _ready() -> void:
	process_physics_priority = player.process_physics_priority - 1
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var is_sliding: bool = _seconds_left > 0.0 and not HitFreeze.is_held(player)

	# The slide of a held blow does not eat the time of a press: it used to expire before the end.
	if not (is_sliding and _is_guard_slide):
		fighter.advance(delta, true)

	if not is_sliding:
		return

	if _is_answering():
		_release()
	else:
		_slide(delta)


func is_staggered() -> bool:
	return _seconds_left > 0.0 and not _is_guard_slide


## The raised shield held a blow that travels along blow_direction.
func hold(blow_direction: Vector3, author: Node = null) -> void:
	var spot: Vector3 = model.global_transform * GUARD_SPARK_SPOT
	var flat: Vector3 = Vector3(blow_direction.x, 0.0, blow_direction.z).normalized()
	var has_other_owner: bool = dodge.is_rolling() or player.is_riding() or player.is_flying

	camera.impulse.strike(blow_direction, TUNING.throw_guard, GUARD_HIT_STOP_SECONDS)
	HitSparks.burst(player.get_parent(), spot, blow_direction, true)
	BlowSounds.play(
		player.get_parent(),
		KeepSounds.pick(author, "guard", BlowSounds.GUARD),
		spot,
		BlowSounds.GUARD_VOLUME_DB
	)

	if has_other_owner or _seconds_left > 0.0 or flat.is_zero_approx():
		return

	_bend(flat, GUARD_BEND)
	_direction = flat
	_seconds = GUARD_SECONDS
	_seconds_left = _seconds
	_recoil = GUARD_RECOIL
	_is_guard_slide = true
	player.set_physics_process(false)
	set_physics_process(true)


## A scratch got through: seen and felt, but the body keeps doing what it was doing.
func graze(blow_direction: Vector3, author: Node = null) -> void:
	camera.impulse.strike(blow_direction, TUNING.throw_graze, 0.0)
	flash.flash(false, HurtFlash.GRAZE_SHARE)

	if player != null and player.get_parent() != null:
		BlowSounds.play(
			player.get_parent(),
			KeepSounds.pick(author, "flesh", BlowSounds.BLUNT_FLESH),
			player.global_position + Vector3.UP,
			BlowSounds.GRAZE_VOLUME_DB
		)

	if not (dodge.is_rolling() or player.is_riding() or player.is_flying):
		_bend(blow_direction, GRAZE_BEND)


## A blow of damage that travels along blow_direction got through.
func start(damage: float, blow_direction: Vector3, author: Node = null) -> void:
	var is_heavy: bool = damage >= vitals.maximum(Vitals.Pool.HEALTH) * HEAVY_HEALTH_SHARE
	var flat: Vector3 = Vector3(blow_direction.x, 0.0, blow_direction.z).normalized()
	var has_other_owner: bool = dodge.is_rolling() or player.is_riding() or player.is_flying

	camera.impulse.strike(
		blow_direction,
		TUNING.throw_hurt * (TUNING.throw_hurt_heavy_scale if is_heavy else 1.0),
		HIT_STOP_SECONDS
	)
	flash.flash(is_heavy)
	BlowSounds.play(
		player.get_parent(),
		KeepSounds.pick(
			author,
			"heavy" if is_heavy else "flesh",
			BlowSounds.CUT_HEAVY if is_heavy else BlowSounds.BLUNT_FLESH
		),
		player.global_position + Vector3.UP,
		BlowSounds.HERO_HURT_VOLUME_DB
	)
	staggered.emit(is_heavy)

	if has_other_owner:
		return

	# A blow straight from above has no side: the body gives way backwards.
	_direction = -model.global_basis.z if flat.is_zero_approx() else flat
	_seconds = HEAVY_SECONDS if is_heavy else LIGHT_SECONDS
	_seconds_left = _seconds
	_recoil = HEAVY_RECOIL if is_heavy else LIGHT_RECOIL
	_is_guard_slide = false
	_bend(_direction, HEAVY_BEND if is_heavy else 1.0)
	fighter.cancel()
	fighter.is_staggered = true
	player.set_physics_process(false)
	set_physics_process(true)
	model.stop_upper_body()
	model.play_animation(_clip(), 1.0, model.hit_blend)


## Something else takes the body during a stagger or guard slide (dash, door, fall): it ends here
## without keeping physics ownership or re-enabling PlayerController under the new owner.
func cut_short() -> void:
	if _seconds_left <= 0.0 and not is_physics_processing() and not fighter.is_staggered:
		return

	_seconds_left = 0.0
	_is_guard_slide = false
	set_physics_process(false)
	fighter.is_staggered = false
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	if not dodge.is_rolling():
		player.set_physics_process(true)


func _bend(way: Vector3, strength: float) -> void:
	HeroFeet.of(model).hit.take(way, strength, model.global_basis.orthonormalized())


## Fast at first, braking to a stop: the share of the recoil covered at this share of the time.
static func covered_at(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)

	return 1.0 - left * left


## An attack waits behind the shield and the slide has little left.
func _is_answering() -> bool:
	return (
		_is_guard_slide
		and _seconds_left <= _seconds * GUARD_ANSWER_SHARE
		and fighter.windows.has_attack_waiting(fighter)
	)


func _slide(delta: float) -> void:
	var before: float = covered_at(1.0 - _seconds_left / _seconds)
	var fall: float = player.velocity.y - FALL_GRAVITY * delta
	var speed: float

	_seconds_left -= delta
	speed = (covered_at(1.0 - _seconds_left / _seconds) - before) * _recoil / delta
	player.velocity = _direction * speed + Vector3.UP * (0.0 if player.is_on_floor() else fall)

	if player.is_on_floor():
		player.climb_step(player.velocity * delta)

	player.move_and_slide()

	if _seconds_left <= 0.0:
		_release()


func _release() -> void:
	var was_guard_slide: bool = _is_guard_slide

	_seconds_left = 0.0
	_is_guard_slide = false
	set_physics_process(false)
	fighter.is_staggered = false
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	if not dodge.is_rolling():
		player.set_physics_process(true)

	# A second blow killed in the meantime: the fall keeps the body. The guard never left its pose.
	if not vitals.is_dead() and not was_guard_slide and not dodge.is_rolling():
		player.replay_stance()


func _clip() -> StringName:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands
	var is_armed: bool = hands != null and hands.is_armed()

	return hands.hit_clip() if is_armed else UNARMED_CLIP
