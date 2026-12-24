class_name ArchesWater
extends Node3D
## A água volta aos Arcos Longos: três comportas (a da nascente, a do farol e a da torre da queda)
## e os três trechos que elas soltam, até o tanque no fim da linha, em Eastwater. Abertas em
## qualquer ordem, a água só passa pela de baixo quando a de cima já correu. Ela anda pelo canal,
## cai em cortina onde ele quebrou e segue do outro lado: o cano de chumbo debaixo do canal, que os
## Linkmites roem, ainda leva uma parte. Referência: a água de Zelda Breath of the Wild, que muda o
## lugar (docs/review/andar1_completo.md, §6.7). Números do Claude.

## Encheu o tanque de Eastwater.
signal arrived

const SHADER: Shader = preload("res://art/shaders/channel_water.gdshader")
const RIPPLES_A: Texture2D = preload("res://art/textures/water_ripple_a.tres")
const RIPPLES_B: Texture2D = preload("res://art/textures/water_ripple_b.tres")
const FOAM: Texture2D = preload("res://art/textures/water/water_foam.png")
const SOUND: AudioStream = preload("res://art/audio/ambience/stream_loop.wav")
const KEYS: Array[String] = ["spring", "beacon", "fall"]
## O pilar em que a comporta do farol e a da queda estão (a da nascente fica entre o tanque e o
## canal), e aquele por onde a água da nascente entra.
const BEACON_PIER: int = 2
const FALL_PIER: int = 2
const SPRING_PIER: int = 101
const SPRING_GATE: float = 6.4
const POOL_RADIUS: float = 4.35
const POOL_LEVEL: float = 0.42
## Do fundo do canal à água.
const DEEP: float = 0.3
## Quanto a água leva para correr cada trecho: devagar na saída, e depois mais que a pé.
const SECONDS: Array[float] = [16.0, 26.0, 14.0]
const CHUNK_BAYS: int = 8
const SEEN_TO: float = 1100.0
## Queda menor que isto não faz poça nem bruma.
const TALL: float = 3.0
const TRICKLE: float = 0.25
const POOL_SPREAD: float = 3.2
## A coroa do muro roubado, por onde a água desce em vez de cair (ArchesSection.ROBBED).
const ROBBED: Vector2 = ArchesSection.ROBBED
## O tanque do fim da linha (peça arches_tank): metros além do último pilar, até onde vai a água
## dele e a altura dela.
const TANK: float = 4.6
const TANK_RADIUS: float = 2.85
const TANK_LEVEL: float = 0.95
const LIP: float = 1.0
const HEARD_TO: float = 150.0
const LOOK_SECONDS: float = 0.3

var sluices: Array[ArchesSluice] = []
## De cada trecho: quantos metros tem e até onde a água já foi.
var lengths: Array[float] = [0.0, 0.0, 0.0]
var fronts: Array[float] = [0.0, 0.0, 0.0]
## O pé de cada queda, e a que metro do trecho ela está.
var falls: Array[Dictionary] = []
var tank: Transform3D

var _ground: Callable
var _viewer: Node3D
var _clocks: Array[float] = [0.0, 0.0, 0.0]
var _paints: Array[ShaderMaterial] = []
var _pieces: Array[Dictionary] = []
var _mists: Array[Dictionary] = []
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _seconds: float = 0.0

## O trecho que está sendo desenhado: a fita aberta, os metros e os vãos dela.
var _ribbon: WaterRibbon = WaterRibbon.new()
var _stretch: int = 0
var _metres: float = 0.0
var _begins: float = 0.0
var _last: Vector3 = Vector3.INF
var _bays: int = 0
## O último corte da fita: a beira, o rumo, os metros e a inclinação dele.
var _cut: Array = []


## ground: (x, z) -> chão do mundo; viewer: em volta de quem a água se ouve.
func _init(ground: Callable, viewer: Node3D) -> void:
	var upper: LongArches.Line = LongArches.line_of("upper")
	var low: LongArches.Line = LongArches.line_of("low")
	var beacon: int = LongArches.beacon + BEACON_PIER

	name = "Water"
	_ground = ground
	_viewer = viewer

	for index in KEYS.size():
		_paints.append(new_paint(0.0))

	_fill_spring()
	_start(0)
	_feed(upper)
	_run(upper, SPRING_PIER + 1, beacon)
	_start(1)
	_run(upper, beacon, upper.piers.size() - 1)
	_run(low, 0, FALL_PIER)
	_start(2)
	_run(low, FALL_PIER, low.piers.size() - 1)
	_fill_tank(low)
	_close()
	lengths[_stretch] = _metres
	_raise_sluices(upper, low, beacon)
	_voice.stream = SOUND
	_voice.unit_size = 14.0
	_voice.max_distance = HEARD_TO
	_voice.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") >= 0 else &"Master"
	add_child(_voice)
	_catch_up()


func _process(delta: float) -> void:
	flow(delta)
	_seconds -= delta

	if _seconds <= 0.0 and is_instance_valid(_viewer):
		_seconds = LOOK_SECONDS
		_listen(_viewer.global_position)


## A água anda delta segundos: um trecho de cada vez, o de baixo só depois do de cima cheio.
func flow(delta: float) -> void:
	for index in KEYS.size():
		if not sluices[index].is_open:
			return

		if fronts[index] >= lengths[index]:
			continue

		_clocks[index] += delta

		var share: float = minf(_clocks[index] / SECONDS[index], 1.0)

		fronts[index] = lengths[index] * share * share
		_wet(index)

		if share >= 1.0 and index == KEYS.size() - 1:
			arrived.emit()

		return


## A água corre até Eastwater?
func has_arrived() -> bool:
	return fronts[-1] >= lengths[-1]


## front: até que metro a água vai; o material de todas as fitas de um trecho.
static func new_paint(front: float) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()

	paint.shader = SHADER
	paint.set_shader_parameter(&"ripple_normal_a", RIPPLES_A)
	paint.set_shader_parameter(&"ripple_normal_b", RIPPLES_B)
	paint.set_shader_parameter(&"foam_noise", FOAM)
	paint.set_shader_parameter(&"front", front)

	return paint


## O que já corria quando o jogo foi fechado corre desde o começo.
func _catch_up() -> void:
	for index in KEYS.size():
		if not sluices[index].is_open:
			break

		fronts[index] = lengths[index]
		_wet(index)


## Mostra o que a água alcançou no trecho index.
func _wet(index: int) -> void:
	# A beira rasgada do desenho passa uns metros do ponto exato: cheio, nada fica por molhar.
	var is_full: bool = fronts[index] >= lengths[index]

	_paints[index].set_shader_parameter(&"front", 1.0e6 if is_full else fronts[index])

	for piece in _pieces:
		if piece["stretch"] == index:
			(piece["node"] as Node3D).visible = piece["from"] < fronts[index]


## A voz da água fica no pé da queda mais perto de quem ouve, das que já correm; a bruma só trabalha
## no pé das que se veem.
func _listen(spot: Vector3) -> void:
	var nearest: float = HEARD_TO

	for fall in falls:
		var away: float = spot.distance_to(fall["foot"])

		if fall["from"] < fronts[fall["stretch"]] and away < nearest:
			nearest = away
			_voice.position = fall["foot"]

	for mist in _mists:
		(mist["node"] as Node3D).visible = (
			mist["from"] < fronts[mist["stretch"]]
			and spot.distance_to((mist["node"] as Node3D).position) < WaterMist.SEEN_TO
		)

	if nearest < HEARD_TO and not _voice.playing:
		_voice.play()
	elif nearest >= HEARD_TO and _voice.playing:
		_voice.stop()


func _raise_sluices(upper: LongArches.Line, low: LongArches.Line, beacon: int) -> void:
	var spring: Vector3 = _spring()
	var places: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, spring + Vector3.RIGHT * SPRING_GATE),
		ArchesSection.stand(upper, beacon),
		ArchesSection.stand(low, FALL_PIER),
	]

	for index in KEYS.size():
		sluices.append(ArchesSluice.new(KEYS[index], places[index]))
		add_child(sluices[index])


static func _spring() -> Vector3:
	return Vector3(ArchesView.SPRING.x, ArchesGround.CUT_FLOOR, ArchesView.SPRING.y)


## O tanque da nascente nunca secou: é a comporta dele que está fechada.
func _fill_spring() -> void:
	var pool: WaterRibbon = WaterRibbon.new()
	var level: float = _spring().y + POOL_LEVEL - WaterRibbon.POOL_LIFT

	pool.spread(_spring(), POOL_RADIUS, 0.0, func(_x: float, _z: float) -> float: return level, 0.0)
	add_child(_shown(pool, new_paint(1.0e6)))


## Do tanque, por baixo da comporta, até o meio do canal, e dali para onde ele corre.
func _feed(upper: LongArches.Line) -> void:
	var from: Vector3 = _spring() + Vector3(POOL_RADIUS - 0.4, POOL_LEVEL, 0.0)
	var next: Vector3 = upper.piers[SPRING_PIER + 1]
	var turn: Vector3 = Vector3(next.x, upper.piers[SPRING_PIER].y + DEEP, from.z)

	_lay(from, Vector3.RIGHT)
	_lay(turn - Vector3.RIGHT * WaterRibbon.HALF, Vector3.RIGHT)
	_lay(turn + Vector3.RIGHT * WaterRibbon.HALF, Vector3.RIGHT)
	_ribbon.end()
	_lay(turn + Vector3.FORWARD * WaterRibbon.HALF, Vector3.BACK)


## A água da linha, do pilar first ao last.
func _run(line: LongArches.Line, first: int, last: int) -> void:
	var index: int = first

	while index < last:
		var here: Transform3D = ArchesSection.stand(line, index)
		var bay: String = line.bays[index]
		var spans: int = 1

		while index + spans < last and line.bays[index + spans] == "-":
			spans += 1

		match bay:
			"S":
				_pour(here, ArchesSection.LEAP)
				_rise(line, index + spans, ArchesSection.LEAP)
			"P":
				_pour(here, ArchesSection.TORN)
				_rise(line, index + spans, ArchesSection.TORN)
			"F":
				_slide(here, ArchesSection.slab_of(here, _ground), ArchesSection.SLAB)
				_rise(line, index + spans, ArchesSection.TORN)
			"c":
				_lay(here * Vector3(0.0, DEEP, 0.0), here.basis.x)
				_lay(here * Vector3(ArchesSection.TOWARD, DEEP, 0.0), here.basis.x)
				_break(true)
			"C":
				_rise(line, index + spans, ArchesSection.TOWARD)
			LongArches.GONE:
				while index + spans < last and line.bays[index + spans] == LongArches.GONE:
					spans += 1

				_leave(line, index, here)
				_enter(line, index + spans)
			_:
				_lay(here * Vector3(0.0, DEEP, 0.0), here.basis.x)

		index += spans
		_bays += spans

		if _bays >= CHUNK_BAYS:
			_split()

	_lay(line.piers[last] + Vector3.UP * DEEP, ArchesSection.stand(line, last, true).basis.x * -1.0)


## O canal acaba no pilar index: em arco rasgado a água cai; no muro roubado desce pelos degraus.
func _leave(line: LongArches.Line, index: int, here: Transform3D) -> void:
	var before: String = line.bays[index - 1]

	if before == "w":
		var slope: Transform3D = here.rotated_local(Vector3.BACK, -atan2(ROBBED.y, ROBBED.x))

		_slide(here, slope, ROBBED.length())
	elif before == "d":
		_lay(here * Vector3(0.0, DEEP, 0.0), here.basis.x)
		_break(true)
	else:
		_pour(here, ArchesSection.TORN)


## O canal recomeça no pilar index.
func _enter(line: LongArches.Line, index: int) -> void:
	if line.bays[index] == "w" or line.bays[index] == "d":
		_rise(line, index, 0.0)
	else:
		_rise(line, index, ArchesSection.TORN)


## A água reaparece do outro lado do vão, back metros antes do pilar index.
func _rise(line: LongArches.Line, index: int, back: float) -> void:
	var there: Transform3D = ArchesSection.stand(line, index, true)

	_ribbon.end()
	_lay(there * Vector3(back, DEEP, 0.0), -there.basis.x)


## Do pilar here até reach metros adiante, e dali em queda até o chão.
func _pour(here: Transform3D, reach: float) -> void:
	var way: Vector3 = Vector3(here.basis.x.x, 0.0, here.basis.x.z).normalized()
	var lip: Vector3 = here * Vector3(reach, DEEP, 0.0)
	var foot: Vector3 = lip + way * WaterRibbon.LEAVES

	_lay(here * Vector3(0.0, DEEP, 0.0), here.basis.x)
	_lay(lip, here.basis.x)
	foot.y = float(_ground.call(foot.x, foot.z))

	if lip.y - foot.y > TRICKLE:
		_land(_ribbon.fall(lip, way, foot.y, _metres), lip.y - foot.y)

	_break(false)


## Desce deitada por along (x para baixo), length metros ou até entrar no chão.
func _slide(here: Transform3D, along: Transform3D, length: float) -> void:
	var foot: Vector3 = along * Vector3(length, 0.0, 0.0)

	_lay(here * Vector3(0.0, DEEP, 0.0), here.basis.x)

	for part in 5:
		var share: float = part / 4.0

		_lay(
			along * Vector3(length * share, DEEP * 0.6, 0.0),
			along.basis.x,
			Vector2(0.45 * smoothstep(0.0, 0.3, share), share * 0.5)
		)

	foot.y = float(_ground.call(foot.x, foot.z))
	_land(foot, maxf(along.origin.y - foot.y, 0.0))
	_break(false)


## A água que chega ao chão em foot, depois de cair drop metros: poça, bruma e voz.
func _land(foot: Vector3, drop: float) -> void:
	falls.append({"foot": foot, "drop": drop, "stretch": _stretch, "from": _metres + drop})

	if drop < TALL:
		return

	_ribbon.spread(foot, POOL_SPREAD, _metres + drop, _ground)
	_add_mist(foot, drop)


func _add_mist(foot: Vector3, drop: float) -> void:
	var mist: GPUParticles3D = WaterMist.new(drop)

	mist.position = foot
	mist.visible = false
	add_child(mist)
	_mists.append({"node": mist, "stretch": _stretch, "from": _metres + drop})


## O último arco despeja no tanque de pedra, à beira da vila.
func _fill_tank(low: LongArches.Line) -> void:
	var here: Transform3D = ArchesSection.stand(low, low.piers.size() - 1, true)
	var way: Vector3 = -Vector3(here.basis.x.x, 0.0, here.basis.x.z).normalized()
	var middle: Vector3 = here.origin + way * TANK
	var lip: Vector3 = here.origin + way * LIP + Vector3.UP * DEEP

	middle.y = float(_ground.call(middle.x, middle.z))
	tank = Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), middle)

	var level: float = middle.y + TANK_LEVEL
	var trough: Node3D = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_tank")

	trough.transform = tank
	add_child(trough)
	_lay(lip, way)

	var foot: Vector3 = _ribbon.fall(lip, way, level, _metres)

	_metres += lip.y - level
	falls.append({"foot": foot, "drop": lip.y - level, "stretch": _stretch, "from": _metres})
	_ribbon.spread(
		middle,
		TANK_RADIUS,
		_metres,
		func(_x: float, _z: float) -> float: return level - WaterRibbon.POOL_LIFT,
		0.0
	)
	_metres += TANK_RADIUS
	_add_mist(foot, TALL)


func _lay(at: Vector3, way: Vector3, slope: Vector2 = Vector2.ZERO) -> void:
	if _last != Vector3.INF:
		_metres += _last.distance_to(at)

	_last = at
	_cut = [way.cross(Vector3.UP).normalized(), way.normalized(), _metres, slope]
	_ribbon.lay(_last, _cut[0], _cut[1], _cut[2], _cut[3])


## A fita se parte. is_hidden: some dentro da torre ou da terra, e a conta dos metros espera o outro
## lado.
func _break(is_hidden: bool) -> void:
	_ribbon.end()

	if is_hidden:
		_last = Vector3.INF


func _start(stretch: int) -> void:
	if stretch > 0:
		_close()
		lengths[_stretch] = _metres

	_stretch = stretch
	_metres = 0.0
	_begins = 0.0
	_last = Vector3.INF


## Fecha a malha e começa outra ligada a ela: a nova repete o último corte da velha.
func _split() -> void:
	var is_open: bool = _ribbon.is_open()

	_close()

	if is_open:
		_ribbon.lay(_last, _cut[0], _cut[1], _cut[2], _cut[3])


func _close() -> void:
	_bays = 0

	if not _ribbon.is_empty():
		var node: MeshInstance3D = _shown(_ribbon, _paints[_stretch])

		node.visible = false
		add_child(node)
		_pieces.append({"node": node, "stretch": _stretch, "from": _begins})

	_ribbon = WaterRibbon.new()
	_begins = _metres


static func _shown(ribbon: WaterRibbon, paint: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()

	node.mesh = ribbon.mesh()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = SEEN_TO

	return node
