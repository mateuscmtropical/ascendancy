class_name HeavyFall
extends Node
## What a blow far too heavy for him does to who takes it, past the damage: he gives way under it
## (HeavyBuckle), is dragged over the ground and left open, and the last blow of the chain throws
## him on his back there and then. He lies there for a moment and gets up: his own death played to
## the ground and then back. Bosses are not thrown.

## How far he bends (rad) and how long he is left open (s) by a blow that does not throw him.
const LEAN: float = 0.62
## Of each blow: how far he doubles over (rad, below 0 he is arched back) and how far it turns him.
const GIVES: Dictionary[EclipseBlows.Blow, Vector2] = {
	EclipseBlows.Blow.CLEAVE: Vector2(1.45, 0.5),
	EclipseBlows.Blow.REAP: Vector2(1.0, -1.25),
	EclipseBlows.Blow.RISE: Vector2(-1.0, 0.45),
}
## How much of LEAN is left to who gives way by himself.
const STIFF: float = 0.35
## How long the blow drags him (s).
const DRAG_SECONDS: float = 0.5
const OPEN_SECONDS: float = 0.95
## How fast he goes down, how long he lies (s) and how fast he gets up.
const DOWN_SPEED: float = 1.3
## He is already falling when it is seen: from this long before his back meets the ground (s).
const FALLS: float = 0.24
const LIES: float = 0.45
const UP_SPEED: float = 1.5
## This far from its ends (s) the clip is taken as over.
const NEARLY: float = 0.04
## He is held for this long at a time (s) until he is up.
const HELD: float = 0.15

var _body: CreatureBody
var _player: AnimationPlayer
var _clip: StringName
var _length: float = 0.0
var _lying: float = 0.0
var _is_rising: bool = false


## way: that of the blow, in the world. is_thrown: he goes down.
static func take(
	creature: Creature,
	way: Vector3,
	is_thrown: bool,
	blow: EclipseBlows.Blow = EclipseBlows.Blow.CLEAVE
) -> void:
	if creature is Boss or creature.vitals.is_dead() or ArmorGuard.keeps_turn(creature):
		return

	var body: CreatureBody = creature._body

	if CreatureFlinch.is_down(body._animation_player):
		return

	_drag(creature)

	if is_thrown and not body.death_clips().is_empty():
		var fall: HeavyFall = HeavyFall.new()

		creature.add_child(fall)
		fall._throw_down(creature)

		return

	var buckle: HeavyBuckle = HeavyBuckle.of(creature)
	var gives: Vector2 = GIVES.get(blow, GIVES[EclipseBlows.Blow.CLEAVE])

	if buckle != null:
		buckle.give_way(way, gives.x, gives.y)

	creature._stagger(false, OPEN_SECONDS)
	body._flinch(
		creature.global_basis.inverse() * way,
		LEAN * (1.0 if buckle == null else STIFF) / CreatureFlinch.LEAN_BY_SPECIES[creature.species]
	)


## The push that is already on its way takes longer: he is dragged, not hopped.
static func _drag(creature: Creature) -> void:
	var body: CreatureBody = creature._body

	if body._push_tween == null or body.position.is_zero_approx():
		return

	body._push_tween.kill()
	body._push_tween = body.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	body._push_tween.tween_property(body, ^"position", Vector3.ZERO, DRAG_SECONDS)
	CreatureFlinch.hold_throw(body._push_tween, HitFreeze.is_held(creature))


func _throw_down(creature: Creature) -> void:
	_body = creature._body
	_player = _body._animation_player
	_clip = _body.death_clips()[0]
	_length = _player.get_animation(_clip).length
	creature._stagger(false, _length / DOWN_SPEED + LIES + _length / UP_SPEED)
	_player.set_meta(CreatureFlinch.DOWN, true)
	_player.speed_scale = 1.0
	_fall_at_once()
	_body._raise_dust_at(FALLS / DOWN_SPEED)


## The stop of the blow may already hold his pose: it is the fall that it has to hold.
func _fall_at_once() -> void:
	var was_active: bool = _player.active

	_player.active = true
	_player.play(_clip, 0.0, DOWN_SPEED)
	_player.seek(maxf(FallDust.thud_seconds(_player.get_animation(_clip)) - FALLS, 0.0), true)
	_player.advance(0.0)
	_player.active = was_active


func _process(delta: float) -> void:
	var creature: Creature = _body.get_parent() as Creature

	# Who dies on the ground stays there: his death goes on from where he lies.
	if creature.vitals.is_dead():
		queue_free()

		return

	# The end of the clip gives the body back to the gait: not yet.
	_body._is_busy = true
	# A lighter stagger, of the fire that eats him, would send him walking on his back.
	creature._stun = maxf(creature._stun, HELD)

	if _is_rising:
		if not _player.is_playing() or _player.current_animation_position <= NEARLY:
			_stand()
	elif not _player.is_playing() or _player.current_animation_position >= _length - NEARLY:
		_lying += delta

		if _lying >= LIES:
			_is_rising = true
			_player.play(_clip, -1.0, -UP_SPEED, true)


func _stand() -> void:
	_player.remove_meta(CreatureFlinch.DOWN)
	_body._is_busy = false
	queue_free()
