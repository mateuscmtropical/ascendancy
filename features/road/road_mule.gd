class_name RoadMule
extends Node3D
## A mula de carga dos viajantes: o cavalo da fazenda, menor, com orelhas compridas e a carga no
## lombo. Vai atrás do grupo pelo mesmo caminho e fica presa ao lado do fogo de noite.
## Números do Claude.

const BODY: PackedScene = preload("res://art/town/farm/animals/horse.gltf")
const LOAD: PackedScene = preload("res://art/road/saddle.gltf")
const EARS: PackedScene = preload("res://art/road/mule_ears.gltf")
const SIZE: float = 0.84
const WALK: StringName = &"WalkSlow"
const IDLE: StringName = &"Idle"
## Metros por segundo do passo do clipe, no tamanho dela (CreatureStride).
const CLIP_SPEED: float = 0.65 * SIZE
const HURRY: float = 1.5
const LAG: float = 2.0
const SNAP: float = 30.0
const TURN_SPEED: float = 3.0
const HEAD_BONE: StringName = &"Head"
const EARS_AT: Vector3 = Vector3(0.0, 0.16, 0.0)

var ground: Callable

var _body: Node3D = BODY.instantiate()
var _player: AnimationPlayer


func _ready() -> void:
	var skeleton: Skeleton3D = _body.find_children("*", "Skeleton3D", true, false)[0]
	var crown: BoneAttachment3D = BoneAttachment3D.new()
	var ears: Node3D = EARS.instantiate()

	name = "Mule"
	_body.scale = Vector3.ONE * SIZE
	add_child(_body)
	_body.add_child(LOAD.instantiate())
	_player = _body.find_children("*", "AnimationPlayer", true, false)[0]

	for clip: StringName in [WALK, IDLE]:
		_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

	_player.play(IDLE)
	_player.advance(0.0)
	crown.bone_name = HEAD_BONE
	skeleton.add_child(crown)
	crown.add_child(ears)
	ears.global_transform = Transform3D(
		global_basis.orthonormalized().scaled(Vector3.ONE * SIZE),
		crown.global_position + global_basis.orthonormalized() * EARS_AT
	)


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
		_play(WALK, top / CLIP_SPEED)
	else:
		_play(IDLE, 1.0)
		next = here

	rotation.y = lerp_angle(rotation.y, atan2(toward.x, toward.y), minf(TURN_SPEED * delta, 1.0))
	global_position = Vector3(next.x, ground.call(next.x, next.y), next.y)


func _play(clip: StringName, rhythm: float) -> void:
	if _player.current_animation != clip:
		_player.play(clip, 0.35)

	_player.speed_scale = rhythm
