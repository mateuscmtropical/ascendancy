class_name HangingIce
extends Node3D
## Um cacho de gelo pendurado no teto da toca da Frostmane. Quem passa embaixo o solta: ele range e
## treme, o anel cresce no chão (WarnRing), e cai em quem estiver ali, lobo ou herói. Um golpe de
## longe também o derruba, na cabeça de quem se quiser. Cresce de novo com o herói longe dele.
## Referência: os pingentes que caem das cavernas geladas do Breath of the Wild. Números do Claude.

signal fallen

enum State { HANGING, CREAKING, FALLING, GONE }

const PIECE: String = "icicles"
const SHARD: String = "ice_shard"
const RADIUS: float = 1.6
## Quem chega a isto do ponto embaixo dele o solta.
const TRIP: float = 1.3
const CREAK_SECONDS: float = 0.75
## Derrubado por um golpe, quase não range.
const KNOCKED_SECONDS: float = 0.15
const FALL_GRAVITY: float = 26.0
const ENERGY: float = 30.0
const SHAKE: float = 0.07
const SHAKE_RATE: float = 47.0
const HIT_REACH: float = 1.6
const LEAST_ENERGY: float = 8.0
const REGROW_SECONDS: float = 25.0
const REGROW_AWAY: float = 12.0
const GROW_SECONDS: float = 3.0
const DUST_HEIGHT: float = 1.4
const CRACK: AudioStream = preload("res://art/audio/break_stone.tres")

var prey: Node3D
## (x, z) -> altura do chão no mundo.
var ground: Callable
var state: State = State.HANGING

var _shard: Mesh
var _ice: MeshInstance3D = MeshInstance3D.new()
var _clock: float = 0.0
var _creak: float = CREAK_SECONDS
var _speed: float = 0.0
## Do teto ao chão.
var _drop: float = 0.0
## Quem o derrubou com um golpe: a queda é obra dele.
var _striker: Node3D


static func make(kit: DungeonKit, floor_at: Callable) -> HangingIce:
	var ice: HangingIce = HangingIce.new()

	ice.name = "HangingIce"
	ice.ground = floor_at
	ice._ice.mesh = kit.mesh_of(PIECE)
	ice._shard = kit.mesh_of(SHARD)
	ice.add_child(ice._ice)

	return ice


func _ready() -> void:
	_drop = global_position.y - float(ground.call(global_position.x, global_position.z))
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(prey):
		return

	_clock += delta

	match state:
		State.HANGING:
			if _is_under(prey):
				_loosen(CREAK_SECONDS, null)
		State.CREAKING:
			_ice.position = (
				Vector3(sin(_clock * SHAKE_RATE), 0.0, cos(_clock * SHAKE_RATE * 1.3)) * SHAKE
			)

			if _clock >= _creak:
				state = State.FALLING
		State.FALLING:
			_fall(delta)
		State.GONE:
			if _clock >= REGROW_SECONDS and _distance_to(prey) >= REGROW_AWAY:
				restore()
				_grow()


func restore() -> void:
	state = State.HANGING
	_clock = 0.0
	_speed = 0.0
	_striker = null
	_ice.position = Vector3.ZERO
	_ice.scale = Vector3.ONE
	_ice.visible = true


## A ponta fica até uns 2 m abaixo do teto.
func take_world_impact(impact: Impact, context: Node3D) -> void:
	var middle: Vector3 = global_position + Vector3.DOWN * 0.8
	var gap: float = impact.nearest_point_to(middle).distance_to(middle)

	if state != State.HANGING or context is HangingIce or impact.energy < LEAST_ENERGY:
		return

	if gap <= impact.radius + HIT_REACH:
		_loosen(KNOCKED_SECONDS, context)


func _is_under(body: Node3D) -> bool:
	var point: Vector3 = body.global_position
	var here: Vector3 = global_position
	var rise: float = point.y - (here.y - _drop)

	if rise <= -1.5 or rise >= 3.0:
		return false

	return Vector2(point.x - here.x, point.z - here.z).length() <= TRIP


func _distance_to(body: Node3D) -> float:
	var offset: Vector3 = body.global_position - global_position

	return Vector2(offset.x, offset.z).length()


func _loosen(seconds: float, striker: Node3D) -> void:
	var fall_seconds: float = sqrt(2.0 * _drop / FALL_GRAVITY)

	state = State.CREAKING
	_clock = 0.0
	_creak = seconds
	_striker = striker
	WarnRing.lay(self, _spot(), RADIUS, seconds + fall_seconds)
	Destruction.play_sound_at(Destruction.HIT_STONE, global_position, 90.0, self).pitch_scale = 1.9


func _fall(delta: float) -> void:
	_speed += FALL_GRAVITY * delta
	_ice.position.y -= _speed * delta

	if _ice.position.y <= -_drop + 1.0:
		_shatter()


func _shatter() -> void:
	state = State.GONE
	_clock = 0.0
	_ice.visible = false
	Destruction.strike(
		Impact.new(_spot() + Vector3.UP * 0.9, Vector3.UP, RADIUS, ENERGY),
		_striker if is_instance_valid(_striker) else self
	)
	Destruction.play_sound_at(CRACK, _spot(), 400.0, self).pitch_scale = 1.6
	StaveBurst.fling(get_parent(), _shard, _spot() + Vector3.UP * 0.5, Vector3.ZERO, 0.5)
	FallDust.burst(get_parent(), _spot(), DUST_HEIGHT)
	fallen.emit()


func _grow() -> void:
	_ice.scale = Vector3.ONE * 0.02
	create_tween().tween_property(_ice, "scale", Vector3.ONE, GROW_SECONDS)


func _spot() -> Vector3:
	return global_position + Vector3.DOWN * _drop
