extends Node3D
## Palco de prints e vídeo do Boitatá. Sem --world é um chão plano de dia com riscas de 1 m (para
## ver se o corpo patina); com --world é o mundo gerado de verdade, na toca dele
## ([--seed=N] [--time-of-day=0.2]). Uma "presa" de mentira anda conforme o roteiro pedido e o
## bicho reage a ela como reagiria ao jogador.
## --act=rest|fight|flee|hit (padrão rest): rest = sem presa, ronda e descansa; fight = presa
## parada a 30 m (alerta, rugido, caça, sopro, bote); flee = presa correndo em círculo; hit = luta
## e um golpe de magia no corpo aos 6 s.
## --view=Eye|Side|Top|Head|Prey|Far (padrão Eye): Eye fica parada na altura do olho (1,6 m) a 13 m;
## Prey é a visão de quem é caçado. --record=<s> fecha sozinho (tools_src/record.sh).
## Imprime por segundo "MEASURE t= state= from_home= spacing= sink= skate=": maior erro de distância
## entre ossos, quanto o osso mais fundo entra no chão (m) e maior velocidade de lado de um osso
## deitado (m/s; perto de 0 = não patina).
## --bench=<s>: custo do bicho no mesmo lançamento; alterna com ele / sem ele (fora da cena) em
## trechos de <s> segundos e imprime "BENCH boitata with|without gpu_ms= render_cpu_ms=
## script_ms=" (medianas; script_ms = o _process do bicho, cronometrado à mão) e o custo =
## diferença. Com --view=Far a câmera fica a 180 m.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const WILDS_SCENE: PackedScene = preload("res://features/wilds/wilds.tscn")
const BOITATA_SCENE: PackedScene = preload("res://features/mobs/boitata.tscn")
const EYE_HEIGHT: float = 1.6
const FAR_AWAY: Vector3 = Vector3(0.0, 0.0, 5000.0)
const HIT_ENERGY: float = 900.0
const HIT_SECONDS: float = 6.0
const FLEE_RADIUS: float = 16.0
const FLEE_SPEED: float = 5.2
const CAMERA_FAR: float = 4000.0
const DEFAULT_TIME_OF_DAY: float = 0.2
const FAR_VIEW_DISTANCE: float = 180.0
const BENCH_WARMUP_SECONDS: float = 6.0
const BENCH_ROUNDS: int = 6

var _arguments: Dictionary[String, String] = {}
var _boitata: Boitata
var _home: Vector3 = Vector3.ZERO
var _ground: Callable = func(_x: float, _z: float) -> float: return 0.0
var _act_seconds: float = -1.0
var _seconds_to_measure: float = 0.0
var _has_hit: bool = false
var _last_positions: PackedVector3Array = PackedVector3Array()
var _worst_skate: float = 0.0
var _seconds_since_pose: float = 0.0
var _is_sampling: bool = false
var _gpu_samples: PackedFloat64Array = PackedFloat64Array()
var _render_cpu_samples: PackedFloat64Array = PackedFloat64Array()
var _process_samples: PackedFloat64Array = PackedFloat64Array()
var _prey_by_act: Dictionary[String, Callable] = {
	"rest": _prey_away,
	"fight": _prey_standing,
	"flee": _prey_fleeing,
	"hit": _prey_standing,
}
var _eye_by_camera: Dictionary[String, Callable] = {
	"Eye": _eye_standing,
	"Side": _eye_side,
	"Top": _eye_top,
	"Head": _eye_head,
	"Prey": _eye_of_prey,
	"Far": _eye_far,
}

@onready var _camera: Camera3D = $Camera
@onready var _prey: Node3D = $Prey
@onready var _stage: Node3D = $Stage
@onready var _adventurer: Node3D = $Prey/Adventurer


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	_camera.far = CAMERA_FAR
	_camera.make_current()
	_prey.global_position = FAR_AWAY

	if _arguments.has("--record") or _arguments.has("--bench"):
		$ShotCapture.free()

	if _arguments.has("--record"):
		_close_after(_arguments["--record"].to_float())

	if _arguments.has("--world"):
		_open_world()
	else:
		_place_boitata(Vector3.ZERO)


func _process(delta: float) -> void:
	if _boitata == null:
		_wait_for_ground()

		return

	_act_seconds += delta
	_prey.global_position = _on_ground(_prey_by_act[_arguments.get("--act", "rest")].call())
	_adventurer.visible = _arguments.get("--view", "Eye") != "Prey"
	_camera.global_transform = _eye_by_camera[_arguments.get("--view", "Eye")].call()
	_hit_once()
	_measure(delta)
	_sample_cost(delta)


func _open_world() -> void:
	var wilds: Wilds = WILDS_SCENE.instantiate()

	_stage.queue_free()
	add_child(wilds)
	wilds.show_scenery()
	wilds.set_time_of_day(_arguments.get("--time-of-day", str(DEFAULT_TIME_OF_DAY)).to_float())
	_home = wilds.lair().home
	wilds.lair().prey = null
	wilds.streamer.focus = _camera
	_camera.global_position = _home + Vector3.UP * 3.0
	_ground = wilds.lair().ground_at
	_camera.make_current.call_deferred()
	print("FRAME home=", _home)


func _wait_for_ground() -> void:
	if not _arguments.has("--world") or is_nan(_ground.call(_home.x, _home.z)):
		return

	_place_boitata(_home)


func _place_boitata(chest: Vector3) -> void:
	_boitata = BOITATA_SCENE.instantiate()
	_boitata.ground = _ground
	_boitata.prey = _prey
	_boitata.position = chest
	add_child(_boitata)
	_home = _boitata.chest_point()
	_act_seconds = 0.0
	_last_positions = _boitata.body.positions.duplicate()
	print("FRAME act_start=", Time.get_ticks_msec() / 1000.0)

	if _arguments.has("--bench"):
		_bench(_arguments["--bench"].to_float())


func _prey_away() -> Vector3:
	return _home + FAR_AWAY


func _prey_standing() -> Vector3:
	return _home + Vector3(6.0, 0.0, 30.0)


func _prey_fleeing() -> Vector3:
	var turn: float = maxf(_act_seconds - 4.0, 0.0) * FLEE_SPEED / FLEE_RADIUS
	var centre: Vector3 = _home + Vector3(0.0, 0.0, 26.0)

	return centre + Vector3(sin(turn), 0.0, -cos(turn)) * FLEE_RADIUS + Vector3(0.0, 0.0, 12.0)


func _eye_standing() -> Transform3D:
	return _looking(_home + Vector3(11.0, 0.0, 7.0), _boitata.snout_point(), EYE_HEIGHT)


func _eye_side() -> Transform3D:
	var chest: Vector3 = _boitata.chest_point()

	return _looking(chest + Vector3(15.0, 0.0, -3.0), chest + Vector3(0.0, 1.2, -3.0), EYE_HEIGHT)


func _eye_top() -> Transform3D:
	var chest: Vector3 = _boitata.chest_point()

	return Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), chest + Vector3(0.0, 24.0, -4.0))


func _eye_head() -> Transform3D:
	var snout: Vector3 = _boitata.snout_point()
	var eye: Vector3 = snout + Vector3(2.6, 0.0, 3.4)

	return Transform3D(Basis.IDENTITY, eye + Vector3.UP * 0.4).looking_at(snout)


func _eye_of_prey() -> Transform3D:
	var eye: Vector3 = _prey.global_position + Vector3.UP * EYE_HEIGHT

	return Transform3D(Basis.IDENTITY, eye).looking_at(_boitata.snout_point())


func _eye_far() -> Transform3D:
	var feet: Vector3 = _home + Vector3(FAR_VIEW_DISTANCE, 0.0, 0.0)

	return _looking(feet, _boitata.chest_point() + Vector3.UP, EYE_HEIGHT)


func _looking(feet: Vector3, target: Vector3, height: float) -> Transform3D:
	var eye: Vector3 = _on_ground(feet) + Vector3.UP * height

	return Transform3D(Basis.IDENTITY, eye).looking_at(target)


func _on_ground(point: Vector3) -> Vector3:
	var height: float = _ground.call(point.x, point.z)

	return Vector3(point.x, point.y if is_nan(height) else height, point.z)


func _hit_once() -> void:
	var middle: Vector3 = _boitata.body.positions[12]

	if _has_hit or _arguments.get("--act", "") != "hit" or _act_seconds < HIT_SECONDS:
		return

	_has_hit = true
	Destruction.strike(
		Impact.new(middle + Vector3(2.0, 0.5, 0.0), Vector3.LEFT, 6.0, HIT_ENERGY), self
	)


func _measure(delta: float) -> void:
	var body: BoitataBody = _boitata.body
	var sink: float = 0.0

	_seconds_since_pose += delta

	if body.positions == _last_positions:
		return

	for bone in range(Boitata.NECK_BONES + 1, body.positions.size()):
		var bone_position: Vector3 = body.positions[bone]
		var moved: Vector3 = bone_position - _last_positions[bone]
		var floor_height: float = _ground.call(bone_position.x, bone_position.z)
		var belly: float = bone_position.y - body.heights[bone] - floor_height

		_worst_skate = maxf(_worst_skate, absf(moved.dot(body.bases[bone].x)) / _seconds_since_pose)
		sink = minf(sink, belly)

	_last_positions = body.positions.duplicate()
	_seconds_to_measure -= _seconds_since_pose
	_seconds_since_pose = 0.0

	if _seconds_to_measure > 0.0:
		return

	_seconds_to_measure = 1.0
	print(
		(
			"MEASURE t=%.1f state=%s from_home=%.2f spacing=%.3f sink=%.3f skate=%.3f"
			% [
				_act_seconds,
				BoitataBrain.State.keys()[_boitata.brain.state],
				_boitata.chest_point().distance_to(_home),
				body.worst_spacing_error(),
				sink,
				_worst_skate,
			]
		)
	)
	_worst_skate = 0.0


func _close_after(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	get_tree().quit()


## Mede com o bicho na cena e sem ele, alternando, e imprime a diferença.
func _bench(seconds: float) -> void:
	var with_it: Array[PackedFloat64Array] = [
		PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array()
	]
	var without_it: Array[PackedFloat64Array] = [
		PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array()
	]
	var names: PackedStringArray = ["gpu_ms", "render_cpu_ms", "script_ms"]

	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_boitata.set_process(false)
	await get_tree().create_timer(BENCH_WARMUP_SECONDS).timeout

	for stretch in BENCH_ROUNDS:
		var is_present: bool = stretch % 2 == 0

		_set_present(is_present)
		await _sample_for(seconds, with_it if is_present else without_it)

	for metric in names.size():
		var present: float = _median(with_it[metric])
		var absent: float = _median(without_it[metric])

		print(
			(
				"BENCH boitata %s %s with=%.3f without=%.3f cost=%.3f"
				% [
					_arguments.get("--view", "Eye"),
					names[metric],
					present,
					absent,
					present - absent
				]
			)
		)

	get_tree().quit()


func _set_present(is_present: bool) -> void:
	if is_present and not _boitata.is_inside_tree():
		add_child(_boitata)

	if not is_present and _boitata.is_inside_tree():
		remove_child(_boitata)


## Junta as medidas de `seconds` segundos (pulando o primeiro meio segundo depois da troca).
func _sample_for(seconds: float, into: Array[PackedFloat64Array]) -> void:
	await get_tree().create_timer(0.5).timeout
	_gpu_samples.clear()
	_render_cpu_samples.clear()
	_process_samples.clear()
	_is_sampling = true
	await get_tree().create_timer(seconds).timeout
	_is_sampling = false
	into[0].append_array(_gpu_samples)
	into[1].append_array(_render_cpu_samples)
	into[2].append_array(_process_samples)


func _sample_cost(delta: float) -> void:
	var viewport: RID = get_viewport().get_viewport_rid()
	var started: int = Time.get_ticks_usec()

	if not _arguments.has("--bench"):
		return

	if _boitata.is_inside_tree():
		_boitata._process(delta)

	if not _is_sampling:
		return

	_gpu_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	_render_cpu_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
	_process_samples.append((Time.get_ticks_usec() - started) / 1000.0)


static func _median(samples: PackedFloat64Array) -> float:
	var sorted: PackedFloat64Array = samples.duplicate()

	sorted.sort()

	@warning_ignore("integer_division")
	return sorted[sorted.size() / 2] if sorted.size() > 0 else 0.0
