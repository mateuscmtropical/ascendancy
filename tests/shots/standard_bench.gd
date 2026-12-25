extends "res://tests/shots/play_bench.gd"
## A medição padrão de fps (tools_src/fps_standard.sh): sempre o mesmo roteiro, num lançamento só,
## para comparar uma versão com outra. Vila, morro e depois a mata mais densa do mapa, onde o fps é
## menor: parado, correndo, soco e chute, corte, bola de fogo perto e, por último porque destrói
## tudo, a explosão de carga cheia no ponto mais perto que o jogo deixa.
## Cada etapa sai numa linha: fps médio, o pior segundo, o 1% pior, GPU e CPU do desenho.
## [--spots=x,z/x,z/...] só mede parado, olhando em volta, em cada lugar (achar o mais pesado).

## A hora em que o jogo começa.
const TIME_OF_DAY: float = 0.18
const TOWN: Vector2 = Vector2(0.0, -13.0)
const MOUNTAIN: Vector2 = Vector2(770.0, -217.0)
const FOREST: Vector2 = Vector2(-1280.0, -768.0)
const WARMUP_SECONDS: float = 4.0
const RUN_SWEEP: float = deg_to_rad(35.0)
## Onde a bola de fogo e o corte batem, à frente do jogador.
const NEAR_AIM: float = 12.0
const BLOWS_PERIOD: float = 0.7
const CLEAVE_CHARGE: float = 1.5
const FIREBALL_CHARGE: float = 2.0
const BLAST_SECONDS: float = 10.0
const AFTER_SECONDS: float = 15.0
## Raios e clima iguais em toda rodada.
const RANDOM_SEED: int = 7


func _run() -> void:
	_start_game()
	_fix_chance()

	if _arguments.has("--spots"):
		await _compare_spots(_arguments["--spots"].split("/"))
	else:
		await _run_route()

	get_tree().quit()


func _run_route() -> void:
	await _arrive(TOWN, -PI / 2.0)
	await _record("vila", 8.0, _look_around)
	await _arrive(MOUNTAIN, PI / 2.0)
	await _record("morro", 8.0, _look_around)
	await _arrive(FOREST, 0.0)
	await _record("mata_parado", 5.0)
	_press_run()
	await _record("mata_correndo", 15.0, _sweep_running)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	await _arrive(FOREST, 0.0)
	_throw_blows(5.0)
	await _record("soco_e_chute", 5.0)
	_look_near()
	_cast(_player.get_node("CleaveSpell"), CLEAVE_CHARGE)
	await _record("corte", 7.0)
	_look_near()
	_cast(_player.get_node("FireballSpell"), FIREBALL_CHARGE)
	await _record("bola_de_fogo", 9.0)
	_face(0.0)
	_cast(_player.get_node("ExplosionSpell"), ExplosionSpell.FULL_CHARGE_SECONDS)
	await _record("explosao_carga", ExplosionSpell.FULL_CHARGE_SECONDS)
	await _record("explosao_estouro", BLAST_SECONDS)
	await _record("explosao_depois", AFTER_SECONDS)


func _fix_chance() -> void:
	seed(RANDOM_SEED)

	for node in _hub.find_children("*", "", true, false):
		if node.get(&"_random") is RandomNumberGenerator:
			(node.get(&"_random") as RandomNumberGenerator).seed = RANDOM_SEED


func _compare_spots(spots: PackedStringArray) -> void:
	for text in spots:
		var parts: PackedFloat64Array = text.split_floats(",")

		await _arrive(Vector2(parts[0], parts[1]), 0.0)
		await _record("lugar_%s" % text, 8.0, _look_around)


func _arrive(spot: Vector2, heading: float) -> void:
	await _go_to(spot)
	_hub.set_time_of_day(TIME_OF_DAY)
	_face(heading)
	await get_tree().create_timer(WARMUP_SECONDS).timeout


func _face(heading: float) -> void:
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, heading)

	_camera().look_toward(_camera().global_position + ahead)


func _look_near() -> void:
	var ahead: Vector3 = Vector3(0.0, 0.0, -NEAR_AIM)

	_camera().look_toward(_player.global_position + ahead)


func _camera() -> PlayerCamera:
	return _player.get_node("CameraYaw")


## Uma volta inteira em share (0 a 1) da etapa.
func _look_around(share: float) -> void:
	_camera().global_rotation.y = share * TAU


func _sweep_running(share: float) -> void:
	_camera().global_rotation.y = sin(share * TAU * 2.0) * RUN_SWEEP


func _throw_blows(seconds: float) -> void:
	for blow in floori(seconds / BLOWS_PERIOD):
		var event: InputEventAction = InputEventAction.new()

		event.action = &"attack_punch" if blow % 2 == 0 else &"attack_kick"
		event.pressed = true
		Input.parse_input_event(event)
		await get_tree().create_timer(BLOWS_PERIOD).timeout


func _cast(spell: Node, charge: float) -> void:
	spell.begin_charge()
	await get_tree().create_timer(charge).timeout
	spell.release()


## Mede seconds segundos chamando turn(0 a 1) a cada quadro, e imprime a linha da etapa.
func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
	var clock: RenderClock = RenderClock.new(get_viewport().get_viewport_rid())
	var frames: PackedFloat64Array = []
	var gpu: PackedFloat64Array = []
	var cpu: PackedFloat64Array = []
	var started_usec: int = Time.get_ticks_usec()
	var last_usec: int = started_usec
	var elapsed: float = 0.0

	_timeline.clear()

	while elapsed < seconds:
		if turn.is_valid():
			turn.call(elapsed / seconds)

		# Sem tela o motor não avisa que desenhou: vale o quadro do jogo (só o tempo dos scripts conta).
		await (
			get_tree().process_frame
			if DisplayServer.get_name() == "headless"
			else RenderingServer.frame_post_draw
		)
		frames.append((Time.get_ticks_usec() - last_usec) / MICROSECONDS_PER_MILLISECOND)
		gpu.append(clock.gpu_ms)
		cpu.append(clock.cpu_ms)
		clock.tick()
		last_usec = Time.get_ticks_usec()
		elapsed = (last_usec - started_usec) / (MICROSECONDS_PER_MILLISECOND * 1000.0)
		_count_in_timeline(floori(elapsed))

	_print_step(step, frames, [_median(gpu), _median(cpu)], floori(seconds))


func _print_step(
	step: String, frames: PackedFloat64Array, medians: Array[float], whole_seconds: int
) -> void:
	var slowest: PackedFloat64Array = frames.duplicate()

	slowest.sort()
	slowest.reverse()
	slowest.resize(maxi(ceili(frames.size() * WORST_SHARE), 1))
	print(
		(
			"BENCH padrao %s fps=%.0f pior_segundo=%d low1=%.0f gpu_ms=%.1f cpu_ms=%.1f"
			% [
				step,
				frames.size() * MILLISECONDS_PER_SECOND / _sum(frames),
				Array(_timeline.slice(0, whole_seconds)).min(),
				MILLISECONDS_PER_SECOND * slowest.size() / _sum(slowest),
				medians[0],
				medians[1],
			]
		)
	)
	print("BENCH segundos %s %s" % [step, _timeline])


static func _sum(values: PackedFloat64Array) -> float:
	return Array(values).reduce(func(total: float, value: float) -> float: return total + value)
