class_name RoadBeast
extends Node3D
## Um bicho que vai com os viajantes: as vacas do boiadeiro, o cavalo do mensageiro, a mula
## (RoadMule). Vai aonde o grupo manda, no passo do clipe, e espera quem está na frente dele.
## Números do Claude.

const WALK: StringName = &"WalkSlow"
const RUN: StringName = &"Run"
const IDLE: StringName = &"Idle"
## Metros por segundo do passo de cada clipe, no tamanho do modelo (CreatureStride).
const CLIP_SPEEDS: Dictionary[StringName, float] = {WALK: 0.65, RUN: 5.2}
## Daqui para cima entra no galope (ref: horse-gait-hologram.mp4), sem acelerar WalkSlow demais.
const GALLOP: float = 2.6
const PACE_RANGE: Vector2 = Vector2(0.55, 2.4)
const HURRY: float = 1.5
const LAG: float = 2.0
const SNAP: float = 30.0
const TURN_SPEED: float = 3.0
const BODY: Vector3 = Vector3(0.7, 1.5, 2.1)
## Do lombo do cavalo aos pés de quem vai montado.
const SADDLE: Vector3 = Vector3(0.0, 0.46, -0.05)
## Alguém nesta caixa à frente dele: espera (para o lado, para a frente, em tamanhos dele).
const ROOM: Vector2 = Vector2(0.8, 2.6)
const BACK_BONE: StringName = &"Torso"

var ground: Callable
var size: float

var _body: Node3D
var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _back: int = -1
var _back_rest: float = 0.0


func _init(body: PackedScene, body_size: float) -> void:
	_body = body.instantiate()
	size = body_size


func _ready() -> void:
	_skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	_player = _body.find_children("*", "AnimationPlayer", true, false)[0]
	_body.scale = Vector3.ONE * size
	add_child(_body)
	add_child(RoadGoods.solid(BODY * size, Vector3.UP * BODY.y * size * 0.5))

	for clip: StringName in [WALK, RUN, IDLE]:
		if _player.has_animation(clip):
			_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

	_back = _skeleton.find_bone(BACK_BONE)
	_back_rest = _skeleton.get_bone_global_rest(_back).origin.y
	_player.play(IDLE)
	_player.advance(0.0)


## Um passo até target; lá, vira para face.
func go(target: Vector2, face: Vector2, pace: float, delta: float) -> void:
	var here: Vector2 = Vector2(global_position.x, global_position.z)
	var away: float = here.distance_to(target)
	var top: float = pace * (HURRY if away > LAG else 1.0)
	var next: Vector2 = here.move_toward(target, top * delta)
	var toward: Vector2 = target - here if away > 0.15 else face - here

	if away > SNAP:
		next = target

	if away > 0.15:
		_play_gait(top)
	else:
		_play(IDLE, 1.0)
		next = here

	if toward != Vector2.ZERO:
		rotation.y = lerp_angle(
			rotation.y, atan2(toward.x, toward.y), minf(TURN_SPEED * delta, 1.0)
		)

	global_position = Vector3(next.x, ground.call(next.x, next.y), next.y)


## Alguém à frente dele, perto demais para seguir.
func is_held(by: Node3D) -> bool:
	var way: Vector3

	if by == null:
		return false

	way = to_local(by.global_position)

	return absf(way.x) < ROOM.x and way.z > 0.0 and way.z < ROOM.y


## Onde vai quem está montado: sobe e desce com o lombo.
func saddle() -> Transform3D:
	var rise: float = _skeleton.get_bone_global_pose(_back).origin.y - _back_rest

	return global_transform * Transform3D(Basis.IDENTITY, SADDLE + Vector3.UP * rise * size)


func _play_gait(pace: float) -> void:
	var clip: StringName = RUN if pace > GALLOP and _player.has_animation(RUN) else WALK
	var rhythm: float = clampf(pace / (CLIP_SPEEDS[clip] * size), PACE_RANGE.x, PACE_RANGE.y)

	_play(clip, rhythm)


func _play(clip: StringName, rhythm: float) -> void:
	if _player.current_animation != clip:
		_player.play(clip, 0.35)

	_player.speed_scale = rhythm
