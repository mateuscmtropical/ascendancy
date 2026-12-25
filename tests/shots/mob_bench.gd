class_name MobBench
extends Node3D
## O custo dos bichos, sozinhos num chão plano com o herói de verdade: os MAX_ALIVE de CreatureRings
## passeando longe, um bando caçando de perto, e quanto custa nascer um de cada. Cada linha
## `BENCH bicho` traz o quadro (mediana e 1% pior), scripts, física, e, com placa, CPU e GPU do
## desenho; `sem_` desliga uma parte dos bichos por vez, para saber de quem é o custo.
## `fio_ms` é o trabalho da thread principal por quadro. Sem placa: --headless --fixed-fps 60. Com
## placa: xvfb e --rendering-driver vulkan.
## [--only=etapa,...] só essas etapas; [--costs] mede também as linhas `sem_`; [--seconds=6].

const FAR_PACKS: Array[Creature.Species] = [
	Creature.Species.WOLF,
	Creature.Species.GOBLIN,
	Creature.Species.BANDIT,
	Creature.Species.BOAR,
	Creature.Species.GOBLIN_RAGGED,
	Creature.Species.SLIME,
	Creature.Species.COW,
	Creature.Species.HORSE,
]
const FOES: Array[Creature.Species] = [
	Creature.Species.GOBLIN, Creature.Species.BANDIT, Creature.Species.WOLF
]
const PACK: int = 6
const FAR: Vector2 = Vector2(45.0, 125.0)
const NEAR: float = 9.0
const SPREAD: float = 4.0
const RANDOM_SEED: int = 7
const SETTLE_SECONDS: float = 1.5
const USEC_PER_MSEC: float = 1000.0
const WORST_SHARE: float = 0.01
const FPS: int = 60
const PROFILE_LINES: int = 40

var _arguments: Dictionary[String, String] = {}
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _creatures: Array[Creature] = []

@onready var _player: PlayerController = $Player


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	seed(RANDOM_SEED)
	_random.seed = RANDOM_SEED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_player.make_camera_current()
	(_player.get_node(^"Vitals") as Vitals).god_mode = true
	_run.call_deferred()


func _run() -> void:
	var stages: Dictionary[String, Callable] = {
		"nascer": _hatch_each,
		"vazio": _record.bind("vazio"),
		"longe": _far_stage,
		"luta_6": _fight_stage.bind(1),
		"luta_18": _fight_stage.bind(3),
	}
	var only: PackedStringArray = _arguments.get("--only", "").split(",", false)

	await get_tree().create_timer(SETTLE_SECONDS).timeout

	for stage in stages:
		if only.is_empty() or stage in only:
			await stages[stage].call()
			await _clear()

	get_tree().quit()


## O primeiro de cada espécie, com os arquivos pedidos antes como no jogo (CreatureLarder; com
## --cold, lidos na hora); os outros mostram o custo que se repete.
func _hatch_each() -> void:
	if not _arguments.has("--cold"):
		FAR_PACKS.map(CreatureLarder.order)

		while CreatureLarder.is_waiting():
			await get_tree().process_frame
			CreatureLarder.collect()

	for species in FAR_PACKS:
		var spent: PackedFloat64Array = []

		for index in PACK:
			var started: int = Time.get_ticks_usec()

			_hatch(species, Vector3(index * SPREAD, 0.0, -FAR.x), [])
			spent.append((Time.get_ticks_usec() - started) / USEC_PER_MSEC)
			await get_tree().process_frame

		print(
			(
				"BENCH nascer %s primeiro_ms=%.2f mediana_ms=%.2f"
				% [Creature.Species.find_key(species), spent[0], _middle(spent.slice(1))]
			)
		)


func _far_stage() -> void:
	for index in FAR_PACKS.size():
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / FAR_PACKS.size())
		var distance: float = lerpf(FAR.x, FAR.y, float(index * 3 % FAR_PACKS.size()) / 7.0)

		_hatch_pack(FAR_PACKS[index], way * distance)

	await _record_with_costs("longe", _look_around)


func _fight_stage(packs: int) -> void:
	for index in packs:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 3.0)

		_hatch_pack(FOES[index], way * NEAR)

	for creature in _creatures:
		creature.alert()

	await _record_with_costs("luta_%d" % (packs * PACK), Callable())


func _hatch_pack(species: Creature.Species, spot: Vector3) -> void:
	var pack: Array[Creature] = []

	for index in PACK:
		var offset: Vector3 = Vector3(
			_random.randf_range(-SPREAD, SPREAD), 0.0, _random.randf_range(-SPREAD, SPREAD)
		)

		pack.append(_hatch(species, spot + offset, pack))


func _hatch(species: Creature.Species, spot: Vector3, pack: Array[Creature]) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _player
	creature.position = spot
	creature.group = pack
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.is_water = func(_x: float, _z: float) -> bool: return false
	creature.seed_random(RANDOM_SEED + _creatures.size())
	_creatures.append(creature)
	add_child(creature)

	return creature


func _record_with_costs(stage: String, turn: Callable) -> void:
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await _record(stage, turn)

	if not _arguments.has("--costs"):
		return

	await _record_without(stage, "modificadores", "SkeletonModifier3D", turn)
	await _record_without(stage, "animacao", "AnimationPlayer", turn)
	_creatures.map(func(one: Creature) -> void: one.set_physics_process(false))
	await _record(stage + "_sem_tudo_menos_desenho", turn)
	_creatures.map(func(one: Creature) -> void: one.hide())
	await _record(stage + "_sem_nada", turn)


## As partes desligadas ficam desligadas: cada linha é a de cima sem mais uma.
func _record_without(stage: String, part: String, kind: String, turn: Callable) -> void:
	for creature in _creatures:
		for node in creature.find_children("*", kind, true, false):
			node.set("active", false)

	await _record("%s_sem_%s" % [stage, part], turn)


func _record(stage: String, turn: Callable = Callable()) -> void:
	var clock: RenderClock = RenderClock.new(get_viewport().get_viewport_rid())
	var samples: Dictionary[String, PackedFloat64Array] = {
		"quadro": [], "scripts": [], "fisica": [], "desenho_cpu": [], "placa": []
	}
	var total: int = roundi(float(_arguments.get("--seconds", "6")) * FPS)
	var last: int = Time.get_ticks_usec()
	var spent: float = _thread_msec()

	Engine.set_meta(&"cpu_prof", {})

	for frame in total:
		if turn.is_valid():
			turn.call(float(frame) / total)

		await get_tree().process_frame
		samples["quadro"].append((Time.get_ticks_usec() - last) / USEC_PER_MSEC)
		last = Time.get_ticks_usec()
		samples["scripts"].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		samples["fisica"].append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		samples["desenho_cpu"].append(clock.cpu_ms)
		samples["placa"].append(clock.gpu_ms)
		clock.tick()

	spent = (_thread_msec() - spent) / total
	print(
		(
			(
				"BENCH bicho %s vivos=%d fio_ms=%.3f pior1=%.2f desenhos=%d video_mb=%d nos=%d"
				% [
					stage,
					_creatures.size(),
					spent,
					_worst(samples["quadro"]),
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
					Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				]
			)
			+ samples.keys().reduce(
				func(line: String, key: String) -> String:
					return line + " %s=%.2f" % [key, _middle(samples[key])],
				""
			)
		)
	)
	_print_profile(stage, total)


## Quanto a thread principal já trabalhou (ms), sem contar a espera por um núcleo livre: vale mesmo
## com a máquina cheia. Só no Linux; noutro sistema, zero.
static func _thread_msec() -> float:
	var file: FileAccess = FileAccess.open(
		"/proc/%d/schedstat" % OS.get_process_id(), FileAccess.READ
	)

	return float(file.get_line().get_slice(" ", 0)) / 1000000.0 if file != null else 0.0


## O tempo de cada função na etapa, se os scripts vieram medidos (profile_all.py, com EXTRA).
func _print_profile(stage: String, frames: int) -> void:
	var book: Dictionary = Engine.get_meta(&"cpu_prof", {})
	var labels: Array = book.keys()

	labels.sort_custom(func(a: String, b: String) -> bool: return book[a][0] > book[b][0])

	for label: String in labels.slice(0, PROFILE_LINES):
		print(
			(
				"BENCH prof %s %s ms_quadro=%.3f chamadas_quadro=%.1f"
				% [
					stage,
					label,
					book[label][0] / USEC_PER_MSEC / frames,
					book[label][1] / float(frames)
				]
			)
		)


func _look_around(share: float) -> void:
	(_player.get_node(^"CameraYaw") as Node3D).global_rotation.y = share * TAU


func _clear() -> void:
	for creature: Variant in _creatures:
		if is_instance_valid(creature):
			creature.queue_free()

	_creatures.clear()
	await get_tree().create_timer(SETTLE_SECONDS).timeout


static func _middle(values: PackedFloat64Array) -> float:
	var sorted: PackedFloat64Array = values.duplicate()

	sorted.sort()

	return sorted[sorted.size() / 2]


static func _worst(values: PackedFloat64Array) -> float:
	var sorted: PackedFloat64Array = values.duplicate()
	var count: int = maxi(ceili(values.size() * WORST_SHARE), 1)

	sorted.sort()
	sorted.reverse()

	return (
		Array(sorted.slice(0, count)).reduce(
			func(sum: float, one: float) -> float: return sum + one
		)
		/ count
	)
