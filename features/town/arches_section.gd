class_name ArchesSection
extends Node3D
## Um pedaço dos Arcos Longos na cena: os vãos de uma linha (LongArches) de first até last, com as
## peças em lote (as de perto, as de longe e a sombra) e a colisão. O ArchesView cria os que estão
## perto do herói e solta os outros. As peças são desenhadas em x ao longo da linha, com o fundo do
## canal em zero; as medidas de colisão são as delas (haven_works.py, haven_ruins.py).

const MODEL_PATH: String = "res://art/glasshaven/%s.gltf"
const NEAR: float = 48.0
const SHADOW_REACH: float = 170.0
## Do canal para baixo: o topo do pilar de baixo, o pé dos arcos de baixo e o dos de cima.
const LOW_DECK: float = -7.8
const LOW_SPRING: float = -11.1
const SPRING: float = -4.3
const STACK: float = 6.0
const PIER_SIZE: Vector2 = Vector2(1.9, 3.5)
const WALL_SIZE: Vector2 = Vector2(2.0, 0.45)
const WALL_ACROSS: float = 1.33
const FLOOR_SIZE: Vector2 = Vector2(0.8, 3.1)
## Quanto a ponta rasgada avança: a do vão caído e a de onde se pula.
const TORN: float = 6.4
const LEAP: float = 3.5
## A ponte de corda entre as pontas, e quanto ela cede no meio.
const ROPE_SAG: float = 0.75
const ROPE_SIZE: Vector2 = Vector2(0.12, 1.8)
const ROPE_PARTS: int = 6
## O pano de canal que caiu inteiro e faz de rampa, e até quanto ele se deita.
const SLAB: float = 16.0
const STEEPEST: float = 0.66
## O canal sobre o muro: onde fica a passagem por baixo.
const CULVERT: Vector2 = Vector2(4.2, 6.8)
const WALL_FOOT: float = 7.0
## O degrau do muro roubado, por vão.
const ROBBED: Vector2 = Vector2(9.0, 5.5)
## Do vão que entra na torre só este trecho tem mureta: o resto é a galeria dela.
const TOWARD: float = 3.6
## A escada de madeira: a altura de um lance dobrado e onde ela começa, por cima da mureta.
const FLIGHT: float = 3.0
const STAIR_TOP: float = 1.02
const PIECES: Array[String] = [
	"arches_bay",
	"arches_bay_overgrown",
	"arches_low",
	"arches_head",
	"arches_stack",
	"arches_broken",
	"arches_wide",
	"arches_wall",
	"arches_wall_end",
	"arches_ditch",
	"arches_leap",
	"arches_planks",
	"arches_fallen",
	"arches_heap",
	"arches_stump_low",
	"arches_stump_high",
	"arches_stair",
	"arches_stair_head",
	"arches_toward",
]
const STUMPS: Array[String] = ["arches_stump_low", "arches_stump_high"]
const STUMP_NEEDS: Array[float] = [6.5, 11.5]

var line: LongArches.Line
var first: int
var last: int

var _ground: Callable
## Pilares que são torre: nada deles é posto aqui.
var _towers: Array[int] = []
var _body: StaticBody3D = StaticBody3D.new()
## Peça -> transformações.
var _placed: Dictionary[String, Array] = {}


## bays: o primeiro vão e o que vem depois do último; towers: os pilares da linha em que há torre.
func _init(on: LongArches.Line, bays: Vector2i, ground: Callable, towers: Array[int]) -> void:
	line = on
	first = bays.x
	last = bays.y
	_ground = ground
	_towers = towers
	name = "%s_%d" % [line.name, first]
	position = line.piers[(first + last) >> 1]
	_body.name = "Solid"
	add_child(_body)

	for index in range(first, last):
		_put_bay(index)
		_put_pier(index)

	if last == line.bays.length():
		_put_pier(last)

	for index in line.stairs:
		if index >= first and index < last:
			_put_stair(index)

	for piece in _placed:
		for shown in levels_of(piece, _placed[piece], (last - first) * LongArches.BAY * 0.5):
			add_child(shown)


## A peça no pilar index: x ao longo da linha, o fundo do canal em zero.
static func stand(on: LongArches.Line, index: int, is_back: bool = false) -> Transform3D:
	var from: int = mini(index, on.piers.size() - 2)

	if is_back:
		from = maxi(index - 1, 0)

	var way: Vector3 = (on.piers[from + 1] - on.piers[from]).normalized() * (-1 if is_back else 1)
	var side: Vector3 = way.cross(Vector3.UP).normalized()

	return Transform3D(Basis(way, side.cross(way), side), on.piers[index])


## As letras dos vãos dos dois lados do pilar.
func _beside(index: int) -> String:
	return (
		(line.bays[index - 1] if index > 0 else LongArches.GONE)
		+ (line.bays[index] if index < line.bays.length() else LongArches.GONE)
	)


func _put_bay(index: int) -> void:
	var here: Transform3D = stand(line, index)

	match line.bays[index]:
		"a", "g":
			_put("arches_bay" if line.bays[index] == "a" else "arches_bay_overgrown", here)
			_channel(here, LongArches.BAY)
			_put_low_tier(index, here)
		"w":
			_put_wall(here)
		"d":
			_put("arches_ditch", here)
			_floor(here, LongArches.BAY)
		"W":
			_put("arches_wide", here)
			_channel(here, LongArches.BAY * 2.0)
		"P":
			_put_rope_bridge(index, here)
		"S":
			_put("arches_leap", here)
			_channel(here, LEAP)
			_channel(stand(line, index + 1, true), LEAP)
		"F":
			_put_fallen(index)
		"c":
			_put_toward(here)
		"C":
			_put_toward(stand(line, index + 1, true))
		LongArches.GONE:
			_put_caps(index)


func _put_wall(here: Transform3D) -> void:
	_put("arches_wall", here)
	_channel(here, LongArches.BAY)

	for part: Vector2 in [Vector2(0.0, CULVERT.x), Vector2(CULVERT.y, LongArches.BAY)]:
		_block(
			here.translated_local(Vector3((part.x + part.y) * 0.5, -WALL_FOOT * 0.5 - 0.4, 0.0)),
			Vector3(part.y - part.x, WALL_FOOT, 3.35)
		)


func _put_toward(here: Transform3D) -> void:
	_put("arches_toward", here)
	_channel(here, TOWARD)
	_floor(here, LongArches.BAY)


func _put_low_tier(index: int, here: Transform3D) -> void:
	if not has_low_tier(index) or not has_low_tier(index + 1):
		return

	_put("arches_low", here)
	_block(
		here.translated_local(Vector3(LongArches.BAY * 0.5, LOW_DECK - 0.4, 0.0)),
		Vector3(LongArches.BAY, 0.8, FLOOR_SIZE.y)
	)


func _put_rope_bridge(index: int, here: Transform3D) -> void:
	var from: Vector3 = here * Vector3(TORN - 0.5, 0.03, 0.0)
	var to: Vector3 = stand(line, index + 2, true) * Vector3(TORN - 0.5, 0.03, 0.0)

	_put("arches_planks", _along(here.origin, line.piers[index + 2]))
	_channel(here, TORN)
	_channel(stand(line, index + 2, true), TORN)
	add_rope(_block, from, to, ROPE_SAG)


## O chão da ponte de corda, em ROPE_PARTS caixas que seguem a curva dela. put: (lugar, tamanho).
static func add_rope(put: Callable, from: Vector3, to: Vector3, sag: float) -> void:
	for part in ROPE_PARTS:
		var ends: Array[Vector3] = []

		for share: float in [float(part) / ROPE_PARTS, float(part + 1) / ROPE_PARTS]:
			ends.append(from.lerp(to, share) + Vector3.DOWN * 4.0 * sag * share * (1.0 - share))

		var where: Transform3D = _along(ends[0], ends[1])

		put.call(
			where.translated_local(
				Vector3(ends[0].distance_to(ends[1]) * 0.5, -ROPE_SIZE.x * 0.5, 0.0)
			),
			Vector3(ends[0].distance_to(ends[1]) + 0.08, ROPE_SIZE.x, ROPE_SIZE.y)
		)


## O canal caiu dos dois lados: cada ponta desce ao chão por um pano dele.
func _put_fallen(index: int) -> void:
	var heap: Vector3 = _on_ground(line.piers[index + 2])

	for end: Transform3D in [stand(line, index), stand(line, index + 4, true)]:
		_put_torn(end)

		var slab: Transform3D = slab_of(end, _ground)

		_put("arches_fallen", slab)
		_block(slab.translated_local(Vector3(SLAB * 0.5, -0.45, 0.0)), Vector3(SLAB, 0.9, 2.9))

	_put("arches_heap", Transform3D(Basis(Vector3.UP, index), heap))
	_block(Transform3D(Basis(Vector3.UP, index), heap), Vector3(7.0, 1.3, 4.0))


## O pano caído que desce da ponta end até o chão: x por ele abaixo, SLAB metros.
static func slab_of(end: Transform3D, ground: Callable) -> Transform3D:
	var lip: Vector3 = end * Vector3(TORN - 0.7, 0.04, 0.0)
	var way: Vector3 = Vector3(end.basis.x.x, 0.0, end.basis.x.z).normalized()
	var tilt: float = 0.0
	var foot: Vector3 = lip + way * SLAB

	while tilt < STEEPEST and foot.y > float(ground.call(foot.x, foot.z)) - 0.15:
		tilt += 0.01
		foot = lip + way * SLAB * cos(tilt) + Vector3.DOWN * SLAB * sin(tilt)

	return _along(lip, foot)


func _put_torn(end: Transform3D) -> void:
	_put("arches_broken", end)
	_channel(end, TORN)


## Onde a linha para, ela para como ruína: o arco rasgado, ou o muro que perdeu as pedras.
func _put_caps(index: int) -> void:
	for is_back: bool in [false, true]:
		var pier: int = index + int(is_back)
		var beside: String = _beside(pier)[int(is_back)]

		if beside == LongArches.GONE or beside == "d" or pier in _towers:
			continue

		var end: Transform3D = stand(line, pier, is_back)

		if beside != "w":
			_put_torn(end)
			continue

		_put("arches_wall_end", end)

		var drop: Transform3D = end.rotated_local(Vector3.BACK, -atan2(ROBBED.y, ROBBED.x))

		_block(
			drop.translated_local(Vector3(ROBBED.length() * 0.5, -0.4, 0.0)),
			Vector3(10.4, 0.8, 3.2)
		)


func _put_pier(index: int) -> void:
	var beside: String = _beside(index)

	if index in _towers:
		return

	if beside.contains("-") and not _ends_unit(index):
		if line.bays[index - 1] == "P":
			_put_stump(index)

		return

	if beside == "xx":
		if index % 3 == 1:
			_put_stump(index)

		return

	var here: Transform3D = stand(line, index)
	var foot: float = _foot_of(index) - line.piers[index].y
	var top: float = LOW_DECK

	if foot > SPRING:
		return

	_put("arches_head", here)

	while top > foot:
		_put("arches_stack", here.translated_local(Vector3.UP * top))
		top -= STACK

	_block(
		here.translated_local(Vector3.UP * (foot + SPRING) * 0.5),
		Vector3(PIER_SIZE.x, SPRING - foot, PIER_SIZE.y)
	)


## O pilar index fecha a peça de mais de um vão que vem antes dele (e não fica no meio dela).
func _ends_unit(index: int) -> bool:
	return index == line.bays.length() or line.bays[index] != "-"


func _put_stump(index: int) -> void:
	var spot: Vector3 = _on_ground(line.piers[index])
	var under: float = line.piers[index].y - spot.y
	var kind: int = int(under > STUMP_NEEDS[1])

	if under < STUMP_NEEDS[0]:
		return

	var here: Transform3D = Transform3D(stand(line, index).basis, spot)

	_put(STUMPS[kind], here)
	_block(
		here.translated_local(Vector3.UP * (1.0 + kind * 2.0)),
		Vector3(PIER_SIZE.x, 7.0 + kind * 3.6, PIER_SIZE.y)
	)


## A escada de madeira encostada no pilar, do chão até passar por cima da mureta.
func _put_stair(index: int) -> void:
	var here: Transform3D = stand(line, index)
	var top: float = STAIR_TOP
	var foot: float = float(_ground.call(here.origin.x, here.origin.z)) - here.origin.y - 1.5

	_put("arches_stair_head", here.translated_local(Vector3.UP * top))
	_block(here.translated_local(Vector3(-1.85, top - 0.01, -1.75)), Vector3(0.94, 0.08, 2.0))

	for step in 2:
		_block(
			here.translated_local(Vector3(-1.85, top - 0.62 - 0.34 * step, -0.96 + 0.3 * step)),
			Vector3(1.0, 0.6, 0.32)
		)

	while top > foot:
		var turn: Transform3D = here.translated_local(Vector3.UP * top)

		_put("arches_stair", turn)

		for flight in 2:
			var way: float = 1.0 - flight * 2.0
			var low: Vector3 = Vector3(
				-1.5 * way, -FLIGHT * (1.0 - flight * 0.5), -3.8 + flight * 1.1
			)
			var slope: Transform3D = _along(low, low + Vector3(3.0 * way, FLIGHT * 0.5, 0.0))

			_block(
				turn * slope.translated_local(Vector3(1.68, -0.02, 0.0)), Vector3(3.5, 0.1, 1.06)
			)
			_block(
				turn.translated_local(
					Vector3(1.85 * way, -FLIGHT * 0.5 * (1.0 - flight) - 0.04, -3.25)
				),
				Vector3(0.96, 0.08, 2.2)
			)

		top -= FLIGHT


## O chão mais baixo debaixo do pé do pilar. A silhueta de longe usa os mesmos
## quatro cantos que a seção aberta, nunca uma medida aproximada pelo centro.
static func foot_of(on: LongArches.Line, index: int, ground: Callable) -> float:
	var here: Transform3D = stand(on, index)
	var lowest: float = INF

	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var spot: Vector3 = here * Vector3(corner.x * 1.0, 0.0, corner.y * 1.8)

		lowest = minf(lowest, ground.call(spot.x, spot.z))

	return lowest


func _foot_of(index: int) -> float:
	return foot_of(line, index, _ground)


## O chão fica fundo o bastante para um segundo andar de arcos.
static func has_low_tier_at(on: LongArches.Line, index: int, ground: Callable) -> bool:
	return foot_of(on, index, ground) - on.piers[index].y < LOW_SPRING - 2.0


func has_low_tier(index: int) -> bool:
	return has_low_tier_at(line, index, _ground)


func _on_ground(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _ground.call(spot.x, spot.z), spot.z)


static func _along(from: Vector3, to: Vector3) -> Transform3D:
	var way: Vector3 = (to - from).normalized()
	var side: Vector3 = way.cross(Vector3.UP).normalized()

	return Transform3D(Basis(way, side.cross(way), side), from)


func _put(piece: String, where: Transform3D) -> void:
	_placed.get_or_add(piece, []).append(where.translated(-position))


## O chão e as duas muretas do canal, do pilar até reach metros dele.
func _channel(from: Transform3D, reach: float) -> void:
	_floor(from, reach)

	for side: float in [-WALL_ACROSS, WALL_ACROSS]:
		_block(
			from.translated_local(Vector3(reach * 0.5, 0.05, side)),
			Vector3(reach + 0.1, WALL_SIZE.x, WALL_SIZE.y)
		)


func _floor(from: Transform3D, reach: float) -> void:
	_block(
		from.translated_local(Vector3(reach * 0.5, -FLOOR_SIZE.x * 0.5, 0.0)),
		Vector3(reach + 0.1, FLOOR_SIZE.x, FLOOR_SIZE.y)
	)


func _block(where: Transform3D, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	var holder: int = _body.create_shape_owner(_body)

	box.size = size
	_body.shape_owner_set_transform(holder, where.translated(-position))
	_body.shape_owner_add_shape(holder, box)


## A peça repetida: a malha de perto, a de longe e a sombra. half: meio comprimento do conjunto.
static func levels_of(piece: String, spots: Array, half: float) -> Array[MultiMeshInstance3D]:
	var near: MultiMeshInstance3D = batch(piece, spots)
	var far: MultiMeshInstance3D = batch(piece + BuiltPiece.FAR_SUFFIX, spots)
	var shade: MultiMeshInstance3D = batch(piece + BuiltPiece.FAR_SUFFIX, spots)
	var reach: float = NEAR + half

	near.visibility_range_end = reach
	far.visibility_range_begin = reach - BuiltPiece.OVERLAP
	shade.multimesh.mesh = SingleShadow.joined_mesh_of(shade.multimesh.mesh)
	shade.visibility_range_end = SHADOW_REACH + reach
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	return [near, far, shade]


## A peça repetida em cada lugar de spots, num desenho só.
static func batch(piece: String, spots: Array) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var many: MultiMesh = MultiMesh.new()

	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh_of(piece)
	many.instance_count = spots.size()

	for index in spots.size():
		many.set_instance_transform(index, spots[index])

	shown.multimesh = many
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return shown


static func mesh_of(piece: String) -> Mesh:
	var model: Node = (load(MODEL_PATH % piece) as PackedScene).instantiate()
	var found: Mesh = (
		(model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	)

	model.free()

	return found
