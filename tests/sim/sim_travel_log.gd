class_name SimTravelLog
extends RefCounted
## Quanto cada ator andou no total e por quanto tempo esteve "ativo" (não congelado pela distância).
## Quem fica ativo muito tempo e quase não sai do lugar nunca andou: o bicho que nasce dentro de
## um tronco e nunca acha caminho livre não trava (nunca quer andar), mas também nunca passeia.

var _travelled: Dictionary[String, float] = {}
var _active_seconds: Dictionary[String, float] = {}
var _last_position: Dictionary[String, Vector3] = {}
var _kinds: Dictionary[String, String] = {}


## Uma leitura do ator, `seconds` depois da anterior.
func add(
	actor_id: String, kind_name: String, position: Vector3, is_active: bool, seconds: float
) -> void:
	if _last_position.has(actor_id):
		_travelled[actor_id] += position.distance_to(_last_position[actor_id])
	else:
		_travelled[actor_id] = 0.0
		_active_seconds[actor_id] = 0.0

	_last_position[actor_id] = position
	_kinds[actor_id] = kind_name

	if is_active:
		_active_seconds[actor_id] += seconds


func travelled(actor_id: String) -> float:
	return _travelled.get(actor_id, 0.0)


## Atores ativos por pelo menos `min_active_seconds` que andaram menos de `max_travel` metros.
func idle(min_active_seconds: float, max_travel: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []

	for actor_id in _travelled:
		var is_idle: bool = (
			_active_seconds[actor_id] >= min_active_seconds and _travelled[actor_id] < max_travel
		)

		if is_idle:
			(
				found
				. append(
					{
						"id": actor_id,
						"kind": _kinds[actor_id],
						"position": _last_position[actor_id],
						"active_seconds": _active_seconds[actor_id],
						"travelled": _travelled[actor_id],
					}
				)
			)

	return found


## Anota "never_moved" para cada ator dos tipos pedidos que ficou ativo e quase não andou.
func report_findings(
	report: SimReport,
	now: float,
	min_active_seconds: float,
	max_travel: float,
	kinds: Array[String]
) -> void:
	for entry in idle(min_active_seconds, max_travel):
		if not kinds.has(entry["kind"]):
			continue

		(
			report
			. add_finding(
				"never_moved",
				entry["id"],
				entry["kind"],
				now,
				entry["position"],
				{
					"active_seconds": snappedf(entry["active_seconds"], 0.1),
					"travelled": snappedf(entry["travelled"], 0.01),
				}
			)
		)
