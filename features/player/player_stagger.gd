class_name PlayerStagger
extends Node
## The player taking a blow that passed: the whole body plays the hit clip and is pushed back along
## the blow, and for an instant it can neither strike nor roll (the price of being hit). With it
## come a short hit stop, a camera shake and red at the edges of the screen (HurtFlash). A blow of
## HEAVY_HEALTH_SHARE of the health bar or more holds longer and pushes farther. While another
## owner moves the body (roll, mount, flight) only the stop, the shake and the red happen.
## A blow the raised shield held (hold) is felt too: a shorter stop, a lighter shake, sparks on the
## shield, and the feet slide back a little with the guard still up and nothing cancelled.

signal staggered(is_heavy: bool)

const LIGHT_SECONDS: float = 0.25
const HEAVY_SECONDS: float = 0.5
const HEAVY_HEALTH_SHARE: float = 0.25
const LIGHT_RECOIL: float = 0.3
const HEAVY_RECOIL: float = 0.6
const HIT_STOP_SECONDS: float = 0.08
const LIGHT_SHAKE: float = 0.3
const HEAVY_SHAKE: float = 0.5
const FALL_GRAVITY: float = 20.0
const BLEND_SECONDS: float = 0.06
const UNARMED_CLIP: StringName = &"melee/Hit"
const GUARD_SECONDS: float = 0.15
const GUARD_RECOIL: float = 0.3
const GUARD_HIT_STOP_SECONDS: float = 0.05
const GUARD_SHAKE: float = 0.15
## Sparks where the blow met the shield: how many, how long, and where from the feet.
const GUARD_SPARKS: int = 14
const GUARD_SPARK_SECONDS: float = 0.35
const GUARD_SPARK_SPOT: Vector3 = Vector3(0.0, 1.15, 0.45)
## The shield arm gives on the held blow: the bandit's Shield_Hit clip on the trunk, from its raised
## guard (frame 2) through the arm pulled in (frame 4); the release blends back to Blocking.
const GUARD_HIT_CLIP: StringName = &"melee/Shield_Hit"
const GUARD_HIT_FROM_SECONDS: float = 2.0 / 30.0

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


func _physics_process(delta: float) -> void:
	if _seconds_left > 0.0:
		_slide(delta)


func is_staggered() -> bool:
	return _seconds_left > 0.0 and not _is_guard_slide


## The raised shield held a blow that travels along blow_direction.
func hold(blow_direction: Vector3) -> void:
	var flat: Vector3 = Vector3(blow_direction.x, 0.0, blow_direction.z).normalized()
	var has_other_owner: bool = dodge.is_rolling() or player.is_riding() or player.is_flying

	HitStop.stop(get_tree(), GUARD_HIT_STOP_SECONDS)
	camera.shake(GUARD_SHAKE)
	CreatureVanish.spark_at(
		player, model.global_transform * GUARD_SPARK_SPOT, GUARD_SPARKS, GUARD_SPARK_SECONDS
	)

	if has_other_owner or _seconds_left > 0.0 or flat.is_zero_approx():
		return

	_direction = flat
	_seconds = GUARD_SECONDS
	_seconds_left = _seconds
	_recoil = GUARD_RECOIL
	_is_guard_slide = true
	player.set_physics_process(false)

	if model.current_animation() == WeaponPoses.BLOCK_ANIMATION:
		model.play_upper_body(GUARD_HIT_CLIP, 1.0, BLEND_SECONDS, GUARD_HIT_FROM_SECONDS)


## A blow of damage that travels along blow_direction got through.
func start(damage: float, blow_direction: Vector3) -> void:
	var is_heavy: bool = damage >= vitals.maximum(Vitals.Pool.HEALTH) * HEAVY_HEALTH_SHARE
	var flat: Vector3 = Vector3(blow_direction.x, 0.0, blow_direction.z).normalized()
	var has_other_owner: bool = dodge.is_rolling() or player.is_riding() or player.is_flying

	HitStop.stop(get_tree(), HIT_STOP_SECONDS)
	camera.shake(HEAVY_SHAKE if is_heavy else LIGHT_SHAKE)
	flash.flash(is_heavy)
	staggered.emit(is_heavy)

	if has_other_owner:
		return

	# A blow straight from above has no side: the body gives way backwards.
	_direction = -model.global_basis.z if flat.is_zero_approx() else flat
	_seconds = HEAVY_SECONDS if is_heavy else LIGHT_SECONDS
	_seconds_left = _seconds
	_recoil = HEAVY_RECOIL if is_heavy else LIGHT_RECOIL
	_is_guard_slide = false
	fighter.cancel()
	fighter.is_staggered = true
	player.set_physics_process(false)
	model.stop_upper_body()
	model.play_animation(_clip(), 1.0, BLEND_SECONDS)


## Fast at first, braking to a stop: the share of the recoil covered at this share of the time.
static func covered_at(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)

	return 1.0 - left * left


func _slide(delta: float) -> void:
	var before: float = covered_at(1.0 - _seconds_left / _seconds)
	var fall: float = player.velocity.y - FALL_GRAVITY * delta
	var speed: float

	_seconds_left -= delta
	speed = (covered_at(1.0 - _seconds_left / _seconds) - before) * _recoil / delta
	player.velocity = _direction * speed + Vector3.UP * (0.0 if player.is_on_floor() else fall)
	player.move_and_slide()

	if _seconds_left <= 0.0:
		_release()


func _release() -> void:
	var was_guard_slide: bool = _is_guard_slide

	_seconds_left = 0.0
	_is_guard_slide = false
	fighter.is_staggered = false
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	player.set_physics_process(true)

	if was_guard_slide and model.is_upper_body_playing(GUARD_HIT_CLIP):
		model.stop_upper_body()

	# A second blow killed in the meantime: the fall keeps the body. The guard never left its pose.
	if not vitals.is_dead() and not was_guard_slide:
		player.replay_stance()


func _clip() -> StringName:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands
	var is_armed: bool = hands != null and hands.is_armed()

	return WeaponPoses.HIT_BY_HOLD[hands.hold()] if is_armed else UNARMED_CLIP
