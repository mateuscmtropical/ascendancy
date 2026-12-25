extends "res://tests/shots/action_bench.gd"
## As cenas fixas da fase de fps (ordem do dono, 25/12): a cidade inicial, o campo aberto, a mata de
## noite com chuva e o combate com vários bichos, cada uma com a câmera parada no mesmo ponto; e a
## corrida em linha reta, que é onde o mundo carrega. Uma linha por cena com o tempo de quadro, da
## placa e do processador, os desenhos, os triângulos e a memória de vídeo; [--shots=pasta] salva a
## foto de cada uma (a mesma câmera, para comparar antes e depois) e [--why], onde o tempo foi.
## [--only=cidade,campo,chuva,combate,corrida] só essas. Nas de câmera parada, depois da medida:
## [--toggle=nome,...] cada opção de BenchToggles ligada e desligada no mesmo lugar e [--costs] cada
## parte do mundo (BenchCosts). O tempo por passe da placa sai com --gpu-profile, do próprio motor.
## O alvo é um notebook com RTX 3060 de 6 GB.

const HOLD_SECONDS: float = 8.0
const NIGHT: float = 0.95
## Chove forte sem raio que caia (Storm.BOLTS_FROM): raio quebra árvore e cada rodada seria outra.
const RAIN: float = 0.56
const RAIN_SECONDS: float = 4.0
const MOB: Array[Creature.Species] = [
	Creature.Species.WOLF,
	Creature.Species.GOBLIN,
	Creature.Species.WOLF,
	Creature.Species.SLIME,
	Creature.Species.GOBLIN,
	Creature.Species.BOAR,
	Creature.Species.WOLF,
	Creature.Species.GOBLIN,
	Creature.Species.SLIME,
	Creature.Species.BANDIT,
	Creature.Species.WOLF,
	Creature.Species.GOBLIN,
]
const MOB_AWAY: Vector2 = Vector2(6.0, 11.0)
const FIGHT_SECONDS: float = 12.0
const RUN_FROM: Vector2 = Vector2(1500.0, -1470.0)
const RUN_SECONDS: float = 45.0
const BYTES_PER_MB: float = 1048576.0


func _run_route() -> void:
	var chosen: PackedStringArray = _arguments.get("--only", "").split(",", false)
	var scenes: Dictionary[String, Callable] = {
		"cidade": _hold_town,
		"campo": _hold_field,
		"chuva": _hold_rain,
		"combate": _hold_fight,
		"corrida": _run_ahead,
	}

	(_player.get_node(^"PlayerCombat") as PlayerCombat).vitals.god_mode = true

	for scene in scenes:
		if chosen.is_empty() or scene in chosen:
			await scenes[scene].call()


func _hold_town() -> void:
	await _arrive(TOWN, -PI / 2.0)
	await _record("cidade", HOLD_SECONDS)
	await _study("cidade")


func _hold_field() -> void:
	await _arrive(_find_field(), 0.0)
	await _record("campo", HOLD_SECONDS)
	await _study("campo")


func _hold_rain() -> void:
	await _arrive(FOREST, 0.0)
	_hub.set_time_of_day(NIGHT)
	_hub._world.storm.gather(RAIN)
	await get_tree().create_timer(RAIN_SECONDS).timeout
	await _record("chuva", HOLD_SECONDS)
	await _study("chuva")
	_hub._world.storm.clear()
	_hub._world.storm.restore()


## Onde o tempo da cena vai, com a câmera parada (as opções de estudo do cabeçalho).
func _study(step: String) -> void:
	var toggles: BenchToggles

	print("BENCH estudo %s" % step)

	if _arguments.has("--toggle"):
		toggles = _all_toggles()

		for toggle_name in _arguments["--toggle"].split(",", false):
			await _measure_toggle(
				toggle_name,
				toggles.by_name[toggle_name],
				(_player.get_node("CameraYaw") as Node3D).global_rotation.y,
				get_viewport().get_viewport_rid()
			)

	if _arguments.has("--costs"):
		await BenchCosts.new(_hub).print_all()


## O bando todo em volta do herói, que bate de espada sem parar.
func _hold_fight() -> void:
	var rings: CreatureRings = _hub.get_node("OpenWorld/Creatures")
	var pack: Array[Creature] = []

	await _arrive(_find_field(), 0.0)

	for index in MOB.size():
		var creature: Creature = Creature.new()
		var away: float = lerpf(MOB_AWAY.x, MOB_AWAY.y, fposmod(index * 0.37, 1.0))
		var out: Vector2 = Vector2.from_angle(TAU * index / MOB.size()) * away
		var spot: Vector3 = _player.global_position + Vector3(out.x, 0.0, out.y)

		creature.species = MOB[index]
		creature.ground = rings.ground
		creature.is_water = rings.is_water
		creature.prey = _player
		creature.group = pack
		creature.position = Vector3(spot.x, rings.ground.call(spot.x, spot.z), spot.z)
		pack.append(creature)
		_hub.add_child(creature)

	_tap(&"toggle_weapon")
	await get_tree().create_timer(1.5).timeout
	_repeat(&"attack_punch", floori(FIGHT_SECONDS / BLOWS_PERIOD), BLOWS_PERIOD)
	await _record("combate", FIGHT_SECONDS)
	_tap(&"toggle_weapon")

	for creature: Variant in pack:
		if is_instance_valid(creature):
			creature.queue_free()


func _run_ahead() -> void:
	await _arrive(RUN_FROM, 0.0)
	_press_run()
	await _record("corrida", RUN_SECONDS)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")


func _print_step(
	step: String, frames: PackedFloat64Array, medians: Array[float], whole_seconds: int
) -> void:
	super._print_step(step, frames, medians, whole_seconds)
	print(
		(
			"BENCH cena %s media=%.1f ms acima_de_33ms=%d acima_de_50ms=%d desenhos=%d tris_m=%.2f"
			% [
				step,
				_sum(frames) / frames.size(),
				_count_over(frames, 33.4),
				_count_over(frames, 50.0),
				_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
			]
		)
	)
	print(
		(
			"BENCH memoria %s video_mb=%.0f texturas_mb=%.0f malhas_mb=%.0f nos=%d corpos=%d"
			% [
				step,
				_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / BYTES_PER_MB,
				_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / BYTES_PER_MB,
				_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / BYTES_PER_MB,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
			]
		)
	)


static func _info(what: RenderingServer.RenderingInfo) -> int:
	return RenderingServer.get_rendering_info(what)


static func _count_over(frames: PackedFloat64Array, limit: float) -> int:
	var count: int = 0

	for frame in frames:
		count += int(frame > limit)

	return count
