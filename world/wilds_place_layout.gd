class_name WildsPlaceLayout
extends RefCounted
## A planta de um lugar do plano (vila; cidade no próximo passo): as ruas, os terrenos já tomados e
## a lista do que vai em cada ponto. Quem planeja (WildsVillagePlan) pergunta se cabe antes de pôr;
## quem monta o pedaço só copia o que cai nele. Planeja-se uma vez, depois só se lê.

## Folga da casa até a beira da rua, e da peça solta até casa.
const STREET_MARGIN: float = 0.5
const PIECE_MARGIN: float = 0.25
## Terra batida em volta da casa: cheia até x metros da parede, nenhuma a partir de y.
const APRON: Vector2 = Vector2(0.4, 1.8)

var place: WildsPlace
var streets: WildsPlaceStreets = WildsPlaceStreets.new()
## As ruas na grade que o shader do chão e a relva leem (settle_streets).
var street_map: WildsRoadMap
var houses: Array[WildsPlaceLot] = []
## O modelo de cada casa de `houses`, na mesma ordem.
var house_parts: Array[int] = []
var yards: Array[WildsPlaceLot] = []
var random: RandomNumberGenerator = RandomNumberGenerator.new()
## Peças: [WildsPlaceParts.Part, ponto, giro, escala, acima do chão].
var pieces: Array[Array] = []
## Plantas: [WildsFlora.Kind, ponto, tamanho].
var plants: Array[Array] = []

## Pontos já tomados por peça solta: x, z e raio.
var _taken: PackedVector3Array = PackedVector3Array()
var _gate: Vector2
var _side: Vector2


## gate: direção do portão principal.
func _init(of_place: WildsPlace, gate: Vector2) -> void:
	place = of_place
	_gate = gate
	# Cada lugar do mesmo tipo é espelhado ou não: duas vilas não saem iguais.
	_side = gate.orthogonal() * (1.0 if place.id % 2 == 0 else -1.0)
	random.seed = hash(Vector2i(place.center.round()))


## Ponto do mundo a `out` metros do centro para fora do portão principal e `across` de lado.
func at(out: float, across: float) -> Vector2:
	return place.center + way(out, across)


func way(out: float, across: float) -> Vector2:
	return _gate * out + _side * across


## Mede as ruas postas em `streets`: dali em diante a planta sabe onde elas passam.
func settle_streets() -> void:
	street_map = WildsRoadMap.measure(streets)


## Metros do ponto à beira da rua mais perto (negativo em cima dela; WildsRoadMap.REACH longe).
func street_distance(spot: Vector2) -> float:
	return street_map.spot_at(spot.x, spot.y).x


## Onde a relva é gramado aparado (vazio: a do campo).
func lawn() -> Rect2:
	return place.core()


## Metros que a planta cava (negativo) ou ergue no chão achatado do miolo: vala, morro.
func relief(_spot: Vector2) -> float:
	return 0.0


## Quanto o chão é terra batida: só o rodapé das casas.
func earth_share(spot: Vector2) -> float:
	return 1.0 - smoothstep(APRON.x, APRON.y, house_distance(spot))


## Casa ou o pé da parede dela: não nasce relva nem miudeza.
func is_house_ground(spot: Vector2) -> bool:
	return house_distance(spot) < APRON.x


## Nenhuma relva nasce em lugar nenhum do retângulo.
func is_solid_area(_area: Rect2) -> bool:
	return false


## O terreno não pisa em rua, muro, casa nem quintal já postos.
func fits(lot: WildsPlaceLot, gap: float) -> bool:
	var grown: WildsPlaceLot = lot.grown(gap)
	var inside: Rect2 = place.core().grow(-WildsVillagePlan.WALL_INSET - 1.0)

	for point in lot.outline():
		if not inside.has_point(point) or street_distance(point) < STREET_MARGIN:
			return false

	return not (houses + yards).any(grown.overlaps)


## Põe a casa com o meio da fachada em `front`, virada para `facing`, se couber.
func put_house(part: int, front: Vector2, facing: Vector2, gap: float) -> bool:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var lot: WildsPlaceLot = WildsPlaceLot.new(
		front - facing * size.z * 0.5, facing, Vector2(size.x, size.z) * 0.5
	)

	if not fits(lot, gap):
		return false

	houses.append(lot)
	house_parts.append(part)
	put(part, front, WildsPlaceSink.yaw_toward(facing))

	return true


func put(
	part: int, spot: Vector2, yaw: float, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	pieces.append([part, spot, yaw, scale, lift])


## Peça solta, só se houver `radius` metros livres de casa, rua e outra peça.
func put_free(
	part: int, spot: Vector2, yaw: float, radius: float, scale: Vector3 = Vector3.ONE
) -> bool:
	if not is_free(spot, radius):
		return false

	_taken.append(Vector3(spot.x, spot.y, radius))
	put(part, spot, yaw, scale)

	return true


## Como put_free, para o que fica em cima da calçada (ou na soleira, fora dela).
func put_on_street(part: int, spot: Vector2, yaw: float, radius: float) -> void:
	if house_distance(spot) >= radius and not _is_taken(spot, radius):
		var away: float = street_distance(spot)
		var is_up: bool = away < 0.0 and away > -WildsPlaceSidewalk.WIDTH

		_taken.append(Vector3(spot.x, spot.y, radius))
		put(part, spot, yaw, Vector3.ONE, WildsPlaceSidewalk.HEIGHT if is_up else 0.0)


## Planta com `radius` metros livres em volta do pé.
func plant_free(kind: WildsFlora.Kind, spot: Vector2, size: float, radius: float) -> bool:
	if not is_free(spot, radius):
		return false

	_taken.append(Vector3(spot.x, spot.y, radius))
	plants.append([kind, spot, size])

	return true


func take(spot: Vector2, radius: float) -> void:
	_taken.append(Vector3(spot.x, spot.y, radius))


func is_free(spot: Vector2, radius: float) -> bool:
	if street_distance(spot) < radius or house_distance(spot) < radius + PIECE_MARGIN:
		return false

	return not _is_taken(spot, radius)


func _is_taken(spot: Vector2, radius: float) -> bool:
	for taken in _taken:
		if Vector2(taken.x, taken.y).distance_to(spot) < taken.z + radius:
			return true

	return false


## Do ponto à casa mais perto (INF sem casa).
func house_distance(spot: Vector2) -> float:
	var nearest: float = INF

	for lot in houses:
		nearest = minf(nearest, lot.distance_to(spot))

	return nearest
