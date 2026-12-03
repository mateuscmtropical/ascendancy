class_name WildsTreeFalls
extends Node3D
## Árvores do mundo gerado que o vento de uma explosão derruba inteiras: giram no pé até deitar no
## terreno, quicam um pouco e ficam ali. Enquanto cai, a árvore sai do MultiMesh do pedaço e vai
## para o lote das que caem (WildsFallingBatch), onde quem gira é a placa; aqui só se anda o relógio
## e, no fim, ela volta ao pedaço, já deitada. Nenhum nó nem corpo físico a mais por árvore.
# ponytail: o tronco deitado não barra quem anda; dar um obstáculo deitado ao pedaço se fizer falta.

const CLOCK_NAME: StringName = &"tree_fall_clock"
const FALL_SECONDS: float = 0.8
const FALL_SECONDS_PER_METER: float = 0.08
## O quique depois de deitar (FALL_BOUNCE_SECONDS do shader).
const BOUNCE_SECONDS: float = 0.7
## Onde, ao longo da árvore, ela é apoiada no chão, e quanto da copa amassa ao deitar.
const REST_POINTS: PackedFloat32Array = [0.35, 0.7, 1.0]
const CROWN_FROM: float = 0.5
const CROWN_LIFT: float = 0.3
const TRUNK_LIFT: float = 0.7
## Estalo do tronco, queda e baque numa gravação só, do tamanho da queda; numa mata inteira caindo
## bastam algumas vozes.
const FALL_SOUND: AudioStream = preload("res://art/audio/storm/tree_fall.tres")
const VOICES: int = 6
const FALL_ENERGY: float = 900.0

var _falls: Array[Dictionary] = []
var _batches_by_kind: Dictionary[WildsFlora.Kind, Array] = {}
## Segundos desde que a primeira das que estão caindo caiu.
var _clock: float = 0.0
var _voices: int = 0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_set_clock(_clock + delta)

	for fall in _falls:
		if _is_over(fall):
			_land(fall)

	_falls = _falls.filter(func(fall: Dictionary) -> bool: return not fall.has_landed)

	if _falls.is_empty():
		_set_clock(0.0)
		_show_batches()
		set_process(false)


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


## Deixa pronto o que a espécie usa ao quebrar e os lotes em que ela cai (malhas, materiais e
## shaders), antes da primeira queda.
func prepare(kind: WildsFlora.Kind) -> void:
	WildsFloraBreaker.prepare(kind)

	if WildsFloraBreaker.sort_of(kind) == WildsFloraBreaker.Sort.TREE:
		_batches_of(kind)


## Derruba a planta da chave e índice plant, que já está deitada em chunk.flora (to): aqui só se vê
## a queda. from e to nas coordenadas do pedaço.
func start(
	content: WildsChunkContent, plant: Vector2i, from: Transform3D, to: Transform3D, height: float
) -> void:
	var turn: Quaternion = turn_between(from, to)
	var axis: Vector3 = turn.get_axis() if turn.get_angle() > 0.0001 else Vector3.ZERO
	var seconds: float = FALL_SECONDS + height * FALL_SECONDS_PER_METER
	var batches: Array = _batches_of(WildsFlora.kind_of(plant.x))
	var standing: Transform3D = Transform3D(from.basis, from.origin + content.chunk().origin())
	var path: Vector4 = Vector4(
		axis.x * turn.get_angle(), axis.z * turn.get_angle(), _clock, seconds
	)

	content.hold_back(plant)
	_falls.append(
		{
			"content": content,
			"plant": plant,
			"batches": batches,
			"slots":
			batches.map(func(batch: WildsFallingBatch) -> int: return batch.add(standing, path)),
			"ends": _clock + seconds + BOUNCE_SECONDS,
			"has_landed": false,
		}
	)
	_play_fall(standing.origin)
	_show_batches()
	set_process(true)


## Esquece as quedas (o mundo foi restaurado: o pedaço já redesenha as plantas dele).
func clear() -> void:
	for fall in _falls:
		_leave_batches(fall)

	_falls.clear()


func is_falling() -> bool:
	return not _falls.is_empty()


## Acabou de cair, saiu da cena com o pedaço, ou outro golpe a pegou no ar.
func _is_over(fall: Dictionary) -> bool:
	return (
		_clock >= fall.ends
		or not is_instance_valid(fall.content)
		or not fall.content.is_held_back(fall.plant)
	)


func _land(fall: Dictionary) -> void:
	fall.has_landed = true
	_leave_batches(fall)

	if is_instance_valid(fall.content):
		fall.content.let_go(fall.plant)


func _leave_batches(fall: Dictionary) -> void:
	for index in fall.batches.size():
		fall.batches[index].remove(fall.slots[index])


func _batches_of(kind: WildsFlora.Kind) -> Array:
	if not _batches_by_kind.has(kind):
		_batches_by_kind[kind] = WildsFallingBatch.of_kind(kind)

		for batch: WildsFallingBatch in _batches_by_kind[kind]:
			add_child(batch)

		# Fica visível um quadro: é quando o motor compila os shaders do lote.
		if not get_tree().process_frame.is_connected(_show_batches):
			get_tree().process_frame.connect(_show_batches, CONNECT_ONE_SHOT)

	return _batches_by_kind[kind]


## Lote vazio não se desenha.
func _show_batches() -> void:
	for batch: WildsFallingBatch in get_children():
		batch.visible = batch.count() > 0


func _set_clock(seconds: float) -> void:
	_clock = seconds
	RenderingServer.global_shader_parameter_set(CLOCK_NAME, _clock)


func _play_fall(spot: Vector3) -> void:
	var player: AudioStreamPlayer3D

	if _voices >= VOICES:
		return

	_voices += 1
	player = Destruction.play_sound_at(FALL_SOUND, spot, FALL_ENERGY, self)
	player.tree_exited.connect(func() -> void: _voices -= 1)


## O giro de from para to pelo lado curto: um quatérnio com w negativo é o mesmo giro dando a volta
## por trás (a árvore varreria mais de 180 graus até deitar).
static func turn_between(from: Transform3D, to: Transform3D) -> Quaternion:
	var turn: Quaternion = (
		to.basis.get_rotation_quaternion() * from.basis.get_rotation_quaternion().inverse()
	)

	return -turn if turn.w < 0.0 else turn
