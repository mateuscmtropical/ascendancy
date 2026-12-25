class_name TownOutskirts
extends RefCounted
## O que há do lado de fora do muro da vila inicial: um caminho batido que dá a volta nela, saindo
## dos portões, casas soltas com quintal, hortas junto ao muro, trigo, pomares e árvores. Sem isso a
## vila, vista do alto, era um quadrado largado no gramado. Desenhado à mão (x para leste, z para
## o sul); as peças e os quintais são os das vilas do andar (WildsPlaceLayout, WildsVillageYards).
## Faz parte da clareira da vila (WildsClearing.outskirts). Traçado e números do Claude.

## Meia largura do caminho em volta.
const PATH_HALF: float = 1.15
const SOUTH_PATH: PackedVector2Array = [
	Vector2(-128.0, -54.0),
	Vector2(-135.0, -30.0),
	Vector2(-128.0, 6.0),
	Vector2(-133.0, 52.0),
	Vector2(-121.0, 96.0),
	Vector2(-88.0, 115.0),
	Vector2(-42.0, 111.0),
	Vector2(8.0, 118.0),
	Vector2(56.0, 111.0),
	Vector2(104.0, 114.0),
	Vector2(146.0, 88.0),
	Vector2(168.0, 56.0),
	Vector2(173.0, 28.0),
]
const NORTH_PATH: PackedVector2Array = [
	Vector2(-130.0, -56.0),
	Vector2(-134.0, -86.0),
	Vector2(-112.0, -117.0),
	Vector2(-62.0, -125.0),
	Vector2(-10.0, -117.0),
	Vector2(44.0, -126.0),
	Vector2(94.0, -118.0),
	Vector2(128.0, -94.0),
	Vector2(143.0, -62.0),
]
## Casas: [modelo, meio da fachada, para onde ela olha].
const HOUSES: Array[Array] = [
	[WildsPlaceParts.Part.HOUSE_TUDOR, Vector2(-64.0, 119.0), Vector2(0.12, -1.0)],
	[WildsPlaceParts.Part.HOUSE_PEDRA, Vector2(-31.0, 118.5), Vector2(-0.1, -1.0)],
	[WildsPlaceParts.Part.HOUSE_TERREA, Vector2(20.0, 122.5), Vector2(0.15, -1.0)],
	[WildsPlaceParts.Part.HOUSE_CHALE, Vector2(74.0, 117.5), Vector2(-0.05, -1.0)],
	[WildsPlaceParts.Part.HOUSE_TERREA_B, Vector2(112.0, 118.0), Vector2(-0.5, -1.0)],
	[WildsPlaceParts.Part.HOUSE_PEDRA_B, Vector2(-138.0, -12.0), Vector2(1.0, -0.2)],
	[WildsPlaceParts.Part.HOUSE_CHALE, Vector2(-136.5, 26.0), Vector2(1.0, 0.1)],
	[WildsPlaceParts.Part.HOUSE_TERREA, Vector2(-138.0, 68.0), Vector2(1.0, 0.25)],
	[WildsPlaceParts.Part.HOUSE_TUDOR, Vector2(-158.0, -62.0), Vector2(-0.1, 1.0)],
	[WildsPlaceParts.Part.HOUSE_TERREA_B, Vector2(-184.0, -38.0), Vector2(0.05, -1.0)],
	[WildsPlaceParts.Part.HOUSE_PEDRA, Vector2(-88.0, -128.0), Vector2(0.15, 1.0)],
	[WildsPlaceParts.Part.HOUSE_CHALE, Vector2(-30.0, -127.5), Vector2(-0.12, 1.0)],
	[WildsPlaceParts.Part.HOUSE_TERREA, Vector2(24.0, -130.0), Vector2(0.1, 1.0)],
	[WildsPlaceParts.Part.HOUSE_PEDRA_B, Vector2(72.0, -129.0), Vector2(-0.15, 1.0)],
]
## Terra lavrada: [o que se planta, meio, para onde dá a frente, metade da largura e do fundo].
const FIELDS: Array[Array] = [
	[WildsPlaceParts.Part.CROP_ROW, Vector2(-66.0, 100.5), Vector2(0.0, 1.0), Vector2(15.0, 5.0)],
	[WildsPlaceParts.Part.CROP_ROW, Vector2(-18.0, 101.5), Vector2(0.0, 1.0), Vector2(12.0, 5.0)],
	[WildsPlaceParts.Part.WHEAT, Vector2(36.0, 101.0), Vector2(0.0, 1.0), Vector2(17.0, 5.0)],
	[WildsPlaceParts.Part.CROP_ROW, Vector2(-117.0, 20.0), Vector2(-1.0, 0.0), Vector2(14.0, 5.0)],
	[WildsPlaceParts.Part.WHEAT, Vector2(-172.0, 14.0), Vector2(1.0, 0.0), Vector2(24.0, 14.0)],
	[WildsPlaceParts.Part.WHEAT, Vector2(-22.0, 158.0), Vector2(0.1, -1.0), Vector2(26.0, 14.0)],
	[WildsPlaceParts.Part.CROP_ROW, Vector2(-36.0, -109.5), Vector2(0.0, -1.0), Vector2(16.0, 4.5)],
	[WildsPlaceParts.Part.CROP_ROW, Vector2(66.0, -110.5), Vector2(0.0, -1.0), Vector2(14.0, 5.0)],
	[WildsPlaceParts.Part.WHEAT, Vector2(-4.0, -164.0), Vector2(0.0, 1.0), Vector2(28.0, 13.0)],
]
## Pomares: [meio, árvores ao longo de x, árvores ao longo de z].
const ORCHARDS: Array[Array] = [
	[Vector2(-104.0, 136.0), 4, 3],
	[Vector2(50.0, 146.0), 4, 2],
	[Vector2(118.0, -124.0), 4, 3],
	[Vector2(-172.0, -92.0), 4, 3],
]
const ORCHARD_STEP: float = 6.5
const FRUIT: Array[WildsFlora.Kind] = [WildsFlora.Kind.APPLE_TREE, WildsFlora.Kind.ORANGE_TREE]
## Árvores perto do muro e das casas, que quebram a linha reta dele: x, z e tamanho.
const TREES: Array[Vector3] = [
	Vector3(-112.0, -28.0, 1.15),
	Vector3(-114.0, 50.0, 1.3),
	Vector3(-111.0, 78.0, 1.0),
	Vector3(-108.0, 99.0, 1.35),
	Vector3(-93.0, 101.0, 0.9),
	Vector3(-41.0, 98.0, 1.2),
	Vector3(3.0, 100.0, 1.3),
	Vector3(11.0, 107.0, 0.9),
	Vector3(64.0, 101.0, 1.25),
	Vector3(82.0, 98.0, 1.0),
	Vector3(97.0, 103.0, 1.4),
	Vector3(125.0, 78.0, 1.2),
	Vector3(138.0, 64.0, 1.0),
	Vector3(-114.0, -92.0, 1.3),
	Vector3(-98.0, -107.0, 1.0),
	Vector3(-68.0, -108.0, 1.35),
	Vector3(-6.0, -106.0, 1.2),
	Vector3(10.0, -109.0, 0.95),
	Vector3(38.0, -108.0, 1.3),
	Vector3(92.0, -106.0, 1.1),
	Vector3(112.0, -88.0, 1.35),
	Vector3(-150.0, -36.0, 1.1),
	Vector3(-148.0, 46.0, 1.35),
	Vector3(-46.0, 136.0, 1.2),
	Vector3(4.0, 134.0, 1.4),
	Vector3(94.0, 132.0, 1.2),
	Vector3(-60.0, -142.0, 1.3),
	Vector3(48.0, -146.0, 1.2),
]
## Mais árvores ao acaso, em tufos, nesta faixa de metros fora da vila.
const COPSE_TRIES: int = 420
const COPSE_BAND: Vector2 = Vector2(9.0, 58.0)
const TREE_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.OLD_TREE_WIDE,
	WildsFlora.Kind.BROADLEAF_WIDE,
	WildsFlora.Kind.BLOOM_TREE,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.TIER_TREE_WIDE,
	WildsFlora.Kind.TIER_TREE_BENT,
]
## Peças soltas: [peça, ponto, giro].
const THINGS: Array[Array] = [
	[WildsPlaceParts.Part.WELL, Vector2(-14.0, 122.5), 0.0],
	[WildsPlaceParts.Part.WELL, Vector2(-143.0, 8.0), 0.6],
	[WildsPlaceParts.Part.HAYSTACK, Vector2(9.0, 150.0), 0.4],
	[WildsPlaceParts.Part.HAYSTACK, Vector2(13.0, 156.0), 1.9],
	[WildsPlaceParts.Part.HAYSTACK, Vector2(-154.0, 42.0), 0.9],
	[WildsPlaceParts.Part.HAYSTACK, Vector2(30.0, -158.0), 0.2],
	[WildsPlaceParts.Part.HAYSTACK, Vector2(34.0, -164.0), 2.2],
	[WildsPlaceParts.Part.WOODPILE, Vector2(-128.0, 90.0), 0.8],
	[WildsPlaceParts.Part.STALL_CART, Vector2(-122.0, -45.0), 1.9],
	[WildsPlaceParts.Part.SIGNPOST, Vector2(-133.0, -49.0), 0.0],
	[WildsPlaceParts.Part.BENCH, Vector2(-84.0, 109.0), 0.0],
]
## Em volta da casa o chão é plano até x metros da parede e volta ao relevo em y.
const LEVEL: Vector2 = Vector2(0.8, 10.0)
## Metade do lado do quadrado que cobre tudo.
const REACH: float = 220.0
## Além da plantação, da casa e do quintal, nada nasce até estes metros.
const FIELD_MARGIN: float = 0.6
## A cor da lavoura some na relva em FIELD_EDGE metros, além de uma beira que avança até FIELD_STRAY
## aqui e ali: do alto não é um retângulo. Alfa: quanto a relva de verdade some ali.
const FIELD_EDGE: float = 2.8
const FIELD_STRAY: float = 3.6
## Faixas de espiga mais madura dentro dela: quanto a cor clareia e a largura (m).
const RIPE_BAND: float = 0.12
const RIPE_WIDTH: float = 11.0
const FIELD_COLORS: Dictionary[int, Color] = {
	WildsPlaceParts.Part.WHEAT: Color(0.88, 0.75, 0.36, 0.35),
	WildsPlaceParts.Part.CROP_ROW: Color(0.47, 0.47, 0.22, 0.6),
}

var layout: WildsPlaceLayout
var fields: Array[WildsPlaceLot] = []

## O que cada lavoura planta, na ordem de `fields`.
var _planted: Array[int] = []
## Casas, quintais e lavouras, para ninguém nascer em cima.
var _kept: Array[WildsPlaceLot] = []


## road_map: as estradas da vila já com os caminhos daqui (add_paths).
func _init(road_map: WildsRoadMap) -> void:
	var place: WildsPlace = WildsPlace.new()

	place.kind = WildsPlace.Kind.VILLAGE
	place.name = "Town outskirts"
	place.core_half = REACH
	layout = WildsPlaceLayout.new(place, Vector2.DOWN)
	layout.street_map = road_map

	_sow_fields()

	for house in HOUSES:
		layout.put_house(house[0], house[1], (house[2] as Vector2).normalized(), 1.0)

	WildsVillageYards.dress(layout)

	for thing in THINGS:
		layout.put_free(thing[0], thing[1], thing[2], 1.0)

	_plant_trees()
	_kept.assign(layout.houses + layout.yards)
	_plant_copses()


## Os caminhos em volta da vila: abrem como terra batida, sem as lajes da boca das avenidas.
static func add_paths(roads: WildsRoads) -> void:
	roads.add_footpath(SOUTH_PATH, PATH_HALF)
	roads.add_footpath(NORTH_PATH, PATH_HALF)


## Põe no pedaço o que cai nele.
func fill(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var sink: WildsPlaceSink

	if not is_near(chunk.area()):
		return

	sink = WildsPlaceSink.new(layout.place, chunk, terrain)
	layout.pieces.map(sink.put_planned)
	layout.plants.map(sink.plant)


func is_near(area: Rect2) -> bool:
	return layout.place.core().intersects(area)


## Ali não nasce árvore, moita nem pedra do mundo.
func is_kept(x: float, z: float, margin: float) -> bool:
	var spot: Vector2 = Vector2(x, z)

	if not layout.place.core().has_point(spot):
		return false

	return _kept.any(
		func(lot: WildsPlaceLot) -> bool: return lot.distance_to(spot) < FIELD_MARGIN + margin
	)


## Quanto o chão é terra batida: o pé das casas.
func earth_share(x: float, z: float) -> float:
	var spot: Vector2 = Vector2(x, z)

	return layout.earth_share(spot) if layout.place.core().has_point(spot) else 0.0


## A cor do chão com as lavouras: de longe, sem as plantas, é ela que se vê.
func painted(x: float, z: float, color: Color) -> Color:
	var spot: Vector2 = Vector2(x, z)

	if not layout.place.core().has_point(spot):
		return color

	for index in fields.size():
		var away: float = fields[index].distance_to(spot) - FIELD_STRAY * _unevenness(spot)

		if away < FIELD_EDGE:
			var share: float = 1.0 - smoothstep(0.0, FIELD_EDGE, away)
			var ripe: float = sin((x * 0.8 + z * 0.6) * TAU / RIPE_WIDTH + 2.0 * _unevenness(spot))
			var crop: Color = FIELD_COLORS[_planted[index]]

			return color.lerp(crop.lightened(RIPE_BAND * (0.5 + 0.5 * ripe)), share)

	return color


## 0 a 1, em ondas largas que não se repetem à vista.
static func _unevenness(spot: Vector2) -> float:
	return 0.5 + 0.25 * (sin(spot.x * 0.31 + spot.y * 0.13) + sin(spot.y * 0.37 - spot.x * 0.09))


func is_house_ground(x: float, z: float) -> bool:
	return layout.place.core().has_point(Vector2(x, z)) and layout.is_house_ground(Vector2(x, z))


## A altura do chão debaixo do meio de cada casa, medida uma vez por mundo.
func measure_levels(ground_at: Callable) -> PackedFloat32Array:
	var levels: PackedFloat32Array = PackedFloat32Array()

	for lot in layout.houses:
		levels.append(ground_at.call(lot.center.x, lot.center.y))

	return levels


## ground aplainado em volta das casas.
func levelled(x: float, z: float, ground: float, levels: PackedFloat32Array) -> float:
	var spot: Vector2 = Vector2(x, z)

	if not layout.place.core().has_point(spot):
		return ground

	for index in levels.size():
		var away: float = layout.houses[index].distance_to(spot)

		if away < LEVEL.y:
			ground = lerpf(levels[index], ground, smoothstep(LEVEL.x, LEVEL.y, away))

	return ground


func _sow_fields() -> void:
	for entry in FIELDS:
		var field: WildsPlaceLot = WildsPlaceLot.new(
			entry[1], (entry[2] as Vector2).normalized(), entry[3]
		)

		if not layout.fits(field, 0.0):
			continue

		fields.append(field)
		_planted.append(entry[0])
		layout.yards.append(field)
		WildsVillageYards.plough(layout, field, entry[0])
		layout.put_free(WildsPlaceParts.Part.SCARECROW, field.at(0.0, field.half.y), 0.0, 0.1)

		if entry[0] == WildsPlaceParts.Part.CROP_ROW:
			WildsVillageYards.fence_around(layout, field)


func _plant_trees() -> void:
	for index in TREES.size():
		var tree: Vector3 = TREES[index]

		layout.plant_free(
			TREE_KINDS[index % TREE_KINDS.size()], Vector2(tree.x, tree.y), tree.z, 1.6
		)

	for orchard in ORCHARDS:
		for across: int in orchard[1]:
			for down: int in orchard[2]:
				var away: Vector2 = Vector2(across, down) - Vector2(orchard[1], orchard[2]) * 0.5
				var spot: Vector2 = orchard[0] + (away + Vector2.ONE * 0.5) * ORCHARD_STEP

				layout.plant_free(FRUIT[down % 2], spot, 1.0, 1.4)


## Tufos de árvores em volta de tudo: onde a onda larga é alta nasce muita, nas outras partes nada.
func _plant_copses() -> void:
	var walls: Rect2 = WildsClearing.HUB_CITY_FOOTPRINT.merge(WildsClearing.HUB_FARM_FOOTPRINT)
	var band: Rect2 = walls.grow(COPSE_BAND.y)

	for _try in COPSE_TRIES:
		var spot: Vector2 = Vector2(
			layout.random.randf_range(band.position.x, band.end.x),
			layout.random.randf_range(band.position.y, band.end.y)
		)
		var size: float = layout.random.randf_range(0.85, 1.4)
		var kind: int = layout.random.randi() % TREE_KINDS.size()

		if walls.grow(COPSE_BAND.x).has_point(spot) or is_kept(spot.x, spot.y, 1.5):
			continue

		if sin(spot.x * 0.061 + 1.0) + cos(spot.y * 0.057 + spot.x * 0.02) > 0.1:
			layout.plant_free(TREE_KINDS[kind], spot, size, 2.6)
