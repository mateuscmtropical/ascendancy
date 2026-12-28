class_name HeavyFall
extends Node
## What a blow far too heavy for him does to who takes it, past the damage: he is bent right back
## and left open, and the last blow of the chain throws him on his back. He lies there for a moment
## and gets up: his own death played to the ground and then back. Bosses are not thrown.

## How far he bends (rad) and how long he is left open (s) by a blow that does not throw him.
const LEAN: float = 0.62
const OPEN_SECONDS: float = 0.95
## How fast he goes down, how long he lies (s) and how fast he gets up.
const DOWN_SPEED: float = 1.9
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
static func take(creature: Creature, way: Vector3, is_thrown: bool) -> void:
	if creature is Boss or creature.vitals.is_dead():
		return

	var body: CreatureBody = creature._body

	if CreatureFlinch.is_down(body._animation_player):
		return

	if is_thrown and not body.death_clips().is_empty():
		var fall: HeavyFall = HeavyFall.new()

		creature.add_child(fall)
		fall._throw_down(creature)

		return

	creature._stagger(false, OPEN_SECONDS)
	body._flinch(
		creature.global_basis.inverse() * way,
		LEAN / CreatureFlinch.LEAN_BY_SPECIES[creature.species]
	)


func _throw_down(creature: Creature) -> void:
	_body = creature._body
	_player = _body._animation_player
	_clip = _body.death_clips()[0]
	_length = _player.get_animation(_clip).length
	creature._stagger(false, _length / DOWN_SPEED + LIES + _length / UP_SPEED)
	_player.set_meta(CreatureFlinch.DOWN, true)
	_player.speed_scale = 1.0
	_player.play(_clip, CreatureFlinch.OUT_SECONDS, DOWN_SPEED)
	_body._raise_dust_at(FallDust.thud_seconds(_player.get_animation(_clip)) / DOWN_SPEED)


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
