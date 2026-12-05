class_name WildsDebrisGround
extends Node
## Chão para o entulho solto (Destruction) no mundo gerado. Só os pedaços em volta do jogador têm
## colisão, e uma explosão longe joga troncos e pedras além deles: sem chão embaixo, eles caíam pelo
## mundo para sempre, acordados, e o passo da física dobrava. Aqui o pedaço do mundo onde está cada
## entulho, e o pedaço para onde ele voa, seguram a colisão (WildsSolidChunks) enquanto ele existir;
## o que mesmo assim passou do chão (pedaço que ainda não tinha colisão) some.

## A cada quanto tempo confere onde está o entulho.
const REFRESH_SECONDS: float = 0.2
## Quanto voo à frente de cada pedaço o chão já precisa estar sólido (s).
const LOOKAHEAD_SECONDS: float = 0.6
## Mais que isto abaixo do chão (m), o pedaço já atravessou e não volta.
const FALLEN_DEPTH: float = 4.0

var streamer: WildsStreamer
## Altura do chão (y do mundo) embaixo de um ponto, com as crateras; NAN onde não há pedaço gerado.
var ground: Callable

var _seconds_until_refresh: float = 0.0


func _physics_process(delta: float) -> void:
	_seconds_until_refresh -= delta

	if _seconds_until_refresh > 0.0:
		return

	_seconds_until_refresh = REFRESH_SECONDS
	refresh()


## Acerta agora quais pedaços seguram entulho e tira o que já caiu pelo chão.
func refresh() -> void:
	var held: Dictionary[Vector2i, bool] = {}

	var pieces: Array[BreakablePiece] = Destruction.loose_pieces()

	# De trás para a frente: fade_out tira a peça da lista na hora, e a seguinte era pulada.
	for index in range(pieces.size() - 1, -1, -1):
		var piece: BreakablePiece = pieces[index]

		if has_fallen(piece):
			Destruction.fade_out(piece)
			continue

		_hold_under(piece, held)

	streamer.solid_chunks.hold(held)


## O pedaço está fundo demais embaixo do chão gerado (fora dele, como na vila, nunca).
func has_fallen(piece: BreakablePiece) -> bool:
	var height: float = ground.call(piece.global_position)

	return not is_nan(height) and piece.global_position.y < height - FALLEN_DEPTH


func _hold_under(piece: BreakablePiece, held: Dictionary[Vector2i, bool]) -> void:
	var spot: Vector3 = piece.global_position
	var ahead: Vector3 = spot + piece.linear_velocity * LOOKAHEAD_SECONDS

	held[WildsChunk.coords_of(spot.x, spot.z)] = true
	held[WildsChunk.coords_of(ahead.x, ahead.z)] = true
