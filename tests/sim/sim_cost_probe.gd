class_name SimCostProbe
extends RefCounted
## Quanto custa cada tipo de ator por quadro de física: roda janelas de quadros com tudo ligado e,
## depois, com um tipo desligado por janela (sem _process nem _physics_process). A diferença para a
## média das janelas "tudo ligado" é o custo daquele tipo (inclui animação e tudo que ele puxa).
## Mexe nos nós de verdade: só usar depois de terminadas as medições de comportamento.

const WINDOW_TICKS: int = 240

var _groups: Dictionary[String, Array] = {}
var _order: Array[String] = [""]
var _window_index: int = 0
var _ticks_in_window: int = 0
var _window_ms: float = 0.0
var _averages: Dictionary[String, float] = {}
var _baselines: Array[float] = []
var _saved: Array[Array] = []


## `nodes_by_kind`: nome do tipo -> nós dele.
func _init(nodes_by_kind: Dictionary[String, Array]) -> void:
	for kind_name in nodes_by_kind:
		if not nodes_by_kind[kind_name].is_empty():
			_groups[kind_name] = nodes_by_kind[kind_name]
			_order.append(kind_name)

	_order.append("")


## Um quadro medido (ms de parede). Verdadeiro quando todas as janelas acabaram.
func tick(wall_ms: float) -> bool:
	_window_ms += wall_ms
	_ticks_in_window += 1

	if _ticks_in_window < WINDOW_TICKS:
		return false

	_close_window()
	_window_index += 1

	if _window_index >= _order.size():
		_restore()

		return true

	_switch_to(_order[_window_index])

	return false


func results() -> Dictionary:
	var baseline: float = 0.0
	var costs: Dictionary = {}

	for value in _baselines:
		baseline += value

	baseline /= maxf(_baselines.size(), 1)

	for kind_name in _averages:
		costs[kind_name] = snappedf(baseline - _averages[kind_name], 0.001)

	return {
		"window_ticks": WINDOW_TICKS,
		"all_on_tick_ms": snappedf(baseline, 0.001),
		"cost_ms_by_kind": costs,
		"nodes_by_kind":
		_groups.keys().map(func(name: String) -> Array: return [name, _groups[name].size()]),
	}


func _close_window() -> void:
	var average: float = _window_ms / _ticks_in_window
	var kind_name: String = _order[_window_index]

	if kind_name.is_empty():
		_baselines.append(average)
	else:
		_averages[kind_name] = average

	_window_ms = 0.0
	_ticks_in_window = 0


func _switch_to(kind_name: String) -> void:
	_restore()

	if kind_name.is_empty():
		return

	for entry in _groups[kind_name]:
		var node: Node = entry if is_instance_valid(entry) else null

		if node == null:
			continue

		_saved.append([node, node.is_processing(), node.is_physics_processing()])
		node.set_process(false)
		node.set_physics_process(false)


func _restore() -> void:
	for entry in _saved:
		if not is_instance_valid(entry[0]):
			continue

		entry[0].set_process(entry[1])
		entry[0].set_physics_process(entry[2])

	_saved.clear()
