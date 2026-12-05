class_name SimStuckDetector
extends RefCounted
## Acha quem quer andar e não sai do lugar: cada ator tem uma âncora (onde estava quando o
## movimento foi visto pela última vez); passado `stuck_seconds` sem se afastar `min_progress`
## metros dela, enquanto queria andar, é um travamento. Um aviso por episódio.

var min_progress: float = 0.5
var stuck_seconds: float = 8.0

var _anchors: Dictionary[String, Vector3] = {}
var _anchor_times: Dictionary[String, float] = {}
var _reported: Dictionary[String, bool] = {}


func _init(progress_meters: float = 0.5, seconds: float = 8.0) -> void:
	min_progress = progress_meters
	stuck_seconds = seconds


## Devolve há quantos segundos o ator está parado quando acaba de passar do limite; 0.0 nos demais.
func sample(actor_id: String, now: float, position: Vector3, wants_move: bool) -> float:
	var has_anchor: bool = _anchors.has(actor_id)
	var has_progress: bool = has_anchor and position.distance_to(_anchors[actor_id]) > min_progress
	var stalled_seconds: float

	if not wants_move or not has_anchor or has_progress:
		_restart(actor_id, now, position)

		return 0.0

	stalled_seconds = now - _anchor_times[actor_id]

	if stalled_seconds < stuck_seconds or _reported[actor_id]:
		return 0.0

	_reported[actor_id] = true

	return stalled_seconds


## Ainda travados agora (avisados e sem ter voltado a andar).
func stuck_ids() -> Array[String]:
	var ids: Array[String] = []

	for actor_id in _reported:
		if _reported[actor_id]:
			ids.append(actor_id)

	return ids


func forget(actor_id: String) -> void:
	_anchors.erase(actor_id)
	_anchor_times.erase(actor_id)
	_reported.erase(actor_id)


func _restart(actor_id: String, now: float, position: Vector3) -> void:
	_anchors[actor_id] = position
	_anchor_times[actor_id] = now
	_reported[actor_id] = false
