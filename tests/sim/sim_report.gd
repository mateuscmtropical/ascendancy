class_name SimReport
extends RefCounted
## Relatório da simulação: achados (travado, preso em obstáculo, abaixo do chão, viagem atrasada,
## luta longa...) com semente, segundo de jogo e posição para reproduzir, custo por quadro e erros.
## Vira JSON; os relatórios de várias sementes são juntados por tools_src/sim_ai_merge.py.

const MAX_FINDINGS_PER_TYPE: int = 150
const SPIKE_COUNT: int = 8

var meta: Dictionary = {}
var findings: Array[Dictionary] = []
var counts_by_type: Dictionary[String, int] = {}
var extra: Dictionary = {}

var _tick_ms: PackedFloat32Array = PackedFloat32Array()
var _physics_ms: PackedFloat32Array = PackedFloat32Array()
var _spikes: Array[Dictionary] = []


static func vector_to_array(point: Vector3) -> Array:
	return [snappedf(point.x, 0.01), snappedf(point.y, 0.01), snappedf(point.z, 0.01)]


## Um achado. Passado do teto do tipo, só conta (counts_by_type) sem guardar os detalhes.
func add_finding(
	type: String,
	actor_id: String,
	actor_kind: String,
	now: float,
	position: Vector3,
	detail: Dictionary = {}
) -> void:
	var seen: int = counts_by_type.get(type, 0)

	counts_by_type[type] = seen + 1

	if seen >= MAX_FINDINGS_PER_TYPE:
		return

	var finding: Dictionary = {
		"type": type,
		"actor": actor_id,
		"kind": actor_kind,
		"time": snappedf(now, 0.1),
		"position": vector_to_array(position),
		"detail": detail,
	}

	findings.append(finding)


## Custo de um quadro de física: relógio de parede (ms) e o monitor do motor (ms).
func record_tick(now: float, wall_ms: float, engine_physics_ms: float) -> void:
	_tick_ms.append(wall_ms)
	_physics_ms.append(engine_physics_ms)

	if _spikes.size() < SPIKE_COUNT or wall_ms > _spikes[-1]["ms"]:
		_spikes.append({"time": snappedf(now, 0.1), "ms": snappedf(wall_ms, 0.1)})
		_spikes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ms"] > b["ms"])
		_spikes.resize(mini(_spikes.size(), SPIKE_COUNT))


static func series_stats(series: PackedFloat32Array) -> Dictionary:
	var sorted: PackedFloat32Array = series.duplicate()
	var total: float = 0.0

	if sorted.is_empty():
		return {"avg": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0, "samples": 0}

	sorted.sort()

	for value in sorted:
		total += value

	return {
		"avg": snappedf(total / sorted.size(), 0.001),
		"p95": snappedf(sorted[int(sorted.size() * 0.95)], 0.001),
		"p99": snappedf(sorted[int(sorted.size() * 0.99)], 0.001),
		"max": snappedf(sorted[-1], 0.001),
		"samples": sorted.size(),
	}


func to_dictionary(errors: Array[Dictionary]) -> Dictionary:
	return {
		"meta": meta,
		"counts": counts_by_type,
		"findings": findings,
		"extra": extra,
		"perf":
		{
			"tick_wall_ms": series_stats(_tick_ms),
			"engine_physics_ms": series_stats(_physics_ms),
			"worst_ticks": _spikes,
		},
		"errors": errors,
	}


func write_json(path: String, errors: Array[Dictionary]) -> Error:
	var folder: String = path.get_base_dir()
	var file: FileAccess

	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)

	file = FileAccess.open(path, FileAccess.WRITE)

	if file == null:
		return FileAccess.get_open_error()

	file.store_string(JSON.stringify(to_dictionary(errors), "\t"))

	return OK
