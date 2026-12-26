class_name WildsPlaceWall
extends RefCounted
## O muro (de pedra, cerca baixa ou paliçada de toras) em volta de um lugar, com portões, torres e
## trechos caídos. Cada lado vira peças de PIECE_LENGTH metros; o gerador só cria as que caem no
## pedaço (a posição de cada uma nasce do índice dela, sem sorteio em fila).

enum Style { STONE, FENCE, PALISADE }

## Lado: para onde aponta o fora e a direção em que se anda ao longo dele (de um canto a outro).
const SIDES: Array[Dictionary] = [
	{"out": Vector2(0.0, -1.0), "along": Vector2(1.0, 0.0)},
	{"out": Vector2(1.0, 0.0), "along": Vector2(0.0, 1.0)},
	{"out": Vector2(0.0, 1.0), "along": Vector2(-1.0, 0.0)},
	{"out": Vector2(-1.0, 0.0), "along": Vector2(0.0, -1.0)},
]
const SINK_REACH: float = 12.0
const LOG_SPACING: float = 0.75
const LOG_HEIGHT_SPREAD: Vector2 = Vector2(0.85, 1.15)
const SUNK: float = 0.3
const BROKEN_SHARE: float = 0.35
const COLLIDER_HEIGHT: float = 3.0
## Distância do portão aberto até a primeira torre de cada lado (torres de portão).
const GATE_TOWER_GAP: float = 5.0
## Do meio do portão ao meio de cada torre dele, e a caixa delas (tools_src/glassworks_square.py).
const GATE_TOWER_AT: float = 8.3
const GATE_TOWER_BOX: Vector3 = Vector3(7.6, 13.0, 7.4)


## Dados de um muro. rect é a linha do muro (o miolo menos a folga).
class Spec:
	extends RefCounted
	var rect: Rect2 = Rect2()
	var style: Style = Style.STONE
	var thickness: float = 2.0
	var height: float = 6.0
	var piece_length: float = 10.0
	## Lados com portão: direções de fora (Vector2) iguais às de SIDES.
	var gates: Array[Vector2] = []
	var gate_gap: float = 12.0
	## Modelo posto no vão do portão (-1 = só o vão) e torre dos cantos (-1 = nenhuma).
	var gate_part: int = -1
	var tower_part: int = -1
	## Torre extra a cada tantos metros ao longo do lado (0 = só nos cantos e no portão).
	var tower_every: float = 0.0
	## 0 a 1: chance de uma peça faltar ou ficar pela metade; de uma torre cair.
	var decay: float = 0.0
	## (ponto) -> ali já há um muro feito à mão (vazio = em lugar nenhum).
	var is_taken: Callable = Callable()

	func is_free_at(point: Vector2) -> bool:
		return not is_taken.is_valid() or not is_taken.call(point)


static func fill(sink: WildsPlaceSink, spec: Spec) -> void:
	var reach: Rect2 = sink.area.grow(SINK_REACH)

	for side in SIDES.size():
		if _side_line(spec, side).intersects(reach) or _side_line(spec, side).size.length() == 0.0:
			_fill_side(sink, spec, side)


## O retângulo (fino) que o lado ocupa: serve para pular o lado que não toca o pedaço.
static func _side_line(spec: Spec, side: int) -> Rect2:
	var start: Vector2 = _corner(spec, side)
	var finish: Vector2 = _corner(spec, (side + 1) % SIDES.size())

	return Rect2(start, Vector2.ZERO).expand(finish).grow(spec.thickness)


static func _fill_side(sink: WildsPlaceSink, spec: Spec, side: int) -> void:
	var out: Vector2 = SIDES[side]["out"]
	var length: float = spec.rect.size.x
	var has_gate: bool = spec.gates.has(out)
	var half_gap: float = spec.gate_gap * 0.5
	var spans: Array[Vector2] = [Vector2(0.0, length)]

	if has_gate:
		spans = [Vector2(0.0, length * 0.5 - half_gap), Vector2(length * 0.5 + half_gap, length)]

	for span in spans.size():
		_span(sink, spec, side, spans[span], span)

	_towers(sink, spec, side, has_gate)


## Peças de um trecho contínuo do lado (along entre span.x e span.y metros do canto).
static func _span(
	sink: WildsPlaceSink, spec: Spec, side: int, span: Vector2, span_index: int
) -> void:
	var count: int = maxi(ceili((span.y - span.x) / spec.piece_length), 1)
	var step: float = (span.y - span.x) / count
	var along: Vector2 = SIDES[side]["along"]
	var corner: Vector2 = _corner(spec, side)
	var builders: Dictionary = _builders()

	for index in count:
		var center: Vector2 = corner + along * (span.x + step * (index + 0.5))

		if sink.area.grow(step).has_point(center) and spec.is_free_at(center):
			var random: RandomNumberGenerator = sink.random_for(side, span_index * 1000 + index + 1)

			builders[spec.style].call(sink, spec, center, along, step, random)


static func _builders() -> Dictionary:
	return {
		Style.STONE: _stone_piece,
		Style.FENCE: _fence_piece,
		Style.PALISADE: _palisade_piece,
	}


static func _stone_piece(
	sink: WildsPlaceSink,
	spec: Spec,
	center: Vector2,
	along: Vector2,
	length: float,
	random: RandomNumberGenerator
) -> void:
	var roll: float = random.randf()
	var height: float = spec.height
	var sunk: float

	if roll < spec.decay * 0.6:
		return

	if roll < spec.decay:
		height *= BROKEN_SHARE

	sunk = SUNK + sink.drop_along(center, along, length * 0.5)
	sink.put(
		WildsPlaceParts.Part.STONE_BOX,
		center,
		_yaw_along(along),
		Vector3(length + 0.1, height + sunk, spec.thickness),
		-sunk
	)


static func _fence_piece(
	sink: WildsPlaceSink,
	spec: Spec,
	center: Vector2,
	along: Vector2,
	length: float,
	_random: RandomNumberGenerator
) -> void:
	var yaw: float = _yaw_along(along)
	var sunk: float = sink.drop_along(center, along, length * 0.5)
	var size: Vector3 = Vector3(length, spec.height + sunk, spec.thickness)

	sink.put(WildsPlaceParts.Part.WOOD_BOX, center, yaw, size, -sunk)
	sink.put(WildsPlaceParts.Part.COLLIDER, center, yaw, size, -sunk)


static func _palisade_piece(
	sink: WildsPlaceSink,
	spec: Spec,
	center: Vector2,
	along: Vector2,
	length: float,
	random: RandomNumberGenerator
) -> void:
	var count: int = maxi(floori(length / LOG_SPACING), 1)
	var yaw: float = _yaw_along(along)

	if random.randf() < spec.decay:
		return

	for log in count:
		var offset: float = (log + 0.5) * length / count - length * 0.5
		var tall: float = spec.height * random.randf_range(LOG_HEIGHT_SPREAD.x, LOG_HEIGHT_SPREAD.y)

		sink.put(
			WildsPlaceParts.Part.LOG, center + along * offset, 0.0, Vector3(1.0, tall, 1.0), -SUNK
		)

	sink.put(
		WildsPlaceParts.Part.COLLIDER, center, yaw, Vector3(length, COLLIDER_HEIGHT, spec.thickness)
	)


## Torres dos cantos (no começo do lado), as de cada tower_every metros e as do portão.
static func _towers(sink: WildsPlaceSink, spec: Spec, side: int, has_gate: bool) -> void:
	var length: float = spec.rect.size.x
	var along_spots: Array[float] = [0.0]
	var half_gap: float = spec.gate_gap * 0.5
	var out: Vector2 = SIDES[side]["out"]
	var corner_out: Vector2 = (out + SIDES[(side + 3) % SIDES.size()]["out"]).normalized()

	if spec.tower_part < 0:
		return

	if spec.tower_every > 0.0:
		along_spots.append_array(_every(length, spec.tower_every, has_gate, half_gap))

	if has_gate and spec.gate_part < 0:
		along_spots.append_array(
			[length * 0.5 - half_gap - GATE_TOWER_GAP, length * 0.5 + half_gap + GATE_TOWER_GAP]
		)

	for spot in along_spots:
		var point: Vector2 = _corner(spec, side) + SIDES[side]["along"] * spot
		var direction: Vector2 = corner_out if spot == 0.0 else out

		if spec.is_free_at(point):
			_tower(sink, spec, point, direction, side * 1000 + int(spot))

	if has_gate and spec.gate_part >= 0:
		var gate_at: Vector2 = _corner(spec, side) + SIDES[side]["along"] * length * 0.5

		if spec.is_free_at(gate_at):
			sink.put(spec.gate_part, gate_at, WildsPlaceSink.yaw_toward(out))
			_stop_at_gate_towers(sink, gate_at, SIDES[side]["along"])


## O modelo do portão não traz colisão: uma caixa em cada torre dele, e a passagem livre no meio.
static func _stop_at_gate_towers(sink: WildsPlaceSink, gate_at: Vector2, along: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		sink.put(
			WildsPlaceParts.Part.COLLIDER,
			gate_at + along * GATE_TOWER_AT * side,
			_yaw_along(along),
			GATE_TOWER_BOX
		)


static func _every(length: float, spacing: float, has_gate: bool, half_gap: float) -> Array[float]:
	var spots: Array[float] = []
	var count: int = floori(length / spacing)

	for index in range(1, count):
		var spot: float = length * index / count

		if not has_gate or absf(spot - length * 0.5) > half_gap + spacing * 0.4:
			spots.append(spot)

	return spots


static func _tower(
	sink: WildsPlaceSink, spec: Spec, point: Vector2, out: Vector2, salt: int
) -> void:
	var random: RandomNumberGenerator = sink.random_for(salt, 77)

	if random.randf() < spec.decay * 0.5:
		return

	sink.put_tower(spec.tower_part, point, out)


static func _corner(spec: Spec, side: int) -> Vector2:
	return _corner_of(spec.rect, side)


static func _corner_of(rect: Rect2, side: int) -> Vector2:
	var corners: Array[Vector2] = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]

	return corners[side]


## Giro que deixa o eixo X da peça (o comprimento) ao longo de `along`.
static func _yaw_along(along: Vector2) -> float:
	return atan2(-along.y, along.x)
