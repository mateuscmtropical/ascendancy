class_name WildsTreeFalls
extends Node3D
## Árvores do mundo gerado que o vento de uma explosão derruba inteiras: giram no pé até deitar no
## terreno, quicam um pouco e ficam ali. A árvore já fica gravada deitada no pedaço; quem a mostra
## em pé e caindo é a placa (WildsFallingGroup), e aqui só se anda o relógio. Nenhum nó nem corpo
## físico a mais por árvore.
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
## Folga (m) com que a câmera nunca descarta a malha de _warm_up.
const SEEN_FROM_ANYWHERE: float = 16384.0

## Quando (no relógio) a última árvore de cada pedaço acaba de cair.
var _ends_by_content: Dictionary[WildsChunkContent, float] = {}
## Segundos desde que a primeira das que estão caindo caiu.
var _clock: float = 0.0
var _voices: int = 0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_set_clock(_clock + delta)

	for content: WildsChunkContent in _ends_by_content.keys():
		if _clock >= _ends_by_content[content]:
			content.finish_falls()
			_forget(content)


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


## Como a árvore cai de from a to (ver fallen_matrix no shader), com height metros, a partir do
## instante at do relógio.
static func path_of(from: Transform3D, to: Transform3D, height: float, at: float) -> Vector4:
	var turn: Quaternion = turn_between(from, to)
	var angle: float = turn.get_angle()
	var axis: Vector3 = turn.get_axis() if angle > 0.0001 else Vector3.ZERO
	var seconds: float = FALL_SECONDS + height * FALL_SECONDS_PER_METER

	return Vector4(axis.x * angle, axis.z * angle, at, seconds)


## Deixa pronto o que a espécie usa ao quebrar, ao cair e ao mudar de copa com a distância, antes da
## primeira vez: ralear a copa de um arbusto novo no meio da corrida travava o quadro.
func prepare(kind: WildsFlora.Kind) -> void:
	var is_tree: bool = WildsFloraBreaker.sort_of(kind) == WildsFloraBreaker.Sort.TREE
	var is_ground: bool = WildsChunkContent.reach_of(kind) == WildsChunkContent.Reach.GROUND
	var uses: Array = [WildsThinCrown.Use.WHOLE] if is_ground else WildsThinCrown.Use.values()

	WildsFloraBreaker.prepare(kind)
	# O que o fogo da magia lança ou deixa de pé sai com fuligem.
	SootyMaterials.warm(WildsFloraBreaker.whole(kind), self)

	if is_tree:
		SootyMaterials.warm(WildsFloraBreaker.bark(kind), self)

	for mesh: Mesh in WildsChunkContent.meshes_of(kind):
		for use: WildsThinCrown.Use in uses:
			var worn: Mesh = WildsPlantFade.worn_at(WildsThinCrown.of(mesh, use), kind, use)

			if is_tree:
				_warm_up(WildsFallingGroup.falling_mesh(worn, kind))


## Derruba a planta da chave e índice plant, que já está deitada em chunk.flora (to): aqui só se vê
## a queda, daqui a delay segundos. from e to nas coordenadas do pedaço.
func start(
	content: WildsChunkContent,
	plant: Vector2i,
	from: Transform3D,
	to: Transform3D,
	delay: float = 0.0
) -> void:
	var height: float = WildsFloraDebris.height_of(WildsFlora.kind_of(plant.x), from)
	var path: Vector4 = path_of(from, to, height, _clock + delay)

	content.drop(plant, path)
	_wait_for(content, path.z + path.w)
	_play_fall_at(path.z, content.chunk().origin() + from.origin)


## Segundos do estouro até o vento dele (BlastWind) chegar em point.
static func wind_arrival(hit: WildsFloraHit, point: Vector3) -> float:
	var away: Vector3 = point - hit.impact.origin

	return ExplosionEffect.wind_arrival_for(hit.impact.energy, Vector2(away.x, away.z).length())


## Daqui a quanto o vento do estouro chega em point.
static func wind_delay(hit: WildsFloraHit, point: Vector3) -> float:
	return maxf(wind_arrival(hit, point) - _seconds_since(hit), 0.0)


static func _seconds_since(hit: WildsFloraHit) -> float:
	return (Time.get_ticks_msec() - hit.struck_msec) / 1000.0


## Derruba as árvores que swept deita (antes de WildsChunkContent.take_out), cada uma quando o vento
## do estouro chega nela.
func start_swept(swept: WildsSweptGroup, hit: WildsFloraHit) -> void:
	var first: int

	if swept.falls.is_empty():
		return

	swept.time_falls(_clock - _seconds_since(hit))
	first = swept.falls.keys()[0]
	_wait_for(swept.content, swept.last_landing())
	_play_fall_at(swept.falls[first].z, swept.placed_of(first).origin)


## Esquece as quedas (o mundo foi restaurado: o pedaço já redesenha as plantas dele).
func clear() -> void:
	for content: WildsChunkContent in _ends_by_content.keys():
		_forget(content)


func is_falling() -> bool:
	return not _ends_by_content.is_empty()


## Alguma árvore de content acaba de deitar no instante landing do relógio.
func _wait_for(content: WildsChunkContent, landing: float) -> void:
	if not _ends_by_content.has(content):
		content.tree_exiting.connect(_forget.bind(content), CONNECT_ONE_SHOT)

	_ends_by_content[content] = maxf(_ends_by_content.get(content, 0.0), landing + BOUNCE_SECONDS)
	set_process(true)


func _forget(content: WildsChunkContent) -> void:
	var forget: Callable = _forget.bind(content)

	_ends_by_content.erase(content)

	if content.tree_exiting.is_connected(forget):
		content.tree_exiting.disconnect(forget)

	if _ends_by_content.is_empty():
		_set_clock(0.0)
		set_process(false)


## Desenha a malha por um quadro, encolhida a nada: o motor só compila o shader de vez quando ela
## passa pela câmera, e na primeira queda isso parava o jogo por mais de um segundo.
func _warm_up(mesh: Mesh) -> void:
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()

	instance.multimesh = MultiMesh.new()
	instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	instance.multimesh.use_custom_data = true
	instance.multimesh.mesh = mesh
	instance.multimesh.instance_count = 1
	instance.multimesh.set_instance_transform(0, WildsChunkContent.NOTHING)
	instance.extra_cull_margin = SEEN_FROM_ANYWHERE
	add_child(instance)
	get_tree().process_frame.connect(instance.queue_free, CONNECT_ONE_SHOT)


func _set_clock(seconds: float) -> void:
	_clock = seconds
	RenderingServer.global_shader_parameter_set(CLOCK_NAME, _clock)


func _play_fall_at(instant: float, spot: Vector3) -> void:
	if instant <= _clock:
		_play_fall(spot)
	else:
		get_tree().create_timer(instant - _clock, false).timeout.connect(_play_fall.bind(spot))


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
