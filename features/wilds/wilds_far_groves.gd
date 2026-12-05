class_name WildsFarGroves
extends Node3D
## Junta os desenhos das plantas altas dos pedaços de longe do mundo gerado. As espécies que enchem
## a mata vêm em células de 32 m (WildsFlora.FOREST_CELLS), cada célula um desenho por peça do
## modelo: perto, a placa corta e escolhe o detalhe por célula; longe (copa FAR, sem sombra) a
## célula tem duas ou três árvores, e gravar cada desenho custa à thread de desenho o mesmo que um
## grupo cheio. Aqui cada pedaço de longe faz um desenho por malha (WildsFarGrove). A imagem é a
## mesma: mesmas malhas, materiais e plantas, e cada planta continua sumindo sozinha com a
## distância, pelo material. Não junta pedaços vizinhos: a posição de cada planta teria de ser
## refeita a partir de outro canto, e o sorteio de cor da árvore muda com o último bit dela. Só
## entra pedaço quieto. Antes de qualquer mudança (planta que quebra, queima ou cai, copa ou sombra
## que troca) o pedaço avisa (far_draws_changed) e volta a desenhar os grupos dele na hora; só é
## juntado de novo depois de REST_SECONDS sem novidade, um pedaço por quadro.

## Sossego (s) de um pedaço antes de ser juntado: o fogo e a queda mexem nele a cada quadro.
const REST_SECONDS: float = 2.0

var _contents: Dictionary[Vector2i, WildsChunkContent] = {}
var _groves: Dictionary[Vector2i, WildsFarGrove] = {}
## Pedaços a juntar e o instante (do relógio daqui) a partir do qual podem.
var _stale_from: Dictionary[Vector2i, float] = {}
var _clock: float = 0.0


func _process(delta: float) -> void:
	_clock += delta

	# O primeiro pedaço que já sossegou, e só ele: sai da espera e o laço acaba ali.
	for coords in _stale_from:
		if _stale_from[coords] <= _clock:
			_stale_from.erase(coords)
			_regroup(coords)

			return


## Liga ao streamer: os pedaços que ele carrega e solta.
func follow(streamer: WildsStreamer) -> void:
	streamer.chunk_loaded.connect(_watch)
	streamer.chunk_unloaded.connect(forget)


## O pedaço em coords entrou na cena com content.
func watch(coords: Vector2i, content: WildsChunkContent) -> void:
	_contents[coords] = content
	content.far_draws_changed.connect(_give_back.bind(coords))
	_stale_from[coords] = _clock + REST_SECONDS


## O pedaço em coords vai sair da cena.
func forget(coords: Vector2i) -> void:
	if not _contents.has(coords):
		return

	_contents.erase(coords)
	_stale_from.erase(coords)

	if _groves.has(coords):
		_groves[coords].queue_free()
		_groves.erase(coords)


## Nada à espera de ser juntado.
func is_settled() -> bool:
	return _stale_from.is_empty()


## Junta já todos os pedaços à espera (teste, medida).
func flush() -> void:
	for coords: Vector2i in _stale_from.keys():
		_regroup(coords)

	_stale_from.clear()


## Quem desenha as plantas de longe do pedaço coords agora; null se é o próprio pedaço.
func grove_of(coords: Vector2i) -> WildsFarGrove:
	var grove: WildsFarGrove = _groves.get(coords)

	return grove if grove != null and grove.is_holding() else null


## Desenhos de plantas juntadas que há agora.
func draw_count() -> int:
	var count: int = 0

	for coords in _groves:
		count += _groves[coords].draw_count()

	return count


func _watch(chunk: WildsChunk, view: WildsChunkView) -> void:
	watch(chunk.coords, view.content())


## Um pedaço já esquecido (saindo da cena, ainda na fila de soltar) pode mudar as plantas de longe
## por um restore ou golpe tardio: ele não volta para a fila.
func _give_back(coords: Vector2i) -> void:
	if not _contents.has(coords):
		return

	if _groves.has(coords):
		_groves[coords].release()

	_stale_from[coords] = _clock + REST_SECONDS


func _regroup(coords: Vector2i) -> void:
	var content: WildsChunkContent = _contents[coords]
	var grove: WildsFarGrove = _groves.get(coords)

	if content.far_draws().is_empty():
		return

	if grove == null:
		grove = WildsFarGrove.new()
		grove.position = content.chunk().origin()
		_groves[coords] = grove
		add_child(grove)

	grove.gather(content)
