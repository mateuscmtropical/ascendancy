extends "res://tests/shots/standard_bench.gd"
## O mesmo roteiro de standard_bench.gd, mas só o custo de CPU e sem placa (roda com --headless,
## na nuvem): tools_src/cpu_standard.sh. Tempo de jogo fixo (--fixed-fps 60: cada quadro avança
## 1/60 s sem esperar o relógio), então todo lançamento passa pelos mesmos instantes do jogo e o
## tempo de parede de cada quadro é o custo dele.
## Por etapa: ms de cada quadro (média, mediana, 99%, pior), o pior segundo do jogo (60 quadros
## seguidos), tempo de processo e de física do motor, e corpos, ilhas e pares da física.
## [--out=arquivo.json] grava tudo; sem ele só imprime as linhas `BENCH cpu`.
## [--spells] troca o roteiro pelo curto só das magias de corte e bola de fogo, na mata: corte
## deitado, corte riscado em zigue-zague, bola de fogo de perto e bola de fogo rasante (o rastro).
## Cada etapa conta também os nós da cena (antes, no pico) e os que ficaram órfãos.

const SIM_FPS: int = 60
const WORST_SHARE_CPU: float = 0.01
## Quantas funções por etapa o perfil por função imprime (o JSON leva todas).
const PROFILE_LINES: int = 25
## O zigue-zague do corte riscado (StrokeHand: alturas de tela a partir do meio, y para baixo).
const ZIGZAG: PackedVector2Array = [
	Vector2(-0.4, -0.1), Vector2(-0.15, 0.15), Vector2(0.15, -0.15), Vector2(0.4, 0.1)
]
## A bola de fogo rasante mira este tanto à frente, no chão: voa baixo e queima o caminho todo.
const FAR_AIM: float = 60.0

var _results: Array[Dictionary] = []
## Quando o quadro de física começou (sinal physics_frame): do começo da física (scripts de física,
## depois o passo do motor) até o sinal process_frame é a fase de física do quadro.
var _physics_started_usec: int = 0


func _ready() -> void:
	get_tree().physics_frame.connect(_on_physics_frame)
	super._ready()


func _on_physics_frame() -> void:
	_physics_started_usec = Time.get_ticks_usec()


func _run_route() -> void:
	if _arguments.has("--spells"):
		await _run_spells()
	else:
		await super._run_route()

	_print_wreckage()


func _run_spells() -> void:
	var cleave: CleaveSpell = _player.get_node("CleaveSpell")
	var fireball: FireballSpell = _player.get_node("FireballSpell")

	await _arrive(FOREST, 0.0)
	await _record("mata_parado", 3.0)
	_look_near()
	_cast(cleave, CLEAVE_CHARGE)
	await _record("corte", 7.0)
	_look_near()
	_cast(cleave, CLEAVE_CHARGE)
	StrokeHand.draw_through(cleave, ZIGZAG)
	await _record("corte_riscado", 7.0)
	_look_near()
	_cast(fireball, FIREBALL_CHARGE)
	await _record("bola_de_fogo", 9.0)
	_camera().look_toward(_player.global_position + Vector3(0.0, 0.0, -FAR_AIM))
	_cast(fireball, FIREBALL_CHARGE)
	await _record("bola_rasante", 9.0)


## Mede seconds segundos (do jogo, não do relógio) chamando turn(0 a 1) a cada quadro.
func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
	var total_frames: int = roundi(seconds * SIM_FPS)
	var samples: Dictionary[String, PackedFloat64Array] = {
		"frame": [],
		"process": [],
		"physics": [],
		"bodies": [],
		"islands": [],
		"pairs": [],
		"physics_phase": [],
		"nodes": []
	}
	var last_usec: int = Time.get_ticks_usec()

	Engine.set_meta(&"cpu_prof", {})
	_physics_started_usec = last_usec

	for frame in total_frames:
		if turn.is_valid():
			turn.call(float(frame) / total_frames)

		await get_tree().process_frame

		var now_usec: int = Time.get_ticks_usec()

		samples["frame"].append((now_usec - last_usec) / MICROSECONDS_PER_MILLISECOND)
		samples["physics_phase"].append(
			(now_usec - _physics_started_usec) / MICROSECONDS_PER_MILLISECOND
		)
		last_usec = now_usec
		_sample_engine(samples)

	_results.append(_summarize(step, samples))
	_results[-1]["profile"] = _take_profile(step, total_frames)
	print("BENCH cpu %s" % JSON.stringify(_results[-1]))


## Tempo por função da etapa, se os scripts vieram instrumentados (profile_all.py): ms por quadro,
## chamadas e a pior chamada. Esvazia o livro para a etapa seguinte.
func _take_profile(step: String, frames: int) -> Dictionary:
	var book: Dictionary = Engine.get_meta(&"cpu_prof", {})
	var table: Dictionary = {}
	var labels: Array = book.keys()

	Engine.set_meta(&"cpu_prof", {})
	labels.sort_custom(func(a: String, b: String) -> bool: return book[a][0] > book[b][0])

	for label: String in labels:
		table[label] = [
			snappedf(book[label][0] / MICROSECONDS_PER_MILLISECOND / frames, 0.001),
			book[label][1],
			snappedf(book[label][2] / MICROSECONDS_PER_MILLISECOND, 0.01),
		]

	for label: String in labels.slice(0, PROFILE_LINES):
		print("BENCH prof %s %s ms_frame=%s calls=%s max_ms=%s" % ([step, label] + table[label]))

	return table


func _sample_engine(samples: Dictionary[String, PackedFloat64Array]) -> void:
	samples["process"].append(
		Performance.get_monitor(Performance.TIME_PROCESS) * MILLISECONDS_PER_SECOND
	)
	samples["physics"].append(
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * MILLISECONDS_PER_SECOND
	)
	samples["bodies"].append(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	samples["islands"].append(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT))
	samples["pairs"].append(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	samples["nodes"].append(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func _summarize(step: String, samples: Dictionary[String, PackedFloat64Array]) -> Dictionary:
	var frames: PackedFloat64Array = samples["frame"]
	var mean_ms: float = _sum(frames) / frames.size()
	var worst_second_ms: float = _worst_window_mean(frames)

	return {
		"step": step,
		"frames": frames.size(),
		"frame_mean_ms": snappedf(mean_ms, 0.001),
		"frame_median_ms": snappedf(_median(frames), 0.001),
		"frame_p99_ms": snappedf(_percentile(frames, 1.0 - WORST_SHARE_CPU), 0.001),
		"frame_max_ms": snappedf(_peak(frames), 0.001),
		"worst_second_ms": snappedf(worst_second_ms, 0.001),
		"fps_mean": snappedf(MILLISECONDS_PER_SECOND / mean_ms, 0.1),
		"fps_worst_second": snappedf(MILLISECONDS_PER_SECOND / worst_second_ms, 0.1),
		"process_mean_ms": snappedf(_sum(samples["process"]) / frames.size(), 0.001),
		"process_worst_second_ms": snappedf(_worst_window_mean(samples["process"]), 0.001),
		"physics_mean_ms": snappedf(_sum(samples["physics"]) / frames.size(), 0.001),
		"physics_worst_second_ms": snappedf(_worst_window_mean(samples["physics"]), 0.001),
		"bodies_max": _peak(samples["bodies"]),
		"islands_max": _peak(samples["islands"]),
		"pairs_max": _peak(samples["pairs"]),
		"physics_phase_mean_ms": snappedf(_sum(samples["physics_phase"]) / frames.size(), 0.001),
		"physics_phase_worst_second_ms":
		snappedf(_worst_window_mean(samples["physics_phase"]), 0.001),
		"loose_pieces": Destruction.loose_piece_count(),
		"nodes_start": samples["nodes"][0],
		"nodes_max": _peak(samples["nodes"]),
		"nodes_end": samples["nodes"][-1],
		"orphans_end": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"per_second_ms": _window_means(frames),
	}


## Média de cada janela de SIM_FPS quadros seguidos (um segundo do jogo).
static func _window_means(values: PackedFloat64Array) -> Array[float]:
	var means: Array[float] = []

	for first in range(0, values.size(), SIM_FPS):
		var window: PackedFloat64Array = values.slice(first, first + SIM_FPS)

		means.append(snappedf(_sum(window) / window.size(), 0.001))

	return means


## O pior segundo inteiro; etapa que não fecha um segundo usa a média dela.
static func _worst_window_mean(values: PackedFloat64Array) -> float:
	var whole: int = values.size() / SIM_FPS * SIM_FPS
	var means: Array[float] = _window_means(values.slice(0, whole))

	return means.max() if not means.is_empty() else _sum(values) / values.size()


static func _percentile(values: PackedFloat64Array, share: float) -> float:
	var sorted: PackedFloat64Array = values.duplicate()

	sorted.sort()

	return sorted[mini(floori(share * sorted.size()), sorted.size() - 1)]


static func _peak(values: PackedFloat64Array) -> float:
	return Array(values).max()


func _exit_tree() -> void:
	if not _arguments.has("--out"):
		return

	var file: FileAccess = FileAccess.open(_arguments["--out"], FileAccess.WRITE)

	file.store_string(JSON.stringify({"seed": RANDOM_SEED, "steps": _results}, "\t"))
