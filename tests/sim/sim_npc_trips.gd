class_name SimNpcTrips
extends RefCounted
## Viagens dos moradores de ronda: cada ida de um ponto da rota ao seguinte é uma viagem. Acusa a
## que demora demais, a que termina longe do ponto (o navmesh parou antes) e o alvo que o
## NavigationAgent3D diz não alcançar.

const OVERDUE_FACTOR: float = 3.0
const OVERDUE_SLACK_SECONDS: float = 20.0
const ARRIVED_SHORT_DISTANCE: float = 2.5
const REACH_CHECK_SECONDS: float = 2.0

var ledger: SimTripLedger = SimTripLedger.new()

var _report: SimReport
var _reach_checks: Dictionary[String, float] = {}


func _init(sim_report: SimReport) -> void:
	_report = sim_report


## O morador mudou de estado: fecha a viagem aberta (se ele parou longe do ponto, acusa) e, se o
## novo estado é "walking:<ponto>", abre a viagem até esse ponto.
func on_state(actor: SimActor, state: String, position: Vector3, now: float) -> void:
	var destination: Vector3 = ledger.destination_of(actor.id)
	var elapsed: float = ledger.finish(actor.id, now)
	var missing: float = _flat(position, destination)

	_reach_checks.erase(actor.id)

	if elapsed >= 0.0 and missing > ARRIVED_SHORT_DISTANCE:
		_report_arrived_short(actor, position, now, missing, destination)

	if state.begins_with(SimActor.WALKING_STATE):
		_begin_trip(actor, position, now)


func _begin_trip(actor: SimActor, position: Vector3, now: float) -> void:
	var destination: Vector3 = actor.node.get("route")[actor.node.get("_target_index")]
	var expected: float = _flat(position, destination) / maxf(actor.node.get("walk_speed"), 0.1)

	ledger.begin(actor.id, now, expected, destination)
	_reach_checks[actor.id] = now + REACH_CHECK_SECONDS


func _report_arrived_short(
	actor: SimActor, position: Vector3, now: float, missing: float, destination: Vector3
) -> void:
	_report.add_finding(
		"arrived_short",
		actor.id,
		actor.kind_name(),
		now,
		position,
		{
			"missing_meters": snappedf(missing, 0.1),
			"destination": SimReport.vector_to_array(destination)
		}
	)


func forget(actor_id: String, now: float) -> void:
	_reach_checks.erase(actor_id)

	if ledger.has_open(actor_id):
		ledger.finish(actor_id, now)


## Viagens atrasadas e alvos inalcançáveis; chamar a cada leitura dos atores.
func check(now: float, actors: Dictionary[String, SimActor]) -> void:
	for late in ledger.newly_overdue(now, OVERDUE_FACTOR, OVERDUE_SLACK_SECONDS):
		_report_overdue(late, actors.get(late["id"]), now)

	for actor_id in _reach_checks.keys():
		if _reach_checks[actor_id] <= now:
			_check_reachable(actors.get(actor_id), now)
			_reach_checks.erase(actor_id)


func _report_overdue(late: Dictionary, actor: SimActor, now: float) -> void:
	var position: Vector3 = actor.node.global_position if actor != null else Vector3.ZERO
	var detail: Dictionary = {
		"elapsed": snappedf(late["elapsed"], 0.1),
		"expected": snappedf(late["expected"], 0.1),
		"destination": SimReport.vector_to_array(late["destination"]),
	}

	if actor != null:
		detail.merge(_nav_detail(actor), true)

	_report.add_finding("trip_overdue", late["id"], "npc", now, position, detail)


## Como o NavigationAgent3D vê a viagem: comprimento do caminho que ele tem, distância em linha
## reta até o alvo e se ele diz alcançá-lo (explica "foi longe demais para chegar perto").
func _nav_detail(actor: SimActor) -> Dictionary:
	var agent: NavigationAgent3D = actor.node.get("_navigation_agent")
	var path: PackedVector3Array = agent.get_current_navigation_path() if agent != null else []
	var path_length: float = 0.0

	for index in range(1, path.size()):
		path_length += path[index - 1].distance_to(path[index])

	return {
		"nav_path_m": snappedf(path_length, 0.1),
		"nav_path_points": path.size(),
		"nav_distance_to_target": snappedf(agent.distance_to_target(), 0.1) if agent else -1.0,
		"nav_reachable": agent.is_target_reachable() if agent else false,
	}


func _check_reachable(actor: SimActor, now: float) -> void:
	var agent: NavigationAgent3D

	if actor == null or not actor.is_alive():
		return

	agent = actor.node.get("_navigation_agent")

	if agent == null or agent.is_target_reachable():
		return

	_report.add_finding(
		"unreachable_target",
		actor.id,
		"npc",
		now,
		actor.node.global_position,
		{"target": SimReport.vector_to_array(agent.target_position)}
	)


static func _flat(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()
