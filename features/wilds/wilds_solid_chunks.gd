class_name WildsSolidChunks
extends RefCounted
## Quais pedaços carregados do mundo gerado têm colisão: os do anel em volta do foco e os que o
## entulho solto segura (WildsDebrisGround). Só conta e guarda a fila; quem liga e desliga é o
## WildsStreamer, um pedaço por quadro.

var _held: Dictionary[Vector2i, bool] = {}
var _to_switch: Array[Vector2i] = []


## O pedaço em coords deve ter colisão, com o foco no pedaço focus e o anel de radius pedaços?
func wants(coords: Vector2i, focus: Vector2i, radius: int) -> bool:
	var away: Vector2i = (coords - focus).abs()

	return maxi(away.x, away.y) <= radius or _held.has(coords)


## Os pedaços que seguram entulho agora: os que entraram ou saíram vão para a fila de troca.
func hold(chunks: Dictionary[Vector2i, bool]) -> void:
	for coords in chunks:
		if not _held.has(coords):
			_to_switch.append(coords)

	for coords in _held:
		if not chunks.has(coords):
			_to_switch.append(coords)

	_held = chunks


func is_held(coords: Vector2i) -> bool:
	return _held.has(coords)


## O pedaço em coords pode estar com a colisão errada: entra na fila.
func queue(coords: Vector2i) -> void:
	_to_switch.append(coords)


func clear_queue() -> void:
	_to_switch.clear()


## Próximo pedaço a acertar; Vector2i.MAX com a fila vazia.
func take_next() -> Vector2i:
	if _to_switch.is_empty():
		return Vector2i.MAX

	return _to_switch.pop_back()
