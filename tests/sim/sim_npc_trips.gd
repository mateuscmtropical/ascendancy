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


## O morador mudou de estado: "walking" abre uma viagem, qualquer outro estado fecha a aberta.
func on_state(actor: SimActor, state: String, position: Vector3, now: float) -> void:
	var destination: Vector3
	var expected: float
	var elapsed: float
	var missing: float

	if state == "walking":
		destination = actor.node.get("route")[actor.node.get("_target_index")]
		expected = _flat(position, destination) / maxf(actor.node.get("walk_speed"), 0.1)
		ledger.begin(actor.id, now, expected, destination)
		_reach_checks[actor.id] = now + REACH_CHECK_SECONDS

		return

	destination = ledger.destination_of(actor.id)
	elapsed = ledger.finish(actor.id, now)
	missing = _flat(position, destination)
	_reach_checks.erase(actor.id)

	if elapsed < 0.0 or missing <= ARRIVED_SHORT_DISTANCE:
		return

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

	_report.add_finding("trip_overdue", late["id"], "npc", now, position, detail)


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
