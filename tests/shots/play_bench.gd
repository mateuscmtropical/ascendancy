extends Node
## Mede fps jogando: o jogador corre pelo mundo aberto fora da vila com a câmera do ombro girando
## devagar de um lado para o outro (o que o jogador vê, com o mundo carregando em volta).
## Janela fora da tela (tools_src/fps_bench.sh com BENCH_SCENE). Argumentos (depois de --):
## [--start=x,z] [--heading=graus] (0 = norte, -Z; 90 = oeste) [--seconds=20] [--warmup=4]
## [--sweep=graus] (meia abertura do giro da câmera) [--walk] (trote em vez de corrida)
## [--time-of-day=0.25]. Imprime fps médio, 1% pior, mediana da GPU e da CPU de render e o fps de
## cada segundo (BENCH timeline: o tranco das magias aparece ali).
## Destruição: [--ruins=metros] começa a essa distância ao sul do campo de ruínas, virado para ele
## (mira nele); [--stand] fica parado; [--spell=t,carga] [--cleave=t,carga] [--fireball=t,carga]
## disparam a magia de verdade do jogador t segundos depois do começo da medida (várias com
## t,carga/t,carga); sem --ruins a mira fica AIM_AHEAD metros à frente, no chão.
## Gargalo: [--no-shadow-mesh=Ground,...] tira a sombra das malhas com esse nome (sem o número).
## Rodada completa num lançamento só: [--scenarios=ruinas_magias,mundo_correndo,mundo_explosao]
## (ou --scenarios=all) roda cada cenário de SCENARIOS em seguida, cada linha com o nome dele; os
## outros argumentos valem para todos.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const PROBE_HEIGHT: float = 400.0
const SWEEP_PERIOD_SECONDS: float = 9.0
const MILLISECONDS_PER_SECOND: float = 1000.0
const MICROSECONDS_PER_MILLISECOND: float = 1000.0
const WORST_SHARE: float = 0.01
## O mundo em volta tem esse tempo para assentar; depois mede assim mesmo (e avisa).
const SETTLE_LIMIT_MSEC: int = 45000
const AIM_AHEAD: float = 25.0
## Cenários prontos (argumentos de cada um): destruição de perto com as três magias, correr no
## mundo aberto girando a câmera, e correr soltando a explosão de longe (cai a AIM_AHEAD metros,
## na mata).
const SCENARIOS: Dictionary[String, Dictionary] = {
	"ruinas_magias":
	{
		"--ruins": "25",
		"--stand": "",
		"--sweep": "0",
		"--seconds": "18",
		"--cleave": "2,1.5",
		"--fireball": "6,2",
		"--spell": "10,2.5",
	},
	"mundo_correndo": {"--start": "-130,-57", "--seconds": "15"},
	"mundo_explosao":
	{
		"--start": "-130,-57",
		"--heading": "180",
		"--sweep": "0",
		"--seconds": "16",
		"--spell": "3,2.5"
	},
}
## Gargalo da sombra: [--shadow-filter=hard|low|medium|high] [--shadow-atlas=2048] (separa o
## custo de filtrar a sombra em cada pixel do de desenhar o mapa).
const SHADOW_FILTERS: Dictionary[String, RenderingServer.ShadowQuality] = {
	"hard": RenderingServer.SHADOW_QUALITY_HARD,
	"low": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	"medium": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	"high": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
}
## Argumento -> magia do jogador que ele dispara (carrega em t, solta depois da carga).
const SPELL_NODES: Dictionary[String, String] = {
	"--spell": "ExplosionSpell",
	"--cleave": "CleaveSpell",
	"--fireball": "FireballSpell",
}

var _arguments: Dictionary[String, String] = {}
var _hub: Hub
var _player: PlayerController
var _aim: Vector3 = Vector3.INF
var _label: String = "play"
var _timeline: PackedInt32Array = []


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_read_arguments()
	_run()


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""


func _run() -> void:
	var common: Dictionary[String, String] = _arguments.duplicate()
	var wanted: String = _arguments.get("--scenarios", "")
	var names: PackedStringArray = (
		PackedStringArray(SCENARIOS.keys()) if wanted == "all" else wanted.split(",", false)
	)

	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	_hub.start_playing(CharacterSelect.Choice.MALE)
	_player = _hub.get_node("Player") as PlayerController

	if names.is_empty():
		await _run_scenario("play")

	for scenario_name in names:
		_arguments = common.merged(SCENARIOS[scenario_name], true)
		await _run_scenario(scenario_name)

	get_tree().quit()


func _run_scenario(label: String) -> void:
	var start: PackedStringArray = _arguments.get("--start", "-110,-57").split(",")
	var heading: float = deg_to_rad(_arguments.get("--heading", "90").to_float())
	var viewport_rid: RID = get_viewport().get_viewport_rid()
	var spot: Vector2 = Vector2(start[0].to_float(), start[1].to_float())
	var ruins: Vector3

	_label = label
	_aim = Vector3.INF
	_timeline.clear()
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")

	if _arguments.has("--time-of-day"):
		_hub.set_time_of_day(_arguments["--time-of-day"].to_float())

	if _arguments.has("--ruins"):
		ruins = (_hub.get_node("RuinsField") as Node3D).global_position
		spot = Vector2(ruins.x, ruins.z + _arguments["--ruins"].to_float())
		heading = 0.0
		_aim = ruins

	# Parado no ar até o chão de lá carregar (a colisão só vem no anel do jogador).
	_player.set_physics_process(false)
	_player.global_position = Vector3(spot.x, PROBE_HEIGHT, spot.y)
	await _wait_until_settled()
	_place_player(spot)
	_player.set_physics_process(true)
	await get_tree().create_timer(_arguments.get("--warmup", "4").to_float()).timeout
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	_switch_off_costs()

	if _arguments.has("--casters"):
		_print_casters(_hub.get_node(_arguments["--casters"]))

	if not _arguments.has("--stand"):
		_press_run()

	_cast_spells(heading)
	await _measure(heading, viewport_rid)


func _place_player(spot: Vector2) -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var from: Vector3 = Vector3(spot.x, PROBE_HEIGHT, spot.y)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * PROBE_HEIGHT * 2.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = space.intersect_ray(query)
	var ground: Vector3 = hit.get("position", Vector3(spot.x, 0.0, spot.y))

	_player.global_position = ground + Vector3.UP * 0.5
	_player.velocity = Vector3.ZERO


func _wait_until_settled() -> void:
	var waited_msec: int = Time.get_ticks_msec()

	await get_tree().create_timer(1.0).timeout

	while not _hub.is_settled() and Time.get_ticks_msec() - waited_msec < SETTLE_LIMIT_MSEC:
		await get_tree().process_frame

	if not _hub.is_settled():
		print(
			(
				"BENCH %s not settled after %d s (streamer=%s horizon=%s far_trees=%s)"
				% [
					_label,
					SETTLE_LIMIT_MSEC / 1000,
					_hub._streamer.is_settled(),
					_hub._horizon.is_settled(),
					_hub._far_trees.is_settled(),
				]
			)
		)


## Para achar o gargalo: --hide=Grass,FarTrees,... esconde filhos diretos da vila;
## --disable=shadows,ssao,glow,fog,sky,volumetric desliga um custo da luz.
func _switch_off_costs() -> void:
	var environment: Environment = _hub.get_node("WorldEnvironment").environment
	var disabled: PackedStringArray = _arguments.get("--disable", "").split(",", false)

	for node_name in _arguments.get("--hide", "").split(",", false):
		(_hub.get_node(node_name) as Node3D).hide()

	environment.ssao_enabled = environment.ssao_enabled and not "ssao" in disabled
	environment.glow_enabled = environment.glow_enabled and not "glow" in disabled
	environment.fog_enabled = environment.fog_enabled and not "fog" in disabled
	environment.volumetric_fog_enabled = (
		environment.volumetric_fog_enabled and not "volumetric" in disabled
	)
	(_hub.get_node("Sun") as DirectionalLight3D).shadow_enabled = not "shadows" in disabled

	if _arguments.has("--shadow-filter"):
		RenderingServer.directional_soft_shadow_filter_set_quality(
			SHADOW_FILTERS[_arguments["--shadow-filter"]]
		)

	if _arguments.has("--shadow-atlas"):
		RenderingServer.directional_shadow_atlas_set_size(
			_arguments["--shadow-atlas"].to_int(), true
		)

	for node_name in _arguments.get("--no-shadow", "").split(",", false):
		_drop_shadows_under(_hub.get_node(node_name))

	_drop_shadows_named(_arguments.get("--no-shadow-mesh", "").split(",", false))


func _drop_shadows_named(names: PackedStringArray) -> void:
	var meshes: Array[Node] = _hub.find_children("*", "GeometryInstance3D", true, false)

	if names.is_empty():
		return

	for mesh in meshes:
		if String(mesh.name).rstrip("0123456789_") in names:
			(mesh as GeometryInstance3D).cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)


func _cast_spells(heading: float) -> void:
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, heading)

	if not _aim.is_finite():
		_aim = _player.global_position + ahead * AIM_AHEAD

	for argument in SPELL_NODES:
		for timing in _arguments.get(argument, "").split("/", false):
			_cast_later(_player.get_node(SPELL_NODES[argument]), timing.split_floats(","))


func _cast_later(spell: Node, values: PackedFloat64Array) -> void:
	await get_tree().create_timer(values[0]).timeout

	spell.begin_charge()

	await get_tree().create_timer(values[1]).timeout

	if spell.has_method(&"aim_at"):
		spell.aim_at(_aim)

	spell.release()
	print("BENCH cast %s at %.1f s" % [spell.name, values[0]])


## --no-shadow=Grass,WildsStreamer,...: nada embaixo desses filhos da vila faz sombra do sol.
func _drop_shadows_under(root: Node) -> void:
	var meshes: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)

	for mesh in meshes:
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _press_run() -> void:
	Input.action_press(&"move_forward")

	if not _arguments.has("--walk"):
		Input.action_press(&"sprint")


func _measure(heading: float, viewport_rid: RID) -> void:
	var camera_yaw: Node3D = _player.get_node("CameraYaw")
	var seconds: float = _arguments.get("--seconds", "20").to_float()
	var sweep: float = deg_to_rad(_arguments.get("--sweep", "35").to_float())
	var frame_samples: PackedFloat64Array = []
	var gpu_samples: PackedFloat64Array = []
	var cpu_samples: PackedFloat64Array = []
	var started_usec: int = Time.get_ticks_usec()
	var last_usec: int = started_usec
	var elapsed: float = 0.0

	while elapsed < seconds:
		var phase: float = elapsed / SWEEP_PERIOD_SECONDS * TAU

		camera_yaw.global_rotation.y = heading + sin(phase) * sweep
		await RenderingServer.frame_post_draw
		frame_samples.append((Time.get_ticks_usec() - last_usec) / MICROSECONDS_PER_MILLISECOND)
		gpu_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
		cpu_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid))
		last_usec = Time.get_ticks_usec()
		elapsed = (last_usec - started_usec) / (MICROSECONDS_PER_MILLISECOND * 1000.0)
		_count_in_timeline(floori(elapsed))

	_print_row(frame_samples, gpu_samples, cpu_samples, elapsed)
	print("BENCH %s timeline " % _label, _timeline)

	if _arguments.has("--passes"):
		_print_passes()


func _print_row(
	frame_samples: PackedFloat64Array,
	gpu_samples: PackedFloat64Array,
	cpu_samples: PackedFloat64Array,
	elapsed: float
) -> void:
	var calls: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	var triangles: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
	)
	var worst_frames: PackedFloat64Array = frame_samples.duplicate()
	var worst_count: int = maxi(ceili(worst_frames.size() * WORST_SHARE), 1)
	var worst_total: float = 0.0
	var end: Vector3 = _player.global_position
	var viewport_rid: RID = get_viewport().get_viewport_rid()
	var shadow_calls: int = RenderingServer.viewport_get_render_info(
		viewport_rid,
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	)
	var shadow_triangles: int = RenderingServer.viewport_get_render_info(
		viewport_rid,
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
		RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	)

	worst_frames.sort()
	worst_frames.reverse()

	for index in worst_count:
		worst_total += worst_frames[index]

	print(
		(
			(
				"BENCH %s fps=%.1f low1=%.1f gpu_med_ms=%.2f cpu_med_ms=%.2f worst_ms=%.1f"
				+ " calls=%d tris_m=%.2f shadow_calls=%d shadow_tris_m=%.2f end=%.0f,%.0f"
			)
			% [
				_label,
				frame_samples.size() / elapsed,
				MILLISECONDS_PER_SECOND / (worst_total / worst_count),
				_median(gpu_samples),
				_median(cpu_samples),
				worst_frames[0],
				calls,
				triangles / 1000000.0,
				shadow_calls,
				shadow_triangles / 1000000.0,
				end.x,
				end.z,
			]
		)
	)


static func _median(samples: PackedFloat64Array) -> float:
	var sorted: PackedFloat64Array = samples.duplicate()

	sorted.sort()

	return sorted[sorted.size() / 2]


## Tempo de GPU de cada passe do último quadro capturado (timestamps do renderizador).
func _print_passes() -> void:
	var device: RenderingDevice = RenderingServer.get_rendering_device()
	var count: int = device.get_captured_timestamps_count()
	var previous: int = device.get_captured_timestamp_gpu_time(0) if count > 0 else 0

	print("BENCH passes=%d" % count)

	for index in count:
		var gpu_time: int = device.get_captured_timestamp_gpu_time(index)

		print(
			(
				"PASS %6.2f ms %s"
				% [(gpu_time - previous) / 1000000.0, device.get_captured_timestamp_name(index)]
			)
		)
		previous = gpu_time


## --casters=WildsStreamer: malhas que fazem sombra embaixo desse nó, somadas por malha.
func _print_casters(root: Node) -> void:
	var totals: Dictionary[String, Vector2i] = {}

	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		var key: String = _caster_key(geometry)
		var instances: int = 1

		if geometry.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue

		if geometry is MultiMeshInstance3D:
			instances = (geometry as MultiMeshInstance3D).multimesh.instance_count

		totals[key] = totals.get(key, Vector2i.ZERO) + Vector2i(1, instances)

	for key in totals:
		print("PASS caster %s nodes=%d instances=%d" % [key, totals[key].x, totals[key].y])


func _caster_key(geometry: GeometryInstance3D) -> String:
	var mesh: Mesh = null

	if geometry is MeshInstance3D:
		mesh = (geometry as MeshInstance3D).mesh

	if geometry is MultiMeshInstance3D:
		mesh = (geometry as MultiMeshInstance3D).multimesh.mesh

	if mesh == null:
		return geometry.get_class()

	return (
		"%s %s verts=%d"
		% [geometry.get_class(), mesh.resource_path.get_file(), _vertex_count(mesh)]
	)


static func _vertex_count(mesh: Mesh) -> int:
	var total: int = 0

	for surface in mesh.get_surface_count():
		total += mesh.surface_get_array_len(surface)

	return total


func _count_in_timeline(second: int) -> void:
	while _timeline.size() <= second:
		_timeline.append(0)

	_timeline[second] += 1
