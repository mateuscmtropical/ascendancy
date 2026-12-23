class_name WildsOutlawLayout
extends WildsPlaceLayout
## O que as plantas dos bandidos (acampamento, WildsCampLayout; forte, WildsFortLayout) têm em
## comum: o chão que cada peça ocupa, as trilhas pisadas até as barracas, a terra gasta com manchas
## de capim, a miudeza do terreiro (lenha, banquinhos, ossos, panos) e os pontos livres onde um
## bando pode nascer sem cair dentro de pedra ou barraca. Os números são do Claude, o dono não
## escolheu.

## Metade da largura e da profundidade que cada peça ocupa no chão.
const HALF_BY_PART: Dictionary[int, Vector2] = {
	WildsOutlawParts.Part.ROCK_LONG: Vector2(9.0, 3.4),
	WildsOutlawParts.Part.ROCK_SHORT: Vector2(5.6, 3.0),
	WildsOutlawParts.Part.ROCK_TOWER: Vector2(4.0, 3.4),
	WildsOutlawParts.Part.ROCK_SLAB: Vector2(4.6, 3.0),
	WildsOutlawParts.Part.PALISADE: Vector2(2.0, 0.4),
	WildsOutlawParts.Part.STAKES: Vector2(1.7, 1.0),
	WildsOutlawParts.Part.RANCHO: Vector2(5.1, 3.4),
	WildsOutlawParts.Part.LODGE: Vector2(5.1, 3.4),
	WildsOutlawParts.Part.WATCH_TOWER: Vector2(2.0, 2.4),
	WildsOutlawParts.Part.TENT_RIDGE: Vector2(2.7, 2.9),
	WildsOutlawParts.Part.TENT_ROUND: Vector2(2.8, 3.0),
	WildsOutlawParts.Part.AWNING: Vector2(3.1, 2.4),
	WildsOutlawParts.Part.WAGON_WRECK: Vector2(3.8, 2.8),
	WildsOutlawParts.Part.LOOT_CART: Vector2(1.4, 2.8),
	WildsOutlawParts.Part.LOOT_PILE: Vector2(2.0, 1.3),
	WildsOutlawParts.Part.SADDLES: Vector2(2.7, 1.4),
	WildsOutlawParts.Part.FIRE: Vector2(2.9, 2.9),
	WildsOutlawParts.Part.MEAT_RACK: Vector2(2.8, 0.7),
	WildsOutlawParts.Part.CAGE: Vector2(1.5, 1.6),
	WildsOutlawParts.Part.WEAPON_RACK: Vector2(1.4, 0.6),
	WildsOutlawParts.Part.FORT_WALL: Vector2(4.0, 1.5),
	WildsOutlawParts.Part.FORT_WALL_LADDER: Vector2(4.0, 1.5),
	WildsOutlawParts.Part.FORT_TOWER: Vector2(3.4, 3.4),
	WildsOutlawParts.Part.FORT_GATEHOUSE: Vector2(7.2, 2.2),
	WildsOutlawParts.Part.FORT_SHED: Vector2(4.8, 2.7),
	WildsOutlawParts.Part.FORT_CORRAL: Vector2(8.2, 5.7),
	WildsOutlawParts.Part.FORT_FORGE: Vector2(5.8, 4.8),
	WildsOutlawParts.Part.FORT_HALL: Vector2(8.0, 6.4),
}
## Miudeza do terreiro, raio livre que cada uma pede e a chance de cada uma (soma 1).
const CLUTTER: Array[Array] = [
	[WildsOutlawParts.Part.WOODPILE, 1.2, 0.24],
	[WildsOutlawParts.Part.STOOLS, 1.3, 0.26],
	[WildsOutlawParts.Part.CLOTH_HEAP, 1.4, 0.2],
	[WildsOutlawParts.Part.BONES, 1.0, 0.14],
	[WildsPlaceParts.Part.BUCKET, 0.4, 0.16],
]
## Folga entre as peças do terreiro; trilha: cheia até x metros do meio, nenhuma a partir de y.
const YARD_GAP: float = 0.9
const TRAIL_HALF: Vector2 = Vector2(0.7, 2.1)
## Manchas de capim na terra gasta: quanto tiram dela, e o tamanho delas (frequência do ruído).
const TUFT_CUT: float = 1.1
const TUFT_FREQUENCY: float = 0.085
## Terra mais gasta que isto: chão de casa, sem relva nem miudeza do mundo.
const BARE_SHARE: float = 0.6
## Maior desnível (m) debaixo de uma peça grande.
const LEVEL_TOLERANCE: float = 0.3
## Ponto livre para um bando: os primeiros SPIRAL pontos de uma espiral de passo SPIRAL_STEP.
const SPIRAL: int = 400
const SPIRAL_STEP: float = 1.3
## Bosque fora do muro: as espécies de copa cheia do mundo, quantas árvores e moitas em cada um e
## até onde elas se espalham.
const GROVE: Array[int] = [
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.BROADLEAF_WIDE,
]
const GROVE_TREES: Vector2i = Vector2i(3, 5)
const GROVE_BUSHES: int = 5
const GROVE_REACH: float = 9.0
## Metros que as árvores deixam livres de cada lado da estrada. A distância à estrada só é medida
## até WildsRoadMap.REACH: um valor daí para cima não deixaria nascer árvore nenhuma.
const GROVE_ROAD: float = 3.5

var _tufts: FastNoiseLite = FastNoiseLite.new()
## Trilhas pisadas: de (x, y) até (z, w).
var _trails: Array[Vector4] = []
## O chão das barracas, galpões e casas: ali também não nasce relva.
var _floors: Array[WildsPlaceLot] = []


func floors() -> Array[WildsPlaceLot]:
	return _floors


## A relva em volta é a do campo, sem aparar.
func lawn() -> Rect2:
	return Rect2()


func is_house_ground(spot: Vector2) -> bool:
	if earth_share(spot) > BARE_SHARE:
		return true

	return _floors.any(func(lot: WildsPlaceLot) -> bool: return lot.distance_to(spot) == 0.0)


## O ponto mais perto de `spot` com `radius` metros livres de toda peça (o próprio, se já tem).
func free_spot(spot: Vector2, radius: float) -> Vector2:
	for index in SPIRAL:
		var tried: Vector2 = spot + Vector2.from_angle(index * 2.4) * SPIRAL_STEP * sqrt(index)

		if house_distance(tried) >= radius and not _is_taken(tried, radius * 0.5):
			return tried

	return spot


## Quanto as trilhas pisam o ponto; `edge` desloca a beira para ela não sair reta.
func _trail_share(spot: Vector2, edge: float) -> float:
	var share: float = 0.0

	for trail in _trails:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(
			spot, Vector2(trail.x, trail.y), Vector2(trail.z, trail.w)
		)

		share = maxf(
			share, 1.0 - smoothstep(TRAIL_HALF.x, TRAIL_HALF.y, spot.distance_to(nearest) + edge)
		)

	return share


func _tuft_cut(spot: Vector2) -> float:
	return TUFT_CUT * smoothstep(0.12, 0.4, _tufts.get_noise_2dv(spot))


## Põe a peça no terreno se couber, com o chão dela e a trilha de `from` até a frente.
func _try_lot(part: int, spot: Vector2, facing: Vector2, from: Vector2) -> bool:
	var lot: WildsPlaceLot = WildsPlaceLot.new(spot, facing, HALF_BY_PART[part])

	if not _has_room(lot):
		return false

	_put_lot(part, spot, facing)
	_floors.append(lot)
	_trails.append(
		Vector4(from.x, from.y, spot.x + facing.x * lot.half.y, spot.y + facing.y * lot.half.y)
	)

	return true


func _has_room(lot: WildsPlaceLot) -> bool:
	var grown: WildsPlaceLot = lot.grown(YARD_GAP)

	for point in lot.outline():
		if street_distance(point) < STREET_MARGIN or not _is_level(lot.center, point):
			return false

	return not houses.any(grown.overlaps)


func _is_level(spot: Vector2, point: Vector2) -> bool:
	return absf(_height(spot) - _height(point)) < LEVEL_TOLERANCE


## O chão do ponto com a vala e o morro da planta.
func _height(spot: Vector2) -> float:
	return place.floor_at(spot.x, spot.y) + relief(spot)


## Miudeza na beira de cada chão (barraca, galpão) e solta pela terra gasta: até `loose` tentativas
## soltas, em pontos que `spot_of` sorteia.
func _scatter_clutter(loose: int, spot_of: Callable) -> void:
	for index in _floors.size() * 2:
		@warning_ignore("integer_division")
		var lot: WildsPlaceLot = _floors[index / 2]
		var corner: float = -1.0 if index % 2 == 0 else 1.0

		_put_clutter(
			(
				lot.center
				+ lot.facing * (lot.half.y + random.randf_range(0.8, 2.2))
				+ lot.facing.orthogonal() * corner * lot.half.x * random.randf_range(0.6, 1.1)
			)
		)

	for _try in loose:
		_put_clutter(spot_of.call())


func _put_clutter(spot: Vector2) -> void:
	var pick: float = random.randf()

	for entry: Array in CLUTTER:
		pick -= entry[2]

		if pick <= 0.0:
			if is_free(spot, entry[1]) and _is_level(spot, spot + Vector2.ONE * entry[1]):
				put_free(entry[0], spot, random.randf() * TAU, entry[1])

			return


## Há morro do lado do ponto: só ali se põe pedra.
func is_hillside(spot: Vector2) -> bool:
	return place.is_hill_toward(spot - place.center)


## Um bosque em volta de `middle`: árvores do mundo com um pinheiro alto entre elas, e moitas no pé
## e em volta delas.
func _plant_grove(middle: Vector2) -> void:
	for index in random.randi_range(GROVE_TREES.x, GROVE_TREES.y):
		var spot: Vector2 = _grove_spot(middle)

		if street_distance(spot) < GROVE_ROAD:
			continue

		if index == 0:
			put_free(
				WildsPlaceParts.Part.UMBRELLA_PINE,
				spot,
				random.randf() * TAU,
				1.6,
				Vector3.ONE * random.randf_range(0.85, 1.2)
			)
		else:
			plant_free(
				WildsVillageDressing.kind_at(middle, GROVE),
				spot,
				random.randf_range(0.8, 1.15),
				1.6
			)

	for index in GROVE_BUSHES:
		plant_free(
			WildsFlora.Kind.FLOWER_BUSH if index == 0 else WildsFlora.Kind.BUSH,
			_grove_spot(middle),
			random.randf_range(0.8, 1.5),
			0.9
		)


func _grove_spot(middle: Vector2) -> Vector2:
	return middle + Vector2.from_angle(random.randf() * TAU) * GROVE_REACH * sqrt(random.randf())


## Peça que ocupa chão: entra na lista dos terrenos tomados.
func _put_lot(
	part: int, spot: Vector2, facing: Vector2, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	houses.append(WildsPlaceLot.new(spot, facing, HALF_BY_PART[part]))
	house_parts.append(part)
	_put(part, spot, facing, scale, lift)


## Na rampa entre dois patamares a peça afunda até a ponta mais baixa dela encostar no chão.
func _put(
	part: int, spot: Vector2, facing: Vector2, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	var reach: Vector2 = facing.orthogonal() * HALF_BY_PART.get(part, Vector2.ONE).x
	var ends: Array[Vector2] = [spot + reach, spot - reach]
	var lowest: float = ends.reduce(
		func(low: float, end: Vector2) -> float: return minf(low, place.floor_at(end.x, end.y)), INF
	)

	put(
		part,
		spot,
		WildsPlaceSink.yaw_toward(facing),
		scale,
		lift + minf(lowest - place.floor_at(spot.x, spot.y), 0.0)
	)
