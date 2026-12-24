class_name LongArches
extends RefCounted
## A linha dos Arcos Longos, o aqueduto seco que sai de Glasshaven: do primeiro pilar de pé depois
## da quebra, por cima da garganta do rio, até a boca da nascente na serra ao sul. Só o traçado e as
## medidas; as peças são de tools_src/haven_arches.py e quem as põe na cena é o ArchesView. O
## traçado é do Claude (docs/review/andar1_completo.md, §6.7); o dono não escolheu os números.

## Do meio de um pilar ao do próximo.
const BAY: float = 11.0
## O fundo do canal acima do chão do portão da cidade.
const CHANNEL: float = 19.5
## Metros da linha antes do primeiro pilar: com eles nenhum cai no meio da Watch Road.
const START: float = 5.0
## Os pontos por onde a linha passa (x, z do mundo).
const POINTS: Array[Vector2] = [
	Vector2(3713.7, -3246.7),
	Vector2(3840.0, -3060.0),
	Vector2(3853.0, -2900.0),
	Vector2(3893.0, -2700.0),
	Vector2(3900.0, -2500.0),
	Vector2(3901.4, -2362.0),
]
## Quanto de cada lado da curva a direção do ponto manda (parte do trecho).
const BEND: float = 0.33
## Meia largura do pé dos pilares.
const HALF_WIDTH: float = 2.0
## Na nascente o chão chega a esta altura abaixo do canal: ali a linha acaba.
const MOUTH_DROP: float = 0.9

## Prontos quando a classe carrega: as threads do mundo só leem, sem trava.
static var _piers: PackedVector2Array = _trace()
static var _bounds: Rect2 = _bounds_of(_piers)


## O meio de cada pilar da linha inteira, na ordem, de BAY em BAY.
static func piers() -> PackedVector2Array:
	return _piers


## Os pilares até a nascente: o último é o primeiro em que o chão (ground_at: (x, z) -> altura)
## encosta no canal, que fica em channel.
static func standing(ground_at: Callable, channel: float) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()

	for pier in piers():
		found.append(pier)

		if ground_at.call(pier.x, pier.y) > channel - MOUTH_DROP:
			break

	return found


## O ponto está debaixo dos arcos, ou a menos de margin metros da beira deles: ali não nasce planta
## alta.
static func is_under(x: float, z: float, margin: float = 0.0) -> bool:
	var reach: float = HALF_WIDTH + margin
	var point: Vector2 = Vector2(x, z)

	if not _bounds.grow(reach).has_point(point):
		return false

	for index in _piers.size() - 1:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(
			point, _piers[index], _piers[index + 1]
		)

		if near.distance_to(point) < reach:
			return true

	return false


static func _bounds_of(line: PackedVector2Array) -> Rect2:
	var bounds: Rect2 = Rect2(line[0], Vector2.ZERO)

	for pier in line:
		bounds = bounds.expand(pier)

	return bounds


static func _trace() -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	var found: PackedVector2Array = PackedVector2Array()

	curve.bake_interval = 1.0

	for index in POINTS.size():
		var before: Vector2 = POINTS[maxi(index - 1, 0)]
		var after: Vector2 = POINTS[mini(index + 1, POINTS.size() - 1)]
		var way: Vector2 = (after - before).normalized()
		var to_before: float = POINTS[index].distance_to(before) * BEND
		var to_after: float = POINTS[index].distance_to(after) * BEND

		curve.add_point(POINTS[index], -way * to_before, way * to_after)

	for index in floori((curve.get_baked_length() - START) / BAY) + 1:
		found.append(curve.sample_baked(START + index * BAY, true))

	return found
