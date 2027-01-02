class_name WildsTerrain
extends RefCounted
## Relevo do mundo gerado fora da cidade: uma função pura de (x, z) e da semente. Tudo o mais
## (pedaços, rios, plantas, bichos) é uma vista dela, por isso pedaços vizinhos casam na emenda.
##
## Altura = relevo liso (continente + maciço das montanhas; é o que os rios descem) + detalhe
## (morrinhos e cristas), e por fim o canal dos rios e a bacia dos lagos (WildsRivers), que tiram o
## detalhe em volta de si e só rebaixam o terreno. Bioma vem de umidade, temperatura e montanha.

enum Biome { MEADOW, FOREST, HIGHLAND }

const CONTINENT_FREQUENCY: float = 1.0 / 1400.0
const CONTINENT_HEIGHT: float = 34.0
const CONTINENT_LIFT: float = 16.0
const HILL_FREQUENCY: float = 1.0 / 190.0
## Altura dos morrinhos em volta dos lugares (x) e no campo aberto (y): WildsSwell.
const HILL_HEIGHT: Vector2 = Vector2(8.0, 16.0)
const HILLINESS_FREQUENCY: float = 1.0 / 700.0
## Parte dos morrinhos que sobra onde o terreno é mais plano, nos mesmos dois casos.
const FLAT_HILL_SHARE: Vector2 = Vector2(0.25, 0.45)
const MOUNTAIN_MASK_FREQUENCY: float = 1.0 / 1900.0
## Faixa do ruído da máscara em que a planície vira montanha.
const MOUNTAIN_MASK_RANGE: Vector2 = Vector2(0.12, 0.5)
const MOUNTAIN_BASE_HEIGHT: float = 80.0
const MOUNTAIN_RIDGE_FREQUENCY: float = 1.0 / 420.0
const MOUNTAIN_RIDGE_HEIGHT: float = 110.0
## Crista abaixo disto (0 a 1) vira vale entre os picos em vez de pico.
const RIDGE_VALLEY_SHARE: float = 0.35
## Arredonda a crista (sem isto a dobra do ruído vira um serrilhado na malha de 2 m).
const RIDGE_ROUNDING: float = 0.004
const CLIMATE_FREQUENCY: float = 1.0 / 900.0
## Faixa da umidade em que o campo vira floresta, e da montanha em que vira planalto de pedra.
const FOREST_HUMIDITY_RANGE: Vector2 = Vector2(-0.02, 0.14)
## Capões: tufos de mato no meio do campo, a partir de que valor do ruído e quanto de floresta têm
## no meio (abaixo de 0,5 o lugar continua campo).
const COPSE_FREQUENCY: float = 1.0 / 95.0
const COPSE_RANGE: Vector2 = Vector2(0.33, 0.52)
const COPSE_SHARE: float = 0.48
const HIGHLAND_MOUNTAIN_RANGE: Vector2 = Vector2(0.3, 0.5)
const NORMAL_PROBE: float = 1.0
## O andar é limitado (pedido do dono): de -WORLD_HALF_SIZE a WORLD_HALF_SIZE metros nos dois eixos
## (10 km, world/floors/floor1_layout.json). Na faixa EDGE_BAND antes da borda o chão vira montanha
## inteira e ainda sobe EDGE_LIFT: a cordilheira em volta do mundo, que ninguém atravessa
## (PlayerController ainda segura o corpo dentro de WORLD_HALF_SIZE - EDGE_KEEP_OUT).
const WORLD_HALF_SIZE: float = 5000.0
## Estreita (450 m) para a cidade grande e o forte do leste, no canto do desenho, caberem.
const EDGE_BAND: Vector2 = Vector2(450.0, 120.0)
const EDGE_LIFT: float = 160.0
const EDGE_KEEP_OUT: float = 250.0
## A água por cima da estrada onde ela cruza o rio, e metros da borda em que o vau acaba.
const FORD_DEPTH: float = 0.3
const FORD_SHOULDER: Vector2 = Vector2(0.5, 6.0)
## Onde a estrada corre na encosta de um rio, bem acima dele: x, z e raio em metros.
const BANKED: Array[Vector3] = [
	Vector3(3640.0, 4084.0, 84.0),
	Vector3(3745.0, 4106.0, 60.0),
	Vector3(-1224.0, 2852.0, 26.0),
	Vector3(-1204.0, 2952.0, 42.0),
	Vector3(-1180.0, 3032.0, 70.0),
]
const BANKED_FADE: float = 30.0

var world_seed: int
var floor_index: int
var clearing: WildsClearing
var rivers: WildsRivers
## O lago grande desenhado pelo dono, só no andar 1 (floor_index 0); nulo nos outros.
var great_lake: WildsGreatLake
## Os Arcos Longos, com a garganta e o corte na serra: só no mundo das estradas do andar 1.
var has_arches: bool = false

var _continent: FastNoiseLite
var _hills: FastNoiseLite
var _hilliness: FastNoiseLite
var _mountain_mask: FastNoiseLite
var _mountain_ridges: FastNoiseLite
var _temperature: FastNoiseLite
var _humidity: FastNoiseLite
var _copses: FastNoiseLite
var _crags: WildsCrags
var _swell: WildsSwell
var _ledges: WildsLedges
## Altura do chão debaixo de cada casa de fora do muro da vila (TownOutskirts); vazia até medir.
var _house_levels: PackedFloat32Array = PackedFloat32Array()


func _init(
	seed_of_world: int, floor_of_world: int = 0, world_clearing: WildsClearing = null
) -> void:
	world_seed = seed_of_world
	floor_index = floor_of_world
	clearing = world_clearing
	_continent = _noise(WildsSeed.Layer.CONTINENT, CONTINENT_FREQUENCY, 3)
	_hills = _noise(WildsSeed.Layer.HILLS, HILL_FREQUENCY, 3)
	_hilliness = _noise(WildsSeed.Layer.HILLINESS, HILLINESS_FREQUENCY, 1)
	_mountain_mask = _noise(WildsSeed.Layer.MOUNTAIN_MASK, MOUNTAIN_MASK_FREQUENCY, 2)
	_mountain_ridges = _noise(WildsSeed.Layer.MOUNTAIN_RIDGES, MOUNTAIN_RIDGE_FREQUENCY, 4)
	_temperature = _noise(WildsSeed.Layer.TEMPERATURE, CLIMATE_FREQUENCY, 2)
	_humidity = _noise(WildsSeed.Layer.HUMIDITY, CLIMATE_FREQUENCY, 2)
	_copses = _noise(WildsSeed.Layer.COPSES, COPSE_FREQUENCY, 2)
	_crags = WildsCrags.new(
		WildsSeed.sub_seed(world_seed, floor_index, 0, 0, WildsSeed.Layer.CRAGS)
	)
	_ledges = WildsLedges.new(
		WildsSeed.sub_seed(world_seed, floor_index, 0, 0, WildsSeed.Layer.LEDGES)
	)
	_settle_places()
	rivers = WildsRivers.new(world_seed, floor_index, _raw_smooth_height, clearing)
	has_arches = floor_index == 0 and clearing != null and clearing.trails != null

	if has_arches:
		BossGround.settle()
		ArchesGround.pour(rivers)
		HoldfastGround.pour(rivers)
		rivers.kept_out = HoldfastGround.room()

	if floor_index == 0:
		great_lake = WildsGreatLake.new(_ground_without_lake)
		rivers.great_lake = great_lake

	if clearing != null and clearing.outskirts != null:
		_house_levels = clearing.outskirts.measure_levels(height_at)

	if has_arches:
		AlmosteadGround.settle(height_at)


## Altura final do chão (com rio, lago e clareira aplicados), em metros.
func height_at(x: float, z: float) -> float:
	var point: Vector2 = Vector2(x, z)
	var dry_share: float = rivers.detail_share(point)
	var mountain: float = mountain_share(x, z)
	var open: float = _swell.share_at(x, z)
	var base: float = _smooth_with_mountain(x, z, mountain) + _detail_with_shares(
		x, z, open, mountain
	) * dry_share
	var cliffs: float = _crags.shaped(x, z, base, mountain * dry_share, _trails())
	var open_share: float = open * dry_share

	var ledge: float = _ledges.lift(x, z, base, open_share, mountain, _trails())

	if ledge > 0.0 and has_arches:
		ledge *= FarmBelts.off_share(x, z)

	if ledge > 0.0:
		cliffs += ledge * _crags.away_from_places(x, z)

	var natural: float = _carve_lake(point, cliffs)

	# O rio cava o que o lago deixou; na ilha não corre nenhum.
	if great_lake == null or not great_lake.is_by_the_island(point):
		natural = rivers.carve(point, natural)

	# Aplainada até a beira, a estrada punha a margem abaixo da água: no vale do rio ela passa a vau.
	# _banked_share está entre 0 e 1; no terreno seco a estrada já tem peso inteiro.
	var road_weight: float = maxf(dry_share, _banked_share(point)) if dry_share < 1.0 else dry_share
	var ground: float = _apply_clearing(x, z, natural, road_weight)

	if not _house_levels.is_empty():
		ground = clearing.outskirts.levelled(x, z, ground, _house_levels)

	if dry_share < 1.0:
		ground = _forded(point, ground)

	return _with_places(x, z, ground) if has_arches else ground


## Nessas encostas a estrada é aplainada como longe da água: pela ravina de Anchorfoot a Key Road
## subia dezesseis metros em quarenta, e a trilha do morro andava de lado numa ladeira de 45 graus.
func _banked_share(point: Vector2) -> float:
	if not has_arches:
		return 0.0

	var share: float = 0.0

	for bank in BANKED:
		var away: float = point.distance_to(Vector2(bank.x, bank.y)) - bank.z

		share = maxf(share, 1.0 - smoothstep(0.0, BANKED_FADE, away))

	return share


func _trails() -> WildsTrails:
	return null if clearing == null else clearing.trails


## Altura sem rios nem degraus de falésia: barata, para o relevo distante do horizonte (respeita
## a clareira). As células dele têm 32 m: ali os degraus viravam altos e baixos ao acaso.
func raw_height(x: float, z: float) -> float:
	var natural: float = _carve_lake(Vector2(x, z), _ground_without_lake(x, z))
	var ground: float = _apply_clearing(x, z, natural)

	return _with_places(x, z, ground) if has_arches else ground


## O chão mudado pelos lugares do andar 1: os Arcos Longos, a Âncora, as aldeias dos slimes,
## Holdfast e os lugares de chefe.
static func _with_places(x: float, z: float, ground: float) -> float:
	if HoldfastGround.is_near(x, z):
		return HoldfastGround.shaped(x, z, ground)

	var bridged: float = RoadBridges.shaped(x, z, ground)
	var walked: float = AlmosteadGround.shaped(x, z, ArchesGround.shaped(x, z, bridged))

	return BossGround.shaped(x, z, AnchorGround.shaped(x, z, walked))


## Relevo liso: o continente e o maciço das montanhas, sem morrinho nem crista.
func smooth_height(x: float, z: float) -> float:
	var natural: float = _carve_lake(Vector2(x, z), _raw_smooth_height(x, z))

	return _apply_clearing(x, z, natural)


func detail_height(x: float, z: float) -> float:
	return _detail_with_shares(x, z, _swell.share_at(x, z), mountain_share(x, z))


func _detail_with_shares(x: float, z: float, open_share: float, mountain: float) -> float:
	var hilliness: float = _hilliness.get_noise_2d(x, z) * 0.5 + 0.5
	var flat_share: float = lerpf(FLAT_HILL_SHARE.x, FLAT_HILL_SHARE.y, open_share)
	var hills: float = (
		lerpf(HILL_HEIGHT.x, HILL_HEIGHT.y, open_share) * lerpf(flat_share, 1.0, hilliness)
	)
	var fold: float = _mountain_ridges.get_noise_2d(x, z)
	var ridge: float = 1.0 - sqrt(fold * fold + RIDGE_ROUNDING)
	var peaks: float = (ridge * ridge - RIDGE_VALLEY_SHARE) * MOUNTAIN_RIDGE_HEIGHT

	return _hills.get_noise_2d(x, z) * hills + peaks * mountain


## 0 na planície, 1 no meio das montanhas (e na cordilheira da borda do mundo).
func mountain_share(x: float, z: float) -> float:
	var mask: float = _mountain_mask.get_noise_2d(x, z)

	return maxf(smoothstep(MOUNTAIN_MASK_RANGE.x, MOUNTAIN_MASK_RANGE.y, mask), edge_share(x, z))


## 0 longe da borda do mundo, 1 na cordilheira dela (a faixa EDGE_BAND).
static func edge_share(x: float, z: float) -> float:
	var to_edge: float = WORLD_HALF_SIZE - maxf(absf(x), absf(z))

	return smoothstep(EDGE_BAND.x, EDGE_BAND.y, to_edge)


## Ponto (x, z) puxado para dentro da parte do mundo onde se anda.
static func keep_inside(point: Vector2) -> Vector2:
	var limit: float = WORLD_HALF_SIZE - EDGE_KEEP_OUT

	return point.clamp(Vector2(-limit, -limit), Vector2(limit, limit))


## Nível da água sobre o ponto, ou WildsRivers.NO_WATER.
func water_level_at(x: float, z: float) -> float:
	var level: float = rivers.water_level(Vector2(x, z))

	if great_lake != null:
		level = maxf(level, great_lake.water_level(Vector2(x, z)))

	return level


## Tem água (rio ou lago) cobrindo o chão neste ponto.
func is_water_at(x: float, z: float) -> bool:
	return height_at(x, z) < water_level_at(x, z)


## Normal do chão no ponto (comprimento 1).
func normal_at(x: float, z: float) -> Vector3:
	var rise_x: float = height_at(x + NORMAL_PROBE, z) - height_at(x - NORMAL_PROBE, z)
	var rise_z: float = height_at(x, z + NORMAL_PROBE) - height_at(x, z - NORMAL_PROBE)

	return Vector3(-rise_x, 2.0 * NORMAL_PROBE, -rise_z).normalized()


## -1 (frio) a 1 (quente).
func temperature_at(x: float, z: float) -> float:
	return _temperature.get_noise_2d(x, z)


## 0 campo aberto, 1 floresta fechada.
func forest_share(x: float, z: float) -> float:
	var humidity: float = _humidity.get_noise_2d(x, z)
	var share: float = smoothstep(FOREST_HUMIDITY_RANGE.x, FOREST_HUMIDITY_RANGE.y, humidity)

	if share < COPSE_SHARE:
		var copse: float = smoothstep(COPSE_RANGE.x, COPSE_RANGE.y, _copses.get_noise_2d(x, z))

		share = maxf(share, copse * COPSE_SHARE)

	return share * _wilds_share(x, z)


## 0 terra baixa, 1 planalto de pedra.
func highland_share(x: float, z: float) -> float:
	var mountain: float = mountain_share(x, z)
	var share: float = smoothstep(HIGHLAND_MOUNTAIN_RANGE.x, HIGHLAND_MOUNTAIN_RANGE.y, mountain)

	return share * _wilds_share(x, z)


func biome_at(x: float, z: float) -> Biome:
	if highland_share(x, z) > 0.5:
		return Biome.HIGHLAND

	return Biome.FOREST if forest_share(x, z) > 0.5 else Biome.MEADOW


## Verdadeiro dentro da clareira + anel (+ folga): nenhuma planta, bicho, rio ou vila gerada nasce.
func is_cleared(x: float, z: float, extra_margin: float = 0.0) -> bool:
	return clearing != null and clearing.is_excluded(x, z, extra_margin)


## Verdadeiro quando o retângulo inteiro cai dentro da clareira + anel (+ folga).
func is_area_cleared(area: Rect2, extra_margin: float = 0.0) -> bool:
	return clearing != null and clearing.is_area_excluded(area, extra_margin)


## Verdadeiro quando o pedaço inteiro fica escondido sob um recorte da cena fixa.
func is_area_hidden(area: Rect2) -> bool:
	return clearing != null and clearing.is_area_hidden(area)


## Fração da densidade normal de flora no ponto (0 perto da vila, sobe até 1 no fim do anel).
func flora_share(x: float, z: float, start_distance: float) -> float:
	return 1.0 if clearing == null else clearing.flora_share(x, z, start_distance)


## Participação de estrada de terra no ponto (0 fora, 1 no miolo da pista).
func road_share_at(x: float, z: float) -> float:
	if clearing == null or (has_arches and _is_bridged(x, z)):
		return 0.0

	return maxf(clearing.road_share(x, z), AnchorGround.trodden_share(x, z) if has_arches else 0.0)


## Verdadeiro quando o ponto cai sobre uma estrada de terra (+ folga opcional).
func is_road_at(x: float, z: float, extra_margin: float = 0.0) -> bool:
	if clearing == null:
		return false

	# Na garganta a estrada vai na ponte, bem por cima.
	if has_arches and ArchesGround.is_in_gorge(x, z):
		return LongArches.is_under(x, z, extra_margin)

	return (
		clearing.is_road(x, z, extra_margin)
		or _is_kept(x, z, extra_margin)
		or (clearing.outskirts != null and clearing.outskirts.is_kept(x, z, extra_margin))
		or (has_arches and WaysidePlan.is_kept(x, z, extra_margin))
	)


## A estrada passa por cima: na garganta dos Arcos ou numa das pontes pequenas.
static func _is_bridged(x: float, z: float) -> bool:
	return ArchesGround.is_in_gorge(x, z) or RoadBridges.is_over(x, z)


## Os Arcos Longos e o trigo de Westfold, no andar 1: ali não nasce árvore. Existem só no mundo das
## estradas do andar (a semente delas).
func _is_kept(x: float, z: float, margin: float) -> bool:
	if not has_arches:
		return false

	return (
		LongArches.is_under(x, z, margin)
		or WestfoldSite.is_kept(x, z, margin)
		or FarmBelts.is_kept(x, z, margin)
		or AnchorGround.is_kept(x, z, margin)
		or (great_lake != null and WildsGreatLake.is_kept(x, z, margin))
		or BossGround.is_kept(x, z, margin)
		or HoldfastGround.is_kept(x, z, margin)
		or OathRow.is_kept(x, z, margin)
		or AlmosteadGround.is_kept(x, z, margin)
		or RoadBridges.is_kept(x, z, margin)
	)


## Os lugares do plano do andar (se há um) achatam o chão onde ficam. As alturas saem da semente,
## então este relevo passa a ler uma cópia só dele da clareira (a do andar serve a outros relevos,
## talvez noutra thread, e fica como veio); os rios já traçam fora do chão limpo dos lugares.
func _settle_places() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(floor_index + 1))

	_swell = WildsSwell.new(places, floor_index)

	if places.is_empty():
		return

	clearing = _own_clearing(clearing)
	clearing.trails = WildsTrails.of_floor(floor_index + 1, world_seed)
	clearing.pads.settle(places, _ground_without_lake)
	_crags.spare(places)

	if floor_index == 0:
		_crags.spare_waysides()


## Cópia da clareira do andar (vazia, se não há vila) com os mesmos retângulos e estradas.
static func _own_clearing(shared: WildsClearing) -> WildsClearing:
	var own: WildsClearing

	if shared == null:
		return WildsClearing.new([] as Array[Rect2], 0.0, 0.0)

	own = WildsClearing.new(
		shared.footprint_rects,
		shared.ground_height,
		shared.blend_width,
		shared.cutout_rects,
		null,
		shared.open_rects
	)
	own.gate_rects = shared.gate_rects
	own.roads = shared.roads
	own.road_map = shared.road_map
	own.outskirts = shared.outskirts

	return own


func _raw_smooth_height(x: float, z: float) -> float:
	return _smooth_with_mountain(x, z, mountain_share(x, z))


func _smooth_with_mountain(x: float, z: float, mountain: float) -> float:
	var continent: float = _continent.get_noise_2d(x, z) * CONTINENT_HEIGHT + CONTINENT_LIFT

	var edge: float = edge_share(x, z)

	return continent + mountain * MOUNTAIN_BASE_HEIGHT + edge * edge * EDGE_LIFT


func _ground_without_lake(x: float, z: float) -> float:
	var mountain: float = mountain_share(x, z)

	return _smooth_with_mountain(x, z, mountain) + _detail_with_shares(
		x, z, _swell.share_at(x, z), mountain
	)


func _carve_lake(point: Vector2, ground: float) -> float:
	return ground if great_lake == null else great_lake.carve(point, ground)


func _wilds_share(x: float, z: float) -> float:
	return 1.0 if clearing == null else clearing.wilds_share(x, z)


## O leito debaixo da estrada, erguido até sobrar FORD_DEPTH de água.
func _forded(point: Vector2, ground: float) -> float:
	var bed: float = rivers.water_level(point) - FORD_DEPTH

	if bed <= ground or clearing == null or clearing.trails == null:
		return ground

	# Por cima da garganta e dos rios fundos a estrada vai na ponte: o rio corre livre.
	if has_arches and _is_bridged(point.x, point.y):
		return ground

	var edge: float = clearing.trails.edge_at(point.x, point.y)

	return lerpf(bed, ground, smoothstep(FORD_SHOULDER.x, FORD_SHOULDER.y, edge))


func _apply_clearing(x: float, z: float, natural_height: float, trail_share: float = 1.0) -> float:
	if clearing == null:
		return natural_height

	return clearing.blend_height(x, z, natural_height, trail_share)


func _noise(layer: WildsSeed.Layer, frequency: float, octaves: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = WildsSeed.sub_seed(world_seed, floor_index, 0, 0, layer)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves

	return noise
