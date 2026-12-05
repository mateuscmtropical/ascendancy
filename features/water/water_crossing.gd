class_name WaterCrossing
extends RefCounted
## Quem cruza o nível da água de cima para baixo gera UMA batida (respingo): guarda de cada corpo
## se estava acima ou abaixo. Um corpo que boia balançando na superfície não repete a batida: só
## conta como saído quem sobe HYSTERESIS acima do nível, e como entrado quem desce HYSTERESIS
## abaixo.

const HYSTERESIS: float = 0.12

## Corpo (id da instância) -> está debaixo d'água.
var _is_under: Dictionary[int, bool] = {}


## Atualiza o corpo e devolve verdadeiro só no quadro em que ele entra na água. A primeira vez que
## se vê um corpo só anota onde ele está (nascer dentro da água não é entrar).
func update(body_id: int, height: float, level: float) -> bool:
	var was_under: bool = _is_under.get(body_id, height < level)
	var now_under: bool = was_under

	if was_under and height > level + HYSTERESIS:
		now_under = false
	elif not was_under and height < level - HYSTERESIS:
		now_under = true

	_is_under[body_id] = now_under

	return now_under and not was_under


func is_body_under(body_id: int) -> bool:
	return _is_under.get(body_id, false)


## Esquece os corpos que não estão mais em alive (id -> qualquer coisa).
func forget_except(alive: Dictionary[int, bool]) -> void:
	for body_id in _is_under.keys():
		if not alive.has(body_id):
			_is_under.erase(body_id)


func tracked_count() -> int:
	return _is_under.size()
