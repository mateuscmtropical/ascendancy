class_name BenchCosts
extends RefCounted
## Quanto custa cada parte do mundo, medido num lançamento só e no mesmo lugar (play_bench com
## --costs): tira uma parte de cada vez e compara com o quadro inteiro de logo antes e logo depois.
## hide: a parte some (chamadas, triângulos, CPU do desenho, GPU); com [--scripts] também freeze: os
## scripts dela param.

const SETTLE_FRAMES: int = 12
const SAMPLE_FRAMES: int = 45
## Dentro destes nós cada tipo de malha (nome sem o número) é uma parte.
const OPEN_INSIDE: Array[StringName] = [&"WildsStreamer"]
## Destes, cada filho é uma parte.
const OPEN_CHILDREN: Array[StringName] = [&"OpenWorld"]
## A física só roda em parte dos quadros: aparece na média (frame_mean_ms), não na mediana.
const COLUMNS: PackedStringArray = [
	"frame_ms", "render_cpu_ms", "gpu_ms", "draws", "triangles", "frame_mean_ms"
]
const MICROSECONDS_PER_MILLISECOND: float = 1000.0

var _hub: Node
var _viewport_rid: RID


func _init(hub: Node) -> void:
	_hub = hub
	_viewport_rid = hub.get_viewport().get_viewport_rid()


func print_all() -> void:
	var parts: Dictionary[String, Array] = _parts()

	for label in parts:
		await _print_cost("hide", label, parts[label], _set_hidden)

	if not OS.get_cmdline_user_args().has("--scripts"):
		return

	for child in _hub.get_children():
		await _print_cost("freeze", String(child.name), [child], _set_frozen)

	for child in _hub.get_node("OpenWorld").get_children():
		await _print_cost("freeze", "OpenWorld/" + child.name, [child], _set_frozen)


## Tempo de GPU de cada passe do desenho: mediana de alguns quadros, do mais caro ao mais barato.
## O motor só marca os passes com o perfilador visual ligado (Godot com -d: BENCH_FLAGS=-d).
static func print_passes() -> void:
	var samples: Dictionary[String, PackedFloat64Array] = {}
	var medians: Dictionary[String, float] = {}
	var names: Array

	if EngineDebugger.has_profiler(&"visual"):
		EngineDebugger.profiler_enable(&"visual", true)

	for frame in SETTLE_FRAMES + SAMPLE_FRAMES:
		await RenderingServer.frame_post_draw

		if frame >= SETTLE_FRAMES:
			_sample_passes(samples)

	for pass_name in samples:
		samples[pass_name].sort()
		medians[pass_name] = samples[pass_name][samples[pass_name].size() / 2]

	names = medians.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return medians[a] > medians[b])

	for pass_name: String in names:
		print("PASS %6.2f ms %s" % [medians[pass_name], pass_name])


## Soma neste quadro o tempo de cada marca até a seguinte, pelo nome (sem o número do nó).
static func _sample_passes(samples: Dictionary[String, PackedFloat64Array]) -> void:
	var device: RenderingDevice = RenderingServer.get_rendering_device()
	var totals: Dictionary[String, float] = {}

	for index in maxi(device.get_captured_timestamps_count() - 1, 0):
		var pass_name: String = device.get_captured_timestamp_name(index).rstrip("0123456789")
		var spent: int = (
			device.get_captured_timestamp_gpu_time(index + 1)
			- device.get_captured_timestamp_gpu_time(index)
		)

		totals[pass_name] = totals.get(pass_name, 0.0) + spent / 1000000.0

	for pass_name in totals:
		if not samples.has(pass_name):
			samples[pass_name] = PackedFloat64Array()

		samples[pass_name].append(totals[pass_name])


func _parts() -> Dictionary[String, Array]:
	var parts: Dictionary[String, Array] = {}

	for child in _hub.get_children():
		if child.name in OPEN_INSIDE:
			_add_meshes(parts, child)
		elif child.name in OPEN_CHILDREN:
			child.get_children().map(_add_part.bind(parts, String(child.name) + "/"))
		else:
			_add_part(child, parts, "")

	return parts


func _add_part(node: Node, parts: Dictionary[String, Array], prefix: String) -> void:
	if node is Node3D and (node as Node3D).visible and node.name != &"Player":
		parts[prefix + node.name] = [node]


func _add_meshes(parts: Dictionary[String, Array], root: Node) -> void:
	for mesh: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var label: String = "%s/%s" % [root.name, _kind_of(mesh)]

		if not mesh.visible:
			continue

		if not parts.has(label):
			parts[label] = []

		parts[label].append(mesh)


## Nome do nó sem o número; de grupo de plantas, o primeiro material e os triângulos da malha.
static func _kind_of(mesh: GeometryInstance3D) -> String:
	var group: MultiMeshInstance3D = mesh as MultiMeshInstance3D
	var material: Material
	var kind: String = String(mesh.name).rstrip("0123456789_")

	if group == null or not kind.begins_with("@"):
		return kind

	material = group.multimesh.mesh.surface_get_material(0)
	kind = "%s_%d" % [material.resource_name, group.multimesh.mesh.get_faces().size() / 3]

	if group.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		kind = "sombra_" + kind

	return kind


func _print_cost(kind: String, label: String, nodes: Array, switch: Callable) -> void:
	var before: PackedFloat64Array = await _sample()
	var without: PackedFloat64Array
	var after: PackedFloat64Array
	var text: String = ""

	switch.call(nodes, true)
	without = await _sample()
	switch.call(nodes, false)
	after = await _sample()

	for index in COLUMNS.size():
		text += " %s=%.2f" % [COLUMNS[index], (before[index] + after[index]) / 2.0 - without[index]]

	print("BENCH cost %s %s nodes=%d%s" % [kind, label, nodes.size(), text])


func _set_hidden(nodes: Array, is_off: bool) -> void:
	for node: Node3D in nodes:
		node.visible = not is_off


func _set_frozen(nodes: Array, is_off: bool) -> void:
	for node: Node in nodes:
		node.process_mode = Node.PROCESS_MODE_DISABLED if is_off else Node.PROCESS_MODE_INHERIT


## Medianas de alguns quadros, na ordem de COLUMNS.
func _sample() -> PackedFloat64Array:
	var samples: Array[PackedFloat64Array] = [[], [], [], [], []]
	var medians: PackedFloat64Array = []
	var last_usec: int

	for frame in SETTLE_FRAMES:
		await RenderingServer.frame_post_draw

	last_usec = Time.get_ticks_usec()

	for frame in SAMPLE_FRAMES:
		await RenderingServer.frame_post_draw
		samples[0].append((Time.get_ticks_usec() - last_usec) / MICROSECONDS_PER_MILLISECOND)
		samples[1].append(
			(
				RenderingServer.viewport_get_measured_render_time_cpu(_viewport_rid)
				+ RenderingServer.get_frame_setup_time_cpu()
			)
		)
		samples[2].append(RenderingServer.viewport_get_measured_render_time_gpu(_viewport_rid))
		samples[3].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		samples[4].append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		last_usec = Time.get_ticks_usec()

	for values in samples:
		values.sort()
		medians.append(values[values.size() / 2])

	medians.append(Array(samples[0]).reduce(_add, 0.0) / samples[0].size())

	return medians


static func _add(total: float, value: float) -> float:
	return total + value
