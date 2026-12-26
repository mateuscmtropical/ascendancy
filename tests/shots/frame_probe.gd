class_name FrameProbe
extends Node
## Onde foi o tempo de cada quadro, para as cenas de medida: scripts de _process, espera (tarefas
## adiadas, nós soltos e a thread de desenho acabar o quadro anterior), envio do desenho e física;
## ao lado, o custo na thread de desenho e na placa, shaders compilados e nós criados no quadro.
## Com os scripts instrumentados (profile_all.py), também as funções mais caras do quadro.

const LAST_TO_PROCESS: int = 1000000
const FRAMES_SHOWN: int = 5
const FUNCTIONS_SHOWN: int = 7
const LEAST_FUNCTION_MS: float = 0.4
const USEC_PER_MSEC: float = 1000.0
const COUNTERS: Dictionary[String, Performance.Monitor] = {
	"malha": Performance.PIPELINE_COMPILATIONS_MESH,
	"superficie": Performance.PIPELINE_COMPILATIONS_SURFACE,
	"desenho": Performance.PIPELINE_COMPILATIONS_DRAW,
	"especial": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
	"nos": Performance.OBJECT_NODE_COUNT,
}

var _rows: Array[Dictionary] = []
var _row: Dictionary = {}
var _clock: RenderClock
var _mark_usec: int = 0
var _phase: String = ""
var _counts: Dictionary = {}
var _book: Dictionary = {}
var _started_usec: int = 0


func _ready() -> void:
	process_priority = LAST_TO_PROCESS
	_clock = RenderClock.new(get_viewport().get_viewport_rid())
	get_tree().physics_frame.connect(_enter.bind("fisica"))
	get_tree().process_frame.connect(_close_frame)
	RenderingServer.frame_pre_draw.connect(_enter.bind("envio"))


func _process(_delta: float) -> void:
	_enter("espera")


func begin() -> void:
	_rows.clear()
	_book = _copy_book()
	_started_usec = Time.get_ticks_usec()
	Engine.set_meta(&"cpu_prof", {})
	_book = {}


func print_report(step: String) -> void:
	var slowest: Array[Dictionary] = _rows.duplicate()

	slowest.sort_custom(
		func(first: Dictionary, second: Dictionary) -> bool: return first["ms"] > second["ms"]
	)
	print("BENCH partes %s %s" % [step, _medians()])

	for row in slowest.slice(0, FRAMES_SHOWN):
		print("BENCH quadro %s %s" % [step, row])

	_print_functions(step)


## O tempo até agora foi da fase anterior (várias voltas de física num quadro somam).
func _enter(phase: String) -> void:
	var now: int = Time.get_ticks_usec()

	if not _phase.is_empty():
		_row[_phase] = snappedf(_row.get(_phase, 0.0) + (now - _mark_usec) / USEC_PER_MSEC, 0.1)

	_mark_usec = now
	_phase = phase


func _close_frame() -> void:
	_enter("scripts")
	_row["ms"] = ["scripts", "espera", "envio", "fisica"].reduce(
		func(total: float, part: String) -> float: return total + _row.get(part, 0.0), 0.0
	)
	_row["em_s"] = snappedf((_mark_usec - _started_usec) / USEC_PER_MSEC / 1000.0, 0.01)
	_row["thread"] = snappedf(_clock.cpu_ms + RenderingServer.get_frame_setup_time_cpu(), 0.1)
	_row["placa"] = snappedf(_clock.gpu_ms, 0.1)
	_note_counters()
	_note_functions()
	_rows.append(_row)
	_row = {}
	_clock.tick()


func _note_counters() -> void:
	for title in COUNTERS:
		var count: int = int(Performance.get_monitor(COUNTERS[title]))

		if count != _counts.get(title, count):
			_row[title] = count - _counts[title]

		_counts[title] = count


## O livro soma por função; a diferença para o quadro anterior é o que este gastou.
func _note_functions() -> void:
	var book: Dictionary = _copy_book()
	var spent: Dictionary = {}
	var labels: Array

	for label: String in book:
		spent[label] = snappedf((book[label] - _book.get(label, 0)) / USEC_PER_MSEC, 0.1)

	labels = spent.keys().filter(
		func(label: String) -> bool: return spent[label] >= LEAST_FUNCTION_MS
	)
	labels.sort_custom(
		func(first: String, second: String) -> bool: return spent[first] > spent[second]
	)
	_book = book

	for label: String in labels.slice(0, FUNCTIONS_SHOWN):
		_row[label] = spent[label]


static func _copy_book() -> Dictionary:
	var book: Dictionary = Engine.get_meta(&"cpu_prof", {})
	var totals: Dictionary = {}

	for label: String in book:
		totals[label] = book[label][0]

	return totals


func _medians() -> Dictionary:
	var medians: Dictionary = {}

	for part: String in ["ms", "scripts", "espera", "envio", "fisica", "thread", "placa"]:
		var values: Array = _rows.map(func(row: Dictionary) -> float: return row.get(part, 0.0))

		values.sort()
		@warning_ignore("integer_division")
		medians[part] = values[values.size() / 2] if not values.is_empty() else 0.0

	return medians


## As funções que mais pesaram na etapa e, à parte, as que travaram mais numa chamada só (engasgo):
## ms por quadro, chamadas e a pior chamada.
func _print_functions(step: String) -> void:
	var book: Dictionary = Engine.get_meta(&"cpu_prof", {})

	_print_heaviest("funcao", step, book, 0)
	_print_heaviest("engasgo", step, book, 2)


func _print_heaviest(title: String, step: String, book: Dictionary, column: int) -> void:
	var labels: Array = book.keys()

	labels.sort_custom(
		func(first: String, second: String) -> bool:
			return book[first][column] > book[second][column]
	)

	for label: String in labels.slice(0, FUNCTIONS_SHOWN * 2):
		print(
			(
				"BENCH %s %s %s ms_quadro=%.2f chamadas=%d pior_ms=%.1f"
				% [
					title,
					step,
					label,
					book[label][0] / USEC_PER_MSEC / maxi(_rows.size(), 1),
					book[label][1],
					book[label][2] / USEC_PER_MSEC,
				]
			)
		)
