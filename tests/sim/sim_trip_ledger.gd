class_name SimTripLedger
extends RefCounted
## Viagens de quem anda de um ponto a outro (morador indo ao próximo ponto da rota): abre ao sair,
## fecha ao chegar, e acusa a que passa de `factor` vezes o tempo esperado mais uma folga.

var completed: int = 0
var worst_ratio: float = 0.0

var _open: Dictionary[String, Dictionary] = {}


func begin(trip_id: String, now: float, expected_seconds: float, destination: Vector3) -> void:
	_open[trip_id] = {
		"start": now,
		"expected": maxf(expected_seconds, 0.1),
		"destination": destination,
		"flagged": false,
	}


func has_open(trip_id: String) -> bool:
	return _open.has(trip_id)


## Fecha a viagem e devolve a duração; -1.0 se não havia viagem aberta.
func finish(trip_id: String, now: float) -> float:
	var trip: Dictionary
	var elapsed: float

	if not _open.has(trip_id):
		return -1.0

	trip = _open[trip_id]
	elapsed = now - float(trip["start"])
	completed += 1
	worst_ratio = maxf(worst_ratio, elapsed / float(trip["expected"]))
	_open.erase(trip_id)

	return elapsed


func destination_of(trip_id: String) -> Vector3:
	return _open[trip_id]["destination"] if _open.has(trip_id) else Vector3.INF


## Viagens que acabam de passar do prazo (cada uma só uma vez).
func newly_overdue(now: float, factor: float, slack_seconds: float) -> Array[Dictionary]:
	var late: Array[Dictionary] = []

	for trip_id in _open:
		var trip: Dictionary = _open[trip_id]
		var elapsed: float = now - float(trip["start"])
		var limit: float = float(trip["expected"]) * factor + slack_seconds

		if elapsed <= limit or trip["flagged"]:
			continue

		trip["flagged"] = true
		late.append(
			{
				"id": trip_id,
				"elapsed": elapsed,
				"expected": trip["expected"],
				"destination": trip["destination"]
			}
		)

	return late


func open_count() -> int:
	return _open.size()
