class_name FortWater
extends Node3D
## A água que os bandidos do forte prenderam: um tanque de pedra na boca do ramal seco (LongArches,
## linha "fort") e a comporta dele, com a corrente de que só o capitão Varric tem a chave. Com ele
## derrubado, quem gira o volante solta a água: ela corre pelo canal, cai na quebra do meio, segue
## do outro lado e despeja dentro do forte (docs/review/andar1_completo.md, §8). Fica assim nas
## próximas sessões. Números do Claude.

const KEEPER: StringName = &"mini_east"
const KEY: String = "fort"
## Do primeiro pilar para trás até o meio do tanque: entre os dois se entra no canal a pé.
const TANK_BACK: float = 5.6
const GATE_IN: float = 0.9
const SECONDS: float = 9.0
const POOL_SPREAD: float = 2.6
const HEARD_TO: float = 90.0

var sluice: ArchesSluice
var tank: Node3D
## O pé de cada queda.
var falls: Array[Vector3] = []
var length: float = 0.0
var front: float = 0.0

var _line: LongArches.Line
var _ground: Callable
var _clock: float = 0.0
var _paint: ShaderMaterial = ArchesWater.new_paint(0.0)
var _shown: MeshInstance3D
var _voices: Array[AudioStreamPlayer3D] = []
var _mists: Array[GPUParticles3D] = []


## ground: (x, z) -> chão do mundo.
func _init(line: LongArches.Line, ground: Callable) -> void:
	var mouth: Transform3D = ArchesSection.stand(line, 0)

	name = "FortWater"
	_line = line
	_ground = ground
	_raise_tank(mouth)
	_lay_water()
	sluice = ArchesSluice.new(KEY, mouth.translated_local(Vector3(GATE_IN, 0.0, 0.0)), KEEPER)
	add_child(sluice)
	set_process(false)

	if sluice.is_open:
		_reach(length)
	else:
		sluice.opened.connect(set_process.bind(true))


func _process(delta: float) -> void:
	flow(delta)


## A água anda delta segundos.
func flow(delta: float) -> void:
	if not sluice.is_open or has_arrived():
		return

	_clock += delta

	var share: float = minf(_clock / SECONDS, 1.0)

	_reach(length * share * share)

	if share >= 1.0:
		set_process(false)


func has_arrived() -> bool:
	return front >= length


func _reach(metres: float) -> void:
	front = metres
	_shown.visible = front > 0.0
	# A beira rasgada do desenho passa uns metros do ponto exato: cheio, nada fica por molhar.
	_paint.set_shader_parameter(&"front", 1.0e6 if has_arrived() else front)

	if not has_arrived():
		return

	for mist in _mists:
		mist.show()

	for voice in _voices:
		voice.autoplay = true

		if voice.is_inside_tree():
			voice.play()


## O tanque com o cano para o canal, e a água presa nele e no canal até a comporta.
func _raise_tank(mouth: Transform3D) -> void:
	var middle: Vector3 = mouth * Vector3(-TANK_BACK, 0.0, 0.0)
	var still: WaterRibbon = WaterRibbon.new()
	var held: MeshInstance3D

	middle.y = float(_ground.call(middle.x, middle.z))
	tank = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_tank")
	tank.transform = Transform3D(mouth.basis, middle)
	add_child(tank)

	var level: float = middle.y + ArchesWater.TANK_LEVEL - WaterRibbon.POOL_LIFT

	still.spread(
		middle, ArchesWater.TANK_RADIUS, 0.0, func(_x: float, _z: float) -> float: return level, 0.0
	)

	for along: float in [0.1, GATE_IN]:
		still.lay(
			mouth * Vector3(along, ArchesWater.DEEP, 0.0), mouth.basis.z, mouth.basis.x, along
		)

	held = ArchesWater.shown(still, ArchesWater.new_paint(1.0e6))
	add_child(held)


## Da comporta à quebra, e da outra ponta até dentro do forte.
func _lay_water() -> void:
	var ribbon: WaterRibbon = WaterRibbon.new()
	var broken: int = _line.bays.find("P")
	var last: int = _line.bays.find(LongArches.GONE)

	_run(ribbon, GATE_IN, 0, broken)
	_run(ribbon, -ArchesSection.TORN, broken + 2, last)
	_shown = ArchesWater.shown(ribbon, _paint)
	_shown.visible = false
	add_child(_shown)


## Do pilar first (e start metros dele) até a ponta rasgada depois do pilar last, e dali ao chão.
func _run(ribbon: WaterRibbon, start: float, first: int, last: int) -> void:
	var from: Vector3 = ArchesSection.stand(_line, first) * Vector3(start, ArchesWater.DEEP, 0.0)
	var end: Transform3D = ArchesSection.stand(_line, last)
	var lip: Vector3 = end * Vector3(ArchesSection.TORN, ArchesWater.DEEP, 0.0)
	var way: Vector3 = end.basis.x
	var foot: Vector3 = lip + way * WaterRibbon.LEAVES

	ribbon.end()

	for part in 5:
		ribbon.lay(
			from.lerp(lip, part * 0.25),
			end.basis.z,
			way,
			length + part * 0.25 * from.distance_to(lip)
		)

	length += from.distance_to(lip)
	foot.y = float(_ground.call(foot.x, foot.z))
	foot = ribbon.fall(lip, way, foot.y, length)
	length += lip.y - foot.y
	ribbon.spread(foot, POOL_SPREAD, length, _ground)
	length += POOL_SPREAD
	falls.append(foot)
	_add_foot(foot, lip.y - foot.y)


## A bruma e a voz de uma queda.
func _add_foot(foot: Vector3, drop: float) -> void:
	var mist: GPUParticles3D = WaterMist.new(drop)
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	mist.position = foot
	mist.visibility_range_end = WaterMist.SEEN_TO
	mist.visible = false
	add_child(mist)
	_mists.append(mist)
	voice.stream = ArchesWater.SOUND
	voice.unit_size = 9.0
	voice.max_distance = HEARD_TO
	voice.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") >= 0 else &"Master"
	voice.position = foot
	add_child(voice)
	_voices.append(voice)
