extends GutTest
## Lógica do simulador de IA (tests/sim): travamento, viagens, lutas, conferências de posição,
## argumentos e relatório. Não carrega mundo nenhum.


func test_stuck_is_reported_once_after_the_limit_and_clears_when_moving() -> void:
	var detector: SimStuckDetector = SimStuckDetector.new(0.5, 8.0)
	var here: Vector3 = Vector3(3.0, 0.0, 3.0)

	assert_eq(detector.sample("cow", 0.0, here, true), 0.0)
	assert_eq(detector.sample("cow", 7.9, here, true), 0.0, "ainda dentro do limite")
	assert_almost_eq(detector.sample("cow", 8.5, here, true), 8.5, 0.001)
	assert_eq(detector.sample("cow", 12.0, here, true), 0.0, "só um aviso por episódio")
	assert_eq(detector.stuck_ids(), ["cow"] as Array[String])

	detector.sample("cow", 13.0, here + Vector3.RIGHT * 2.0, true)

	assert_eq(detector.stuck_ids(), [] as Array[String], "andou: episódio acabou")


func test_standing_still_without_wanting_to_move_is_never_stuck() -> void:
	var detector: SimStuckDetector = SimStuckDetector.new(0.5, 8.0)

	for second in 40:
		assert_eq(detector.sample("cow", float(second), Vector3.ZERO, false), 0.0)


func test_wanting_to_move_again_restarts_the_clock() -> void:
	var detector: SimStuckDetector = SimStuckDetector.new(0.5, 8.0)

	detector.sample("npc", 0.0, Vector3.ZERO, true)
	detector.sample("npc", 6.0, Vector3.ZERO, false)

	assert_eq(detector.sample("npc", 12.0, Vector3.ZERO, true), 0.0, "o relógio recomeçou")


func test_trip_is_overdue_only_after_factor_times_expected_plus_slack() -> void:
	var ledger: SimTripLedger = SimTripLedger.new()

	ledger.begin("npc", 10.0, 10.0, Vector3.ONE)

	assert_eq(ledger.newly_overdue(49.0, 3.0, 10.0).size(), 0, "limite é 10 x 3 + 10 = 40 s depois")
	assert_eq(ledger.newly_overdue(51.0, 3.0, 10.0).size(), 1)
	assert_eq(ledger.newly_overdue(60.0, 3.0, 10.0).size(), 0, "avisa uma vez")


func test_finished_trip_reports_duration_and_leaves_the_ledger() -> void:
	var ledger: SimTripLedger = SimTripLedger.new()

	ledger.begin("npc", 5.0, 10.0, Vector3.ONE)

	assert_almost_eq(ledger.finish("npc", 25.0), 20.0, 0.001)
	assert_eq(ledger.completed, 1)
	assert_almost_eq(ledger.worst_ratio, 2.0, 0.001)
	assert_eq(ledger.finish("npc", 30.0), -1.0)
	assert_eq(ledger.open_count(), 0)


func test_encounter_runs_from_leaving_calm_until_calm_again() -> void:
	var log: SimEncounterLog = SimEncounterLog.new()

	log.on_state("b", 0.0, "REST")
	log.on_state("b", 10.0, "ALERT")
	log.on_state("b", 12.0, "CHASE")
	log.on_state("b", 30.0, "RETURN")
	log.on_state("b", 50.0, "REST")

	assert_eq(log.episodes.size(), 1)
	assert_almost_eq(log.episodes[0]["seconds"], 40.0, 0.001)
	assert_eq(log.too_long(30.0).size(), 1)
	assert_eq(log.too_long(60.0).size(), 0)


func test_encounter_cut_by_the_end_is_closed_as_cut_and_not_short() -> void:
	var log: SimEncounterLog = SimEncounterLog.new()

	log.on_state("b", 100.0, "ALERT")
	log.finish(101.0)

	assert_true(log.episodes[0]["was_cut"])
	assert_eq(log.too_short(5.0).size(), 0)


func test_encounter_flapping_needs_count_starts_inside_the_window() -> void:
	var log: SimEncounterLog = SimEncounterLog.new()

	for index in 4:
		log.on_state("b", index * 10.0, "ALERT")
		log.on_state("b", index * 10.0 + 3.0, "REST")

	assert_eq(log.flapping(4, 60.0).size(), 1)
	assert_eq(log.flapping(4, 20.0).size(), 0)
	assert_eq(log.too_short(5.0).size(), 4, "cada luta durou 3 s")


func test_obstacle_index_uses_the_ground_plane_and_the_radius() -> void:
	var blockers: PackedVector3Array = PackedVector3Array(
		[Vector3(0.0, 0.0, 1.0), Vector3(10.0, 10.0, 2.0)]
	)

	assert_eq(SimChecks.obstacle_index(Vector3(0.5, 7.0, 0.0), blockers), 0, "altura não conta")
	assert_eq(SimChecks.obstacle_index(Vector3(10.0, 0.0, 11.5), blockers), 1)
	assert_eq(SimChecks.obstacle_index(Vector3(5.0, 0.0, 5.0), blockers), -1)


func test_outside_pen_and_below_ground_respect_margin_and_unloaded_ground() -> void:
	var pen: Rect2 = Rect2(0.0, 0.0, 10.0, 10.0)

	assert_false(SimChecks.is_outside_pen(Vector3(10.5, 0.0, 5.0), pen, 1.0))
	assert_true(SimChecks.is_outside_pen(Vector3(11.5, 0.0, 5.0), pen, 1.0))
	assert_true(SimChecks.is_below_ground(0.0, 1.0, 0.6))
	assert_false(SimChecks.is_below_ground(0.5, 1.0, 0.6))
	assert_false(SimChecks.is_below_ground(-50.0, NAN, 0.6), "chão não carregado não acusa")


func test_herd_spread_is_the_widest_distance_to_the_center() -> void:
	var members: Array[Vector3] = [Vector3(-10.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)]

	assert_almost_eq(SimChecks.herd_spread(members), 10.0, 0.001)
	assert_eq(SimChecks.herd_spread([Vector3.ONE] as Array[Vector3]), 0.0)


func test_options_parse_values_flags_and_defaults() -> void:
	var options: SimOptions = SimOptions.parse(
		PackedStringArray(["--seed=77", "--minutes=1.5", "--scene=wilds", "--cost-probe=false"])
	)
	var defaults: SimOptions = SimOptions.parse(PackedStringArray())

	assert_eq(options.world_seed, 77)
	assert_almost_eq(options.minutes, 1.5, 0.001)
	assert_eq(options.scene_name, "wilds")
	assert_false(options.cost_probe)
	assert_eq(options.output_path, "sim_out/wilds_seed77.json")
	assert_eq(defaults.scene_name, "hub")
	assert_true(defaults.cost_probe)


func test_report_caps_stored_findings_but_keeps_counting() -> void:
	var report: SimReport = SimReport.new()

	for index in SimReport.MAX_FINDINGS_PER_TYPE + 5:
		report.add_finding("stuck", "a%d" % index, "npc", 1.0, Vector3.ONE)

	assert_eq(report.findings.size(), SimReport.MAX_FINDINGS_PER_TYPE)
	assert_eq(report.counts_by_type["stuck"], SimReport.MAX_FINDINGS_PER_TYPE + 5)


func test_report_series_stats_and_worst_ticks_are_sorted() -> void:
	var report: SimReport = SimReport.new()
	var stats: Dictionary = SimReport.series_stats(PackedFloat32Array([1.0, 2.0, 3.0, 10.0]))

	for index in 20:
		report.record_tick(float(index), float(index), 0.5)

	assert_almost_eq(stats["avg"], 4.0, 0.001)
	assert_almost_eq(stats["max"], 10.0, 0.001)
	assert_eq(report.to_dictionary([])["perf"]["worst_ticks"][0]["ms"], 19.0)
	assert_eq(report.to_dictionary([])["perf"]["worst_ticks"].size(), SimReport.SPIKE_COUNT)


func test_report_json_roundtrips_through_the_file() -> void:
	var report: SimReport = SimReport.new()
	var path: String = "user://sim_test_report.json"
	var parsed: Dictionary

	report.add_finding("stuck", "cow", "farm_animal", 12.34, Vector3(1.0, 2.0, 3.0))
	report.write_json(path, [])
	parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	DirAccess.remove_absolute(path)

	assert_eq(parsed["counts"]["stuck"], 1.0)
	assert_eq(parsed["findings"][0]["position"], [1.0, 2.0, 3.0])
	assert_eq(parsed["findings"][0]["time"], 12.3)


func test_cost_probe_subtracts_each_kind_from_the_all_on_average() -> void:
	var fake: Node = autofree(Node.new())
	var probe: SimCostProbe = SimCostProbe.new({"cow": [fake]} as Dictionary[String, Array])
	var costs_by_window: Array[float] = [10.0, 6.0, 10.0]
	var finished: bool = false

	for window_ms in costs_by_window:
		for tick in SimCostProbe.WINDOW_TICKS:
			finished = probe.tick(window_ms)

	assert_true(finished)
	assert_almost_eq(probe.results()["cost_ms_by_kind"]["cow"], 4.0, 0.001)
	assert_false(fake.is_processing(), "o nó voltou ao que era")


func test_travel_log_flags_active_actors_that_never_left_the_spot() -> void:
	var log: SimTravelLog = SimTravelLog.new()
	var idle: Array[Dictionary]

	for step in 100:
		log.add("stuck_cow", "farm_animal", Vector3(2.0, 0.0, 2.0), true, 2.0)
		log.add("walker", "npc", Vector3(float(step), 0.0, 0.0), true, 2.0)
		log.add("far_cow", "wild_animal", Vector3(5.0, 0.0, 5.0), false, 2.0)

	idle = log.idle(120.0, 1.0)

	assert_eq(idle.size(), 1, "só o ativo e parado; o congelado não conta tempo")
	assert_eq(idle[0]["id"], "stuck_cow")
	assert_almost_eq(idle[0]["active_seconds"], 200.0, 0.001)
	assert_almost_eq(log.travelled("walker"), 99.0, 0.001)


## Rota de pausa zero: o morador passa pela parada em um quadro, que a leitura a cada 0,25 s não vê.
## Cada ponto da rota tem de fechar a viagem anterior e abrir a seguinte, senão a viagem fica
## aberta por vários pontos e acusa atraso e chegada longe do ponto que nunca aconteceram.
func test_walker_without_pause_closes_and_opens_a_trip_at_every_route_point() -> void:
	var report: SimReport = SimReport.new()
	var trips: SimNpcTrips = SimNpcTrips.new(report)
	var walker: WalkingNpc = WalkingNpc.new()
	var actor: SimActor = SimActor.new("npc:walker", SimActor.Kind.NPC, walker)

	walker.route = PackedVector3Array([Vector3.ZERO, Vector3(4, 0, 0), Vector3(8, 0, 0)])
	walker._target_index = 1
	trips.on_state(actor, "walking:1", Vector3.ZERO, 0.0)
	walker._target_index = 2
	trips.on_state(actor, "walking:2", Vector3(3.8, 0, 0), 3.0)

	assert_eq(trips.ledger.completed, 1, "o primeiro ponto fechou a primeira viagem")
	assert_eq(trips.ledger.destination_of("npc:walker"), Vector3(8, 0, 0), "abriu a viagem ao 2")
	assert_eq(report.counts_by_type.get("arrived_short", 0), 0, "chegou ao ponto")

	walker._target_index = 0
	trips.on_state(actor, "walking:0", Vector3(5.0, 0, 0), 6.0)

	assert_eq(report.counts_by_type.get("arrived_short", 0), 1, "trocou de ponto a 3 m do ponto 2")

	walker.free()
