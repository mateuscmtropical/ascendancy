class_name ArchesView
extends Node3D
## Os Arcos Longos na cena (o traçado é de LongArches). De longe, cada pedaço de SECTION vãos é uma
## silhueta lisa num desenho só; perto do herói o ArchesSection põe no lugar dela as pedras, as
## pontes de corda, as escadas e a colisão. As torres, a ponte da estrada e a passarela que sai do
## canal quebrado de Glasshaven ficam sempre na cena. Alcances: números do Claude.

const SECTION: int = 8
## Metros do herói ao meio do pedaço: abre, e só fecha mais longe. Até AT_ONCE abre no mesmo quadro.
const OPEN: float = 330.0
const CLOSE: float = 400.0
const AT_ONCE: float = 120.0
const LOOK_SECONDS: float = 0.2
const SKY_BAY: String = "arches_sky"
const SKY_DUAL_BAY: String = "arches_sky_dual"
const SKY_BY_BAY: Dictionary[String, String] = {
	"a": "arches_sky",
	"g": "arches_sky",
	"c": "arches_sky",
	"C": "arches_sky",
	"S": "arches_sky",
	"W": "arches_sky_wide",
	"w": "arches_sky_wall",
}
## Do meio do canal quebrado da cidade, meio metro para dentro da ponta, ao primeiro pilar.
const CITY_END: Vector2 = Vector2(3692.95, -3298.63)
const FOOTBRIDGE: float = 50.0
const FOOTBRIDGE_SAG: float = 3.4
const TORN: float = 6.4
## Nas torres (metros da peça): as lanternas, e a brasa do farol.
const BEACON_FIRE: Vector3 = Vector3(0.0, 16.4, 0.0)
const BEACON_LAMP: Vector3 = Vector3(-5.6, 2.2, 4.4)
const FALL_LAMPS: Array[Vector3] = [Vector3(-4.2, 2.4, -2.4), Vector3(4.6, -15.6, -1.5)]
## A nascente, na clareira do corte: o tanque ao lado do canal, e a boca no paredão atrás dele.
const SPRING: Vector2 = Vector2(3876.2, -2168.0)
const MOUTH: Vector2 = Vector2(3869.4, -2168.0)
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.4
const LAMP_RANGE: float = 11.0


## Um pedaço da linha: a silhueta sempre pronta, e as pedras quando o herói está perto.
class Slot:
	extends RefCounted
	var line: LongArches.Line
	var bays: Vector2i
	var middle: Vector3
	var sky: Node3D
	var section: ArchesSection


var beacon: Node3D
var fall: Node3D
var finds: ArchesFinds
var water: ArchesWater

var _ground: Callable
var _viewer: Node3D
var _slots: Array[Slot] = []
var _seconds: float = 0.0
## Presas aqui, as peças ficam na memória e abrir um pedaço não lê o disco.
var _kept: Array[Resource] = []


## ground: (x, z) -> chão do mundo; viewer: em volta de quem as pedras aparecem.
func _init(ground: Callable, day_night: DayNightCycle, viewer: Node3D) -> void:
	name = "LongArches"
	_ground = ground
	_viewer = viewer
	_keep_pieces()

	for line in LongArches.lines:
		for first in range(0, line.bays.length(), SECTION):
			_slots.append(_slot_of(line, first))

	_raise_towers(day_night)
	_raise_footbridge()
	_raise_spring()
	add_child(GorgeRocks.new(ground))
	finds = ArchesFinds.new(beacon, fall)
	add_child(finds)
	add_child(ArchesBridge.new())
	water = ArchesWater.new(ground, viewer)
	add_child(water)
	add_child(FortPostern.new(ground, day_night))


func _process(delta: float) -> void:
	_seconds -= delta

	if _seconds <= 0.0 and is_instance_valid(_viewer):
		_seconds = LOOK_SECONDS
		look_from(_viewer.global_position)


## Abre o que está perto do ponto (os muito perto já, dos outros um por vez) e fecha o que ficou
## longe.
func look_from(spot: Vector3) -> void:
	var next: Slot = null
	var nearest: float = OPEN

	for slot in _slots:
		var away: float = slot.middle.distance_to(spot)

		if slot.section != null:
			if away > CLOSE:
				_close(slot)
		elif away < AT_ONCE:
			_open(slot)
		elif away < nearest:
			nearest = away
			next = slot

	if next != null:
		_open(next)


## Abre de uma vez tudo o que está a menos de reach metros do ponto.
func open_all(spot: Vector3, reach: float = OPEN) -> void:
	for slot in _slots:
		if slot.section == null and slot.middle.distance_to(spot) < reach:
			_open(slot)


func _open(slot: Slot) -> void:
	slot.section = ArchesSection.new(slot.line, slot.bays, _ground, _towers_on(slot.line))
	add_child(slot.section)
	slot.sky.hide()


func _close(slot: Slot) -> void:
	slot.section.queue_free()
	slot.section = null
	slot.sky.show()


static func _towers_on(line: LongArches.Line) -> Array[int]:
	# O ramo do forte sai do chão da encosta: não tem torre.
	if line.name == "fort":
		return []

	if line.name != "upper":
		return [0]

	return [LongArches.beacon, line.piers.size() - 1]


## Só troca o lote de arcos simples quando todos os vãos daquele lote têm os
## dois níveis de verdade. Assim, não cria outro lote de desenho nem desenha
## um arco inferior falso nos trechos mistos, quebrados ou rasos.
static func uses_dual_sky(line: LongArches.Line, bays: Vector2i, ground: Callable) -> bool:
	var has_bay: bool = false

	for index: int in range(bays.x, bays.y):
		var bay: String = line.bays[index]

		if SKY_BY_BAY.get(bay, "") != SKY_BAY:
			continue
		if bay != "a" and bay != "g":
			return false

		has_bay = true

	if not has_bay:
		return false

	# A malha distante é montada uma vez. Cada pilar contíguo compartilha os
	# quatro testes de chão com o vão vizinho do mesmo lote.
	var lower: Dictionary[int, bool] = {}

	for index: int in range(bays.x, bays.y):
		if line.bays[index] != "a" and line.bays[index] != "g":
			continue

		for pier: int in [index, index + 1]:
			if not lower.has(pier):
				lower[pier] = ArchesSection.has_low_tier_at(line, pier, ground)
			if not lower[pier]:
				return false

	return true


## A silhueta continua com exatamente os mesmos lugares, giros e lotes;
## nos trechos de dois andares troca apenas a malha simplificada do lote.
static func sky_spots(
	line: LongArches.Line, bays: Vector2i, middle: Vector3, ground: Callable
) -> Dictionary[String, Array]:
	var spots: Dictionary[String, Array] = {}
	var dual: bool = uses_dual_sky(line, bays, ground)

	for index: int in range(bays.x, bays.y):
		if SKY_BY_BAY.has(line.bays[index]):
			var piece: String = SKY_BY_BAY[line.bays[index]]

			if dual and piece == SKY_BAY:
				piece = SKY_DUAL_BAY

			spots.get_or_add(piece, []).append(ArchesSection.stand(line, index).translated(-middle))

	return spots


func _slot_of(line: LongArches.Line, first: int) -> Slot:
	var slot: Slot = Slot.new()

	slot.line = line
	slot.bays = Vector2i(first, mini(first + SECTION, line.bays.length()))
	slot.middle = line.piers[(slot.bays.x + slot.bays.y) >> 1]
	slot.sky = Node3D.new()
	slot.sky.position = slot.middle
	add_child(slot.sky)

	var spots: Dictionary[String, Array] = sky_spots(line, slot.bays, slot.middle, _ground)

	for piece in spots:
		slot.sky.add_child(ArchesSection.batch(piece, spots[piece]))

	return slot


func _raise_towers(day_night: DayNightCycle) -> void:
	var upper: LongArches.Line = LongArches.line_of("upper")
	var lamps: Array[OmniLight3D] = []

	beacon = _raise("arches_beacon", ArchesSection.stand(upper, LongArches.beacon))
	fall = _raise("arches_fall", ArchesSection.stand(upper, upper.piers.size() - 1, true))
	fall.rotate_object_local(Vector3.UP, PI)

	for at: Vector3 in [BEACON_FIRE, BEACON_LAMP]:
		lamps.append(_lamp(beacon.transform * at))

	for at in FALL_LAMPS:
		lamps.append(_lamp(fall.transform * at))

	lamps[0].omni_range = LAMP_RANGE * 3.0
	lamps[0].light_energy = LAMP_ENERGY * 2.0
	add_child(LampRow.new(lamps, day_night))

	var glow: BeaconGlow = BeaconGlow.new(lamps[0])

	glow.position = lamps[0].position
	add_child(glow)


func _raise(piece: String, where: Transform3D) -> Node3D:
	var tower: Node3D = BuiltPiece.raise(ArchesSection.MODEL_PATH, piece)
	var way: Vector3 = where.basis.x

	tower.position = where.origin
	tower.rotation.y = atan2(-way.z, way.x)
	add_child(tower)

	return tower


func _lamp(at: Vector3) -> OmniLight3D:
	return BuiltPiece.lamp(at, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE)


## A ponte de corda comprida: do canal quebrado da cidade, por cima dos tocos e da estrada, até a
## ponta rasgada do primeiro pilar.
func _raise_footbridge() -> void:
	var pier: Vector3 = LongArches.line_of("upper").piers[0]
	var start: Vector3 = Vector3(CITY_END.x, pier.y, CITY_END.y)
	var way: Vector3 = (pier - start).normalized()
	var piece: Node3D = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_footbridge")
	var body: StaticBody3D = StaticBody3D.new()
	var put: Callable = func(where: Transform3D, size: Vector3) -> void:
		ArchesBridge.block(body, where, size)

	piece.position = start
	piece.rotation.y = atan2(-way.z, way.x)
	add_child(piece)
	body.name = "Solid"
	add_child(body)
	ArchesSection.add_rope(
		put, start + Vector3.UP * 0.03, start + way * FOOTBRIDGE + Vector3.UP * 0.03, FOOTBRIDGE_SAG
	)

	var torn: Transform3D = Transform3D(piece.basis, pier - way * TORN * 0.5)

	put.call(
		torn.translated_local(Vector3.DOWN * 0.4), Vector3(TORN, 0.8, ArchesSection.FLOOR_SIZE.y)
	)

	for side: float in [-ArchesSection.WALL_ACROSS, ArchesSection.WALL_ACROSS]:
		put.call(
			torn.translated_local(Vector3(0.0, 0.05, side)),
			Vector3(TORN, ArchesSection.WALL_SIZE.x, ArchesSection.WALL_SIZE.y)
		)


func _raise_spring() -> void:
	var pool: Node3D = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_basin")
	var mouth: Node3D = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_mouth")
	var body: StaticBody3D = StaticBody3D.new()

	pool.position = Vector3(SPRING.x, ArchesGround.CUT_FLOOR, SPRING.y)
	mouth.position = Vector3(MOUTH.x, ArchesGround.CUT_FLOOR, MOUTH.y)
	mouth.rotation.y = PI
	body.name = "SpringSolid"
	add_child(pool)
	add_child(mouth)
	add_child(body)
	ArchesBridge.block(
		body, mouth.transform.translated_local(Vector3(1.2, 0.0, 0.0)), Vector3(0.6, 8.0, 7.2)
	)


func _keep_pieces() -> void:
	for piece in ArchesSection.PIECES:
		for suffix: String in ["", BuiltPiece.FAR_SUFFIX]:
			_kept.append(load(ArchesSection.MODEL_PATH % (piece + suffix)))
