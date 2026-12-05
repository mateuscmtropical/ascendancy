class_name SimRunner
extends RefCounted
## Roda a simulação de um mundo: carrega a cena, espera o mundo assentar, anda com o robô, lê os
## atores várias vezes por segundo de jogo e anota os achados no SimReport. Quem chama (sim_main)
## só repassa cada passo de física; o relógio da simulação é a soma dos passos (igual em toda
## máquina), nunca o relógio real.

enum Phase { SETTLE, RUN, COST, DONE }

const SAMPLE_SECONDS: float = 0.25
const GEOMETRY_SECONDS: float = 1.0
const RESCAN_SECONDS: float = 5.0
const MIN_SETTLE_TICKS: int = 30
const LONG_FIGHT_SECONDS: float = 90.0
const SHORT_FIGHT_SECONDS: float = 2.5
const FLAP_COUNT: int = 4
const FLAP_WINDOW_SECONDS: float = 60.0
const PEN_MARGIN: float = 1.0
const BELOW_GROUND: float = 0.6
const HERD_SPREAD_LIMIT: float = 30.0
const MAX_EPISODES_LISTED: int = 40
const PROGRESS_SECONDS: float = 60.0
## Ativo por tanto tempo sem andar tanto: nunca passeou (vale para moradores e bichos).
const IDLE_MIN_ACTIVE_SECONDS: float = 120.0
const IDLE_MAX_TRAVEL: float = 1.0
const IDLE_KINDS: Array[String] = ["npc", "farm_animal", "wild_animal"]

var options: SimOptions
var report: SimReport = SimReport.new()
var phase: Phase = Phase.SETTLE

var _tree: SceneTree
var _errors: SimErrorLog
var _profile: Dictionary
var _world: Node
var _fauna: Node
var _lair: Node
var _bot: SimPlayerBot
var _geometry: SimGeometryProbe = SimGeometryProbe.new()
var _detector: SimStuckDetector
var _npc_trips: SimNpcTrips
var _travel: SimTravelLog = SimTravelLog.new()
var _encounters: SimEncounterLog = SimEncounterLog.new()
var _cost_probe: SimCostProbe
var _actors: Dictionary[String, SimActor] = {}
var _last_state: Dictionary[String, String] = {}
var _active: Dictionary[String, bool] = {}
var _herd_peak: Dictionary[String, float] = {}
var _now: float = 0.0
var _end_seconds: float = 0.0
var _sample_timer: float = 0.0
var _geometry_timer: float = 0.0
var _rescan_timer: float = 0.0
var _progress_timer: float = 0.0
var _ticks: int = 0
var _is_booted: bool = false
var _wall_start_msec: int = 0
var _last_tick_usec: int = 0
var _overhead_usec: int = 0
var _bot_start: Vector3 = Vector3.ZERO
var _phase_steps: Dictionary[Phase, Callable] = {
	Phase.SETTLE: _tick_settle,
	Phase.RUN: _tick_run,
	Phase.COST: _tick_cost,
	Phase.DONE: _tick_done,
}
var _state_handlers: Dictionary[SimActor.Kind, Callable] = {
	SimActor.Kind.NPC: _on_npc_state,
	SimActor.Kind.BOITATA: _on_boitata_state,
}


func _init(tree: SceneTree, sim_options: SimOptions, error_log: SimErrorLog) -> void:
	_tree = tree
	options = sim_options
	_errors = error_log
	_detector = SimStuckDetector.new(0.5, options.stuck_seconds)
	_npc_trips = SimNpcTrips.new(report)
	_end_seconds = options.minutes * 60.0


## Instancia o mundo. Falso se o nome da cena não existe.
func load_world() -> bool:
	var scene: PackedScene

	_profile = SimScenes.profile(options.scene_name)

	if _profile.is_empty():
		return false

	scene = load(_profile["path"])
	_world = scene.instantiate()
	_tree.root.add_child(_world)
	_wall_start_msec = Time.get_ticks_msec()
	_last_tick_usec = Time.get_ticks_usec()

	return true


func is_done() -> bool:
	return phase == Phase.DONE


## Um passo de física. Devolve verdadeiro quando acabou tudo.
func tick(delta: float) -> bool:
	var tick_step: Callable = _phase_steps[phase]

	tick_step.call(delta)

	return phase == Phase.DONE


func _tick_settle(_delta: float) -> void:
	var waited_seconds: float = (Time.get_ticks_msec() - _wall_start_msec) / 1000.0
	var is_ready: bool

	if not _world.is_node_ready():
		return

	if not _is_booted:
		_is_booted = true
		(_profile["boot"] as Callable).call(_world)

		return

	is_ready = _world.call("is_settled") and _ticks > MIN_SETTLE_TICKS
	_ticks += 1

	if not is_ready and waited_seconds < options.settle_seconds:
		return

	report.meta["settled"] = is_ready
	report.meta["settle_wall_seconds"] = snappedf(waited_seconds, 0.1)
	_begin_run()


func _begin_run() -> void:
	var player: Node3D = _world.get_node(_profile["player"]) as Node3D
	var streamer: Node = _world.get_node(_profile["streamer"])

	_fauna = _world.get_node(_profile["fauna"])
	_lair = _world.get_node_or_null("OpenWorld/BoitataLair")
	_bot = SimPlayerBot.new(options.world_seed)
	_bot.player = player
	player.set_physics_process(false)
	_bot.ground = Callable(streamer, "height_at")
	_bot.boitata_provider = _current_boitata
	_bot.roam_radius = _profile["roam_radius"]
	_bot_start = player.global_position
	_bot.interest_points = _interest_points()
	_bot.start(_bot_start)
	_rescan_actors()
	_now = 0.0
	_ticks = 0
	_wall_start_msec = Time.get_ticks_msec()
	_last_tick_usec = Time.get_ticks_usec()
	Engine.time_scale = options.speed
	Engine.max_physics_steps_per_frame = maxi(8, int(options.speed * 2.0))
	phase = Phase.RUN


func _tick_run(delta: float) -> void:
	var tick_start: int = Time.get_ticks_usec()
	var wall_ms: float = (tick_start - _last_tick_usec) / 1000.0
	var physics_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0

	_now += delta
	_errors.now = _now
	_ticks += 1
	report.record_tick(_now, wall_ms, physics_ms)
	_bot.step(delta)
	_advance_timers(delta)

	if _now >= _end_seconds:
		_finish_run()

	_overhead_usec += Time.get_ticks_usec() - tick_start
	_last_tick_usec = Time.get_ticks_usec()


func _advance_timers(delta: float) -> void:
	_sample_timer += delta
	_geometry_timer += delta
	_rescan_timer += delta
	_progress_timer += delta

	if _progress_timer >= PROGRESS_SECONDS:
		_progress_timer = 0.0
		print("[sim] t=%ds %s findings=%s" % [int(_now), _bot.describe(), report.counts_by_type])

	if _rescan_timer >= RESCAN_SECONDS:
		_rescan_timer = 0.0
		_rescan_actors()
		_check_herds()

	if _sample_timer < SAMPLE_SECONDS:
		return

	_sample_timer = 0.0
	_sample_actors(_geometry_timer >= GEOMETRY_SECONDS)
	_npc_trips.check(_now, _actors)

	if _geometry_timer >= GEOMETRY_SECONDS:
		_geometry_timer = 0.0


func _tick_cost(delta: float) -> void:
	var tick_start: int = Time.get_ticks_usec()
	var wall_ms: float = (tick_start - _last_tick_usec) / 1000.0

	_bot.step(delta)
	_last_tick_usec = Time.get_ticks_usec()

	if _cost_probe.tick(wall_ms):
		report.extra["cost_probe"] = _cost_probe.results()
		phase = Phase.DONE


func _tick_done(_delta: float) -> void:
	pass


func _finish_run() -> void:
	var wall_seconds: float = (Time.get_ticks_msec() - _wall_start_msec) / 1000.0

	Engine.time_scale = 1.0
	_encounters.finish(_now)
	_encounters.report_findings(
		report, LONG_FIGHT_SECONDS, FLAP_COUNT, FLAP_WINDOW_SECONDS, SHORT_FIGHT_SECONDS
	)
	report.extra["fight_episodes"] = _encounters.episodes.slice(0, MAX_EPISODES_LISTED)
	_travel.report_findings(report, _now, IDLE_MIN_ACTIVE_SECONDS, IDLE_MAX_TRAVEL, IDLE_KINDS)
	_fill_meta(wall_seconds)
	_start_cost_probe()


func _interest_points() -> Array[Vector3]:
	var points: Array[Vector3] = [_bot_start]

	if _lair != null:
		points.append(_lair.get("home"))

	return points


func _current_boitata() -> Boitata:
	return _lair.call("boitata") as Boitata if _lair != null else null


## Junta os atores de agora com os que já eram seguidos: quem sumiu é esquecido, quem é novo (ou
## trocou de nó, como o Boitatá que dormiu e acordou) começa do zero.
func _rescan_actors() -> void:
	var current: Dictionary[String, SimActor] = SimActorScan.scan(
		_world, _profile["static_roots"], _fauna, _lair
	)

	for actor_id in _actors.keys():
		var kept: bool = current.has(actor_id) and current[actor_id].node == _actors[actor_id].node

		if not kept:
			_forget(actor_id)

	for actor_id in current:
		if not _actors.has(actor_id):
			_actors[actor_id] = current[actor_id]


func _forget(actor_id: String) -> void:
	_detector.forget(actor_id)
	_encounters.abandon(actor_id, _now)
	_actors.erase(actor_id)
	_last_state.erase(actor_id)
	_npc_trips.forget(actor_id, _now)


func _sample_actors(do_geometry: bool) -> void:
	var space: PhysicsDirectSpaceState3D = _tree.root.get_world_3d().direct_space_state

	for actor: SimActor in _actors.values():
		var sample: Dictionary

		if not actor.is_alive():
			continue

		sample = actor.read()
		_watch_motion(actor, sample)
		_watch_state(actor, sample)

		if do_geometry:
			_watch_geometry(actor, sample, space)


func _watch_motion(actor: SimActor, sample: Dictionary) -> void:
	var is_active: bool = not sample.get("is_frozen", false)

	_travel.add(actor.id, actor.kind_name(), sample["position"], is_active, SAMPLE_SECONDS)
	var stalled: float = _detector.sample(actor.id, _now, sample["position"], sample["wants_move"])

	if stalled > 0.0:
		report.add_finding(
			"stuck",
			actor.id,
			actor.kind_name(),
			_now,
			sample["position"],
			{"stalled_seconds": snappedf(stalled, 0.1), "state": sample["state"]}
		)


func _watch_state(actor: SimActor, sample: Dictionary) -> void:
	var state: String = sample["state"]
	var handler: Callable

	if _last_state.get(actor.id, "") == state:
		return

	_last_state[actor.id] = state
	handler = _state_handlers.get(actor.kind, Callable())

	if handler.is_valid():
		handler.call(actor, state, sample)


func _watch_geometry(actor: SimActor, sample: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	var position: Vector3 = sample["position"]
	var blockers: PackedVector3Array = sample.get("blockers", PackedVector3Array())
	var ground_height: float = sample.get("ground", NAN)
	var has_ground_data: bool = sample.has("ground")
	var embedded_in: String = _geometry.embedded_in(
		space, position, SimActor.PROBE_HEIGHT_BY_KIND[actor.kind]
	)
	var obstacle: int = SimChecks.obstacle_index(position, blockers)
	var is_outside: bool = (
		sample.has("pen") and SimChecks.is_outside_pen(position, sample["pen"], PEN_MARGIN)
	)
	var is_below: bool = SimChecks.is_below_ground(position.y, ground_height, BELOW_GROUND)
	var has_no_floor: bool = (
		not has_ground_data
		and actor.kind != SimActor.Kind.BOITATA
		and not _geometry.has_floor(space, position)
	)

	_condition(
		"inside_obstacle",
		actor,
		obstacle >= 0,
		position,
		{"obstacle": _blocker_at(blockers, obstacle)}
	)
	_condition("outside_pen", actor, is_outside, position, {"pen": sample.get("pen", Rect2())})
	_condition("below_ground", actor, is_below, position, {"ground": ground_height})
	_condition("no_floor", actor, has_no_floor, position)
	_condition(
		"embedded_in_solid", actor, not embedded_in.is_empty(), position, {"body": embedded_in}
	)


static func _blocker_at(blockers: PackedVector3Array, index: int) -> Array:
	return [] if index < 0 else [blockers[index].x, blockers[index].y, blockers[index].z]


## Anota o achado quando a condição começa; só anota de novo depois que ela passou.
func _condition(
	type: String, actor: SimActor, is_true: bool, position: Vector3, detail: Dictionary = {}
) -> void:
	var key: String = type + "|" + actor.id

	if not is_true:
		_active.erase(key)

		return

	if _active.has(key):
		return

	_active[key] = true
	report.add_finding(type, actor.id, actor.kind_name(), _now, position, detail)


func _on_npc_state(actor: SimActor, state: String, sample: Dictionary) -> void:
	_npc_trips.on_state(actor, state, sample["position"], _now)


func _on_boitata_state(actor: SimActor, state: String, sample: Dictionary) -> void:
	_encounters.on_state(actor.id, _now, state, sample["position"])


## Rebanho do mundo gerado: o mais espalhado de cada um e quem passou do limite.
func _check_herds() -> void:
	var members: Dictionary[String, Array] = {}

	for actor: SimActor in _actors.values():
		if actor.kind == SimActor.Kind.WILD_ANIMAL and actor.is_alive():
			var herd_id: String = actor.node.name.rsplit("_", true, 1)[0]

			members.get_or_add(herd_id, []).append(actor.node.global_position)

	for herd_id in members:
		var spread: float = SimChecks.herd_spread(Array(members[herd_id], TYPE_VECTOR3, "", null))

		_herd_peak[herd_id] = maxf(_herd_peak.get(herd_id, 0.0), spread)

		if spread > HERD_SPREAD_LIMIT and not _active.has("herd|" + herd_id):
			_active["herd|" + herd_id] = true
			report.add_finding(
				"herd_scattered",
				herd_id,
				"wild_animal",
				_now,
				members[herd_id][0],
				{"spread": snappedf(spread, 0.1), "members": members[herd_id].size()}
			)


func _fill_meta(wall_seconds: float) -> void:
	var peaks: Array = _herd_peak.values()
	var meta_now: Dictionary = report.meta
	var run_meta: Dictionary = {
		"scene": options.scene_name,
		"seed": options.world_seed,
		"minutes": options.minutes,
		"speed": options.speed,
		"sim_seconds": snappedf(_now, 0.1),
		"wall_seconds": snappedf(wall_seconds, 0.1),
		"engine": Engine.get_version_info()["string"],
		"actors_at_end": _count_by_kind(),
		"nodes_at_end": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"sampler_ms_per_tick": snappedf(_overhead_usec / 1000.0 / maxf(_ticks, 1), 0.001),
		"player_travelled_m": snappedf(_bot.traveled, 1.0),
		"bot_goals_reached": _bot.goals_reached,
		"bot_skirmishes": _bot.skirmishes,
	}

	peaks.sort()
	meta_now.merge(run_meta, true)
	report.extra["trips"] = {
		"completed": _npc_trips.ledger.completed,
		"still_open": _npc_trips.ledger.open_count(),
		"worst_ratio": snappedf(_npc_trips.ledger.worst_ratio, 0.01),
	}
	report.extra["still_stuck_at_end"] = _detector.stuck_ids()
	report.extra["herd_spread_max"] = snappedf(peaks[-1], 0.1) if not peaks.is_empty() else 0.0


func _count_by_kind() -> Dictionary:
	var counts: Dictionary = {}

	for actor: SimActor in _actors.values():
		counts[actor.kind_name()] = int(counts.get(actor.kind_name(), 0)) + 1

	return counts


func _start_cost_probe() -> void:
	var nodes_by_kind: Dictionary[String, Array] = {}

	for actor: SimActor in _actors.values():
		if actor.is_alive():
			nodes_by_kind.get_or_add(actor.kind_name(), []).append(actor.node)

	if not options.cost_probe or nodes_by_kind.is_empty():
		phase = Phase.DONE

		return

	_cost_probe = SimCostProbe.new(nodes_by_kind)
	phase = Phase.COST
