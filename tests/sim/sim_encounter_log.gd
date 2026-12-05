class_name SimEncounterLog
extends RefCounted
## Lutas de um bicho com o jogador: um episódio começa quando o estado sai da calma (descanso e
## ronda) e termina quando volta a ela. Aponta episódio longo demais e bicho que alterna
## acordar e dormir (vários episódios em pouco tempo).

const CALM_STATES: Array[String] = ["REST", "WANDER"]

var episodes: Array[Dictionary] = []

var _open: Dictionary[String, Dictionary] = {}


## Chamar quando o estado do bicho muda (cada chamada conta uma visita ao estado).
func on_state(
	actor_id: String, now: float, state_name: String, position: Vector3 = Vector3.ZERO
) -> void:
	var is_calm: bool = CALM_STATES.has(state_name)

	if not _open.has(actor_id) and not is_calm:
		_open[actor_id] = {"id": actor_id, "start": now, "position": position, "states": {}}

	if not _open.has(actor_id):
		return

	_count_state(_open[actor_id], state_name)

	if is_calm:
		_close(actor_id, now, false)


## O bicho saiu de cena (dormiu longe, foi solto): fecha o episódio aberto como interrompido.
func abandon(actor_id: String, now: float) -> void:
	if _open.has(actor_id):
		_close(actor_id, now, true)


## Fecha o que sobrou aberto no fim da simulação.
func finish(now: float) -> void:
	for actor_id in _open.keys():
		_close(actor_id, now, true)


## Episódios com mais de `long_seconds`.
func too_long(long_seconds: float) -> Array[Dictionary]:
	return episodes.filter(
		func(episode: Dictionary) -> bool: return episode["seconds"] > long_seconds
	)


## Episódios completos (não cortados) com menos de `short_seconds`: a luta que mal começou.
func too_short(short_seconds: float) -> Array[Dictionary]:
	return episodes.filter(
		func(episode: Dictionary) -> bool:
			return episode["seconds"] < short_seconds and not episode["was_cut"]
	)


## Inícios de episódio que se amontoam: `count` ou mais dentro de `window_seconds`.
func flapping(count: int, window_seconds: float) -> Array[Dictionary]:
	var starts: Array[float] = []
	var bursts: Array[Dictionary] = []

	for episode in episodes:
		starts.append(float(episode["start"]))

	for index in range(count - 1, starts.size()):
		var span: float = starts[index] - starts[index - count + 1]

		if span <= window_seconds:
			bursts.append(
				{"first_start": starts[index - count + 1], "episodes": count, "span": span}
			)

	return bursts


## Anota no relatório os episódios longos, os que se amontoam e os que acabaram quase na hora.
func report_findings(
	report: SimReport,
	long_seconds: float,
	flap_count: int,
	flap_window: float,
	short_seconds: float
) -> void:
	for episode in too_long(long_seconds):
		report.add_finding(
			"long_fight", episode["id"], "boitata", episode["start"], episode["position"], episode
		)

	for burst in flapping(flap_count, flap_window):
		report.add_finding(
			"fight_flapping", "boitata", "boitata", burst["first_start"], Vector3.ZERO, burst
		)

	for episode in too_short(short_seconds):
		report.add_finding(
			"short_fight", episode["id"], "boitata", episode["start"], episode["position"], episode
		)


func _count_state(episode: Dictionary, state_name: String) -> void:
	var states: Dictionary = episode["states"]

	states[state_name] = int(states.get(state_name, 0)) + 1


func _close(actor_id: String, now: float, was_cut: bool) -> void:
	var episode: Dictionary = _open[actor_id]

	episode["end"] = now
	episode["seconds"] = now - float(episode["start"])
	episode["was_cut"] = was_cut
	episodes.append(episode)
	_open.erase(actor_id)
