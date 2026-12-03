class_name WildsTreeFalls
extends Node
## Árvores do mundo gerado que o vento de uma explosão derruba inteiras: giram no pé até deitar no
## terreno, quicam um pouco e ficam ali. São a mesma instância do MultiMesh do pedaço (nenhum nó nem
## corpo físico a mais), então cem árvores caindo custam quase nada e nenhuma fica no ar.
# ponytail: o tronco deitado não barra quem anda; dar um obstáculo deitado ao pedaço se fizer falta.

const FALL_SECONDS: float = 0.8
const FALL_SECONDS_PER_METER: float = 0.08
const BOUNCE_SECONDS: float = 0.7
const BOUNCE_SHARE: float = 0.05
## Onde, ao longo da árvore, ela é apoiada no chão, e quanto da copa amassa ao deitar.
const REST_POINTS: PackedFloat32Array = [0.35, 0.7, 1.0]
const CROWN_FROM: float = 0.5
const CROWN_LIFT: float = 0.3
const TRUNK_LIFT: float = 0.7
## Estalo do tronco, queda e baque numa gravação só, do tamanho da queda; numa mata inteira caindo
## bastam algumas vozes.
const FALL_SOUND: AudioStream = preload("res://art/audio/storm/tree_fall.tres")
const VOICES: int = 6
## Com mais árvores caindo do que isto, as de cada pedaço são desenhadas um quadro sim, outro não.
const SMOOTH_FALLS: int = 24
const FALL_ENERGY: float = 900.0

var _falls: Array[Dictionary] = []
var _voices: int = 0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	for fall in _falls:
		_advance(fall, delta)

	_falls = _falls.filter(
		func(fall: Dictionary) -> bool: return fall.age < fall.seconds + BOUNCE_SECONDS
	)
	set_process(not _falls.is_empty())


## Como a árvore em standing (mundo) fica deitada para o lado away. size: grossura do tronco, raio
## da copa e altura (m); ground: (x, z) -> altura do chão (NAN onde não há).
static func lying(
	standing: Transform3D, away: Vector2, size: Vector3, ground: Callable
) -> Transform3D:
	var foot: Vector3 = standing.origin + Vector3.UP * size.x * TRUNK_LIFT
	var steepest: float = -1.0
	var axis: Vector3

	for share in REST_POINTS:
		var reach: float = size.z * share
		var height: float = ground.call(foot.x + away.x * reach, foot.z + away.y * reach)
		var lift: float = size.y * CROWN_LIFT if share > CROWN_FROM else size.x * TRUNK_LIFT

		if not is_nan(height):
			steepest = maxf(steepest, (height + lift - foot.y) / reach)

	axis = Vector3(away.x, steepest, away.y).normalized()

	return Transform3D(Basis(Quaternion(Vector3.UP, axis)) * standing.basis, foot)


## Derruba a planta index da chave: já está deitada em chunk.flora (to); aqui só se desenha a queda.
func start(
	content: WildsChunkContent, plant: Vector2i, from: Transform3D, to: Transform3D, height: float
) -> void:
	var turn: Quaternion = turn_between(from, to)
	var fall: Dictionary = {
		"content": content,
		"groups": content.groups_of(plant.x),
		"index": plant.y,
		"from": from,
		"to": to,
		"axis": turn.get_axis() if turn.get_angle() > 0.0001 else Vector3.UP,
		"angle": turn.get_angle(),
		"age": 0.0,
		"seconds": FALL_SECONDS + height * FALL_SECONDS_PER_METER,
	}

	_falls.append(fall)
	_draw(fall, 0.0)
	_play_fall(content.global_transform * from.origin)
	set_process(true)


func clear() -> void:
	_falls.clear()


func is_falling() -> bool:
	return not _falls.is_empty()


func _advance(fall: Dictionary, delta: float) -> void:
	fall.age += delta

	if is_instance_valid(fall.content) and _is_drawn_now(fall):
		_draw(fall, _share_at(fall.age, fall.seconds))


## O último quadro da queda é sempre desenhado: é nele que a árvore fica.
func _is_drawn_now(fall: Dictionary) -> bool:
	var turn: int = Engine.get_process_frames() + fall.content.get_instance_id()
	var is_over: bool = fall.age >= fall.seconds + BOUNCE_SECONDS

	return is_over or _falls.size() <= SMOOTH_FALLS or turn % 2 == 0


func _play_fall(spot: Vector3) -> void:
	var player: AudioStreamPlayer3D

	if _voices >= VOICES:
		return

	_voices += 1
	player = Destruction.play_sound_at(FALL_SOUND, spot, FALL_ENERGY, self)
	player.tree_exited.connect(func() -> void: _voices -= 1)


## 0 em pé, 1 deitada: o vento arranca, o peso acelera, o chão devolve um quique.
func _share_at(age: float, seconds: float) -> float:
	var progress: float = minf(age / seconds, 1.0)
	var after: float = clampf((age - seconds) / BOUNCE_SECONDS, 0.0, 1.0)
	var bounce: float = sin(after * PI) * (1.0 - after) * BOUNCE_SHARE

	return progress * 0.2 + progress * progress * progress * 0.8 - bounce


## O giro de from para to pelo lado curto: um quatérnio com w negativo é o mesmo giro dando a volta
## por trás (a árvore varreria mais de 180 graus até deitar).
static func turn_between(from: Transform3D, to: Transform3D) -> Quaternion:
	var turn: Quaternion = (
		to.basis.get_rotation_quaternion() * from.basis.get_rotation_quaternion().inverse()
	)

	return -turn if turn.w < 0.0 else turn


## A árvore a share (0 em pé, 1 deitada) da queda: o giro em volta do eixo dela, guardado no
## começo (o mesmo que interpolar as transformações, sem refazer os quatérnios a cada quadro).
static func pose_at(fall: Dictionary, share: float) -> Transform3D:
	var from: Transform3D = fall.from
	var to: Transform3D = fall.to

	return Transform3D(
		Basis(fall.axis, fall.angle * share) * from.basis, from.origin.lerp(to.origin, share)
	)


func _draw(fall: Dictionary, share: float) -> void:
	var content: WildsChunkContent = fall.content
	var placed: Transform3D = pose_at(fall, share)

	for group: MultiMeshInstance3D in fall.groups:
		content.place(group, fall.index, placed)
