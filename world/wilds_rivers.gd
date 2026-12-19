class_name WildsRivers
extends RefCounted
## Rios do mundo gerado. Cada região (quadrado de REGION_SIZE) sorteia nascentes pela própria
## semente; de cada uma o rio desce o relevo liso (sem morrinhos nem cristas) sempre para o lado
## mais baixo, até a bacia onde não há mais para onde descer: ali fica um lago. O leito nunca
## sobe ao longo do caminho. O traçado de uma região não depende de qual pedaço pediu primeiro.
##
## O rio é uma fila de trechos (de, até, leito, meia largura, nível da água); o lago é um trecho
## de comprimento zero com meia largura igual ao raio. `carve` escava o terreno em volta deles.

const REGION_SIZE: float = 512.0
const SOURCES_PER_REGION: int = 2
const STEP_LENGTH: float = 8.0
const MAX_STEPS: int = 160
## Regiões vizinhas que podem mandar um rio até aqui (MAX_STEPS * STEP_LENGTH / REGION_SIZE).
const REACH_IN_REGIONS: int = 3
const MIN_RIVER_NODES: int = 14
## Nascente só em terreno acima disto (metros do relevo liso): rio nasce no alto.
const SOURCE_MIN_HEIGHT: float = 14.0
const SLOPE_PROBE: float = 4.0
## Descida mínima por passo; menos que isso o rio chegou à bacia.
const MIN_DROP: float = 0.01
const SOURCE_DEPTH: float = 0.9
const MOUTH_DEPTH: float = 2.4
const SOURCE_HALF_WIDTH: float = 1.2
const MOUTH_HALF_WIDTH: float = 4.5
## Parte da profundidade do canal que a água ocupa.
const WATER_FILL: float = 0.6
const MEANDER_REACH: float = 7.0
const MEANDER_FREQUENCY: float = 0.012
const LAKE_RADIUS: Vector2 = Vector2(16.0, 30.0)
const LAKE_GRID: float = 16.0
const LAKE_DEPTH: float = 2.6
const LAKE_WATER_BELOW_GROUND: float = 1.2
## O rio começa a descer para o nível do lago a este múltiplo do alcance da bacia.
const LAKE_APPROACH: float = 1.8
## Até onde o rio tira os morrinhos do terreno em volta (vale), em metros do eixo.
const VALLEY_REACH: float = 42.0
## Margem: o terreno volta ao normal a este múltiplo da meia largura.
const BANK_REACH: float = 2.6
const BED_REACH: float = 0.45
## A margem fica pelo menos isto acima da água, caindo depois com este declive.
const LEVEE_HEIGHT: float = 0.45
const LEVEE_SLOPE: float = 0.12
const BUCKET_SIZE: float = 64.0
const NO_WATER: float = -INF
const STRIP_FLOATS: int = 13
## Folga além da margem do rio ou lago para que a clareira não rebaixe o barranco abaixo da água.
const CLEARING_BANK_MARGIN: float = 16.0

var _smooth_height: Callable
var _world_seed: int
var _floor_index: int
var _clearing: WildsClearing
var _meander: FastNoiseLite = FastNoiseLite.new()
var _traced_regions: Dictionary[Vector2i, bool] = {}
var _ready_regions: Dictionary[Vector2i, bool] = {}
## Nós de cada rio por região: x, z do eixo e leito em y. O último nó é o centro do lago.
var _rivers_by_region: Dictionary[Vector2i, Array] = {}
var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _bed_from: PackedFloat32Array = PackedFloat32Array()
var _bed_to: PackedFloat32Array = PackedFloat32Array()
var _half_from: PackedFloat32Array = PackedFloat32Array()
var _half_to: PackedFloat32Array = PackedFloat32Array()
var _water_from: PackedFloat32Array = PackedFloat32Array()
var _water_to: PackedFloat32Array = PackedFloat32Array()
## Para que lado fica a margem em cada ponta do trecho (comprimento 1): as fitas de água de
## trechos seguidos emendam sem fresta na curva.
var _side_from: PackedVector2Array = PackedVector2Array()
var _side_to: PackedVector2Array = PackedVector2Array()
## 1 no primeiro trecho de cada rio (a nascente), 0 nos outros.
var _is_source: PackedByteArray = PackedByteArray()
var _buckets: Dictionary[Vector2i, PackedInt32Array] = {}
var _no_segments: PackedInt32Array = PackedInt32Array()


## smooth_height(x, z) -> float é o relevo liso natural que os rios descem.
func _init(
	world_seed: int, floor_index: int, smooth_height: Callable, clearing: WildsClearing = null
) -> void:
	_world_seed = world_seed
	_floor_index = floor_index
	_smooth_height = smooth_height
	_clearing = clearing
	_meander.seed = WildsSeed.sub_seed(world_seed, floor_index, 0, 0, WildsSeed.Layer.RIVER_MEANDER)
	_meander.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_meander.frequency = MEANDER_FREQUENCY


## Rios que nascem numa região: um PackedVector3Array por rio (x, leito, z), da nascente ao lago.
func rivers_of_region(region: Vector2i) -> Array:
	_trace_region(region)

	return _rivers_by_region[region]


func region_of(point: Vector2) -> Vector2i:
	return Vector2i((point / REGION_SIZE).floor())


## Índices dos trechos que podem alcançar o ponto (rios de todas as regiões em volta já traçados).
func segments_near(point: Vector2) -> PackedInt32Array:
	_ensure_rivers_around(region_of(point))

	return _buckets.get(Vector2i((point / BUCKET_SIZE).floor()), _no_segments)


## 0 no eixo de um rio, 1 fora do vale: quanto dos morrinhos e cristas o terreno mantém ali.
func detail_share(point: Vector2) -> float:
	var share: float = 1.0

	for segment in segments_near(point):
		var spot: Vector2 = _spot_on_segment(point, segment)
		var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)

		share = minf(share, smoothstep(half_width, half_width + VALLEY_REACH, spot.x))

	return share


## Altura do terreno escavado: ground é a altura sem rio (já com detail_share aplicado). A margem
## sobe até ficar acima da água; depois cada canal desce dali até o leito.
func carve(point: Vector2, ground: float) -> float:
	var segments: PackedInt32Array = segments_near(point)
	var bank: float = ground
	var height: float

	for segment in segments:
		bank = maxf(bank, _levee_of(segment, point, ground))

	height = bank

	for segment in segments:
		height = minf(height, _carved_by(segment, point, bank))

	return height


## Nível da água sobre o ponto, ou NO_WATER onde não há rio nem lago.
func water_level(point: Vector2) -> float:
	var level: float = NO_WATER

	for segment in segments_near(point):
		var spot: Vector2 = _spot_on_segment(point, segment)
		var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)

		if spot.x < half_width * BANK_REACH:
			level = maxf(level, lerpf(_water_from[segment], _water_to[segment], spot.y))

	return level


## Velocidade da água (m/s, x e z) sobre o ponto: rio abaixo, mais rápida onde cai mais. Zero fora
## da água e no lago.
func flow_at(point: Vector2) -> Vector2:
	var flow: Vector2 = Vector2.ZERO
	var nearest: float = INF

	for segment in segments_near(point):
		var spot: Vector2 = _spot_on_segment(point, segment)
		var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)
		var closeness: float = spot.x / maxf(half_width, 0.01)

		if spot.x < half_width * BANK_REACH and closeness <= nearest:
			nearest = closeness
			flow = _flow_of(segment, half_width)

	return flow


## Trechos cujo meio cai no retângulo (cada trecho pertence a um pedaço só), STRIP_FLOATS números
## por trecho: de.x, de.y, até.x, até.y, meia largura de/até, água de/até, lado da margem de (x, y)
## e até (x, y) e 1 se o trecho sai da nascente. Lago: de == até.
func water_strips_in(area: Rect2) -> PackedFloat32Array:
	var strips: PackedFloat32Array = PackedFloat32Array()
	var seen: Dictionary[int, bool] = {}
	var first: Vector2i = Vector2i((area.position / BUCKET_SIZE).floor())
	var last: Vector2i = Vector2i((area.end / BUCKET_SIZE).floor())
	var span: Vector2i = last - first + Vector2i.ONE

	_ensure_rivers_around(region_of(area.get_center()))

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var bucket: Vector2i = first + Vector2i(offset % span.x, offset / span.x)

		_collect_strips(_buckets.get(bucket, _no_segments), area, seen, strips)

	return strips


func _collect_strips(
	segments: PackedInt32Array, area: Rect2, seen: Dictionary[int, bool], strips: PackedFloat32Array
) -> void:
	for segment in segments:
		var middle: Vector2 = (_from[segment] + _to[segment]) / 2.0

		if seen.has(segment) or not area.has_point(middle):
			continue

		seen[segment] = true
		strips.append_array([_from[segment].x, _from[segment].y, _to[segment].x, _to[segment].y])
		strips.append_array([_half_from[segment], _half_to[segment]])
		strips.append_array([_water_from[segment], _water_to[segment]])
		strips.append_array([_side_from[segment].x, _side_from[segment].y])
		strips.append_array([_side_to[segment].x, _side_to[segment].y, _is_source[segment]])


func _flow_of(segment: int, half_width: float) -> Vector2:
	var along: Vector2 = _to[segment] - _from[segment]
	var drop: float = _water_from[segment] - _water_to[segment]

	if along.is_zero_approx():
		return Vector2.ZERO

	return along.normalized() * WildsRiverFlow.speed_of(drop, along.length(), half_width)


## x = distância do ponto ao trecho, y = onde ao longo dele (0 a 1) fica o ponto mais perto.
func _spot_on_segment(point: Vector2, segment: int) -> Vector2:
	var start: Vector2 = _from[segment]
	var along: Vector2 = _to[segment] - start
	var length_squared: float = along.length_squared()
	var share: float = 0.0

	if length_squared > 0.0:
		share = clampf((point - start).dot(along) / length_squared, 0.0, 1.0)

	return Vector2(point.distance_to(start + along * share), share)


## Altura mínima da margem deste trecho no ponto: um pouco acima da água junto ao canal, caindo
## para longe dele até encontrar o chão no fim do vale. Sem esse encontro, onde o chão ao lado é bem
## mais baixo que o rio a margem seguia como represa e acabava num paredão reto de até 20 m, no fim
## do balde do trecho.
func _levee_of(segment: int, point: Vector2, ground: float) -> float:
	var spot: Vector2 = _spot_on_segment(point, segment)
	var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)
	var water: float = lerpf(_water_from[segment], _water_to[segment], spot.y)
	var beyond_bank: float = maxf(spot.x - half_width * BANK_REACH, 0.0)

	var levee: float = water + LEVEE_HEIGHT - beyond_bank * LEVEE_SLOPE

	return lerpf(levee, ground, smoothstep(0.0, VALLEY_REACH, beyond_bank))


func _carved_by(segment: int, point: Vector2, bank: float) -> float:
	var spot: Vector2 = _spot_on_segment(point, segment)
	var half_width: float = lerpf(_half_from[segment], _half_to[segment], spot.y)
	var bed: float = lerpf(_bed_from[segment], _bed_to[segment], spot.y)
	var rise: float = smoothstep(half_width * BED_REACH, half_width * BANK_REACH, spot.x)

	return lerpf(bed, bank, rise)


func _ensure_rivers_around(region: Vector2i) -> void:
	var side: int = REACH_IN_REGIONS * 2 + 1

	if _ready_regions.has(region):
		return

	for offset in side * side:
		@warning_ignore("integer_division")
		var step: Vector2i = (
			Vector2i(offset % side, offset / side) - Vector2i.ONE * REACH_IN_REGIONS
		)

		_trace_region(region + step)

	_ready_regions[region] = true


func _trace_region(region: Vector2i) -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var rivers: Array = []

	if _traced_regions.has(region):
		return

	_traced_regions[region] = true
	_rivers_by_region[region] = rivers
	generator.seed = WildsSeed.sub_seed(
		_world_seed, _floor_index, region.x, region.y, WildsSeed.Layer.RIVERS
	)

	for source_index in SOURCES_PER_REGION:
		var spot: Vector2 = Vector2(generator.randf(), generator.randf())
		var lake_share: float = generator.randf()
		var origin: Vector2 = (Vector2(region) + spot) * REGION_SIZE
		var river: PackedVector3Array = _trace_river(origin)

		if river.size() < MIN_RIVER_NODES or _touches_clearing(river, lake_share):
			continue

		rivers.append(river)
		_add_river_segments(river, lake_share)


## Verdadeiro se algum trecho ou o lago do rio alcança a zona excluída da clareira (+ margem).
func _touches_clearing(river: PackedVector3Array, lake_share: float) -> bool:
	var last: int = river.size() - 1
	var mouth: Vector2
	var lake_center: Vector2
	var lake_radius: float
	var lake_clearance: float

	if _clearing == null:
		return false

	mouth = Vector2(river[last].x, river[last].z)
	lake_center = (mouth / LAKE_GRID).round() * LAKE_GRID
	lake_radius = lerpf(LAKE_RADIUS.x, LAKE_RADIUS.y, lake_share)
	lake_clearance = lake_radius * BANK_REACH + CLEARING_BANK_MARGIN

	if _clearing.is_excluded(lake_center.x, lake_center.y, lake_clearance):
		return true

	for step in river.size():
		var node: Vector3 = river[step]
		var node_clearance: float = half_width_at(step) * BANK_REACH + CLEARING_BANK_MARGIN

		if _clearing.is_excluded(node.x, node.z, node_clearance):
			return true

	return false


## Desce do ponto pelo lado mais íngreme do relevo liso; devolve os nós (x, leito, z).
func _trace_river(source: Vector2) -> PackedVector3Array:
	var river: PackedVector3Array = PackedVector3Array()
	var point: Vector2 = source
	var ground: float = _smooth_height.call(point.x, point.y)
	var bed: float = ground - SOURCE_DEPTH

	if ground < SOURCE_MIN_HEIGHT:
		return river

	for step in MAX_STEPS:
		var next: Vector2 = point - _slope_at(point) * STEP_LENGTH
		var next_ground: float = _smooth_height.call(next.x, next.y)
		var bent: Vector2 = _meandered(point, next, step)

		bed = minf(bed, _smooth_height.call(bent.x, bent.y) - _depth_at(step))
		river.append(Vector3(bent.x, bed, bent.y))

		if next_ground > ground - MIN_DROP:
			break

		point = next
		ground = next_ground

	return river


## Direção (comprimento 1) em que o relevo liso mais sobe.
func _slope_at(point: Vector2) -> Vector2:
	var east: float = _smooth_height.call(point.x + SLOPE_PROBE, point.y)
	var west: float = _smooth_height.call(point.x - SLOPE_PROBE, point.y)
	var south: float = _smooth_height.call(point.x, point.y + SLOPE_PROBE)
	var north: float = _smooth_height.call(point.x, point.y - SLOPE_PROBE)
	var slope: Vector2 = Vector2(east - west, south - north)

	return slope.normalized() if slope.length_squared() > 0.0 else Vector2.RIGHT


## O eixo balança para os lados do caminho de descida, cada vez mais longe da nascente.
func _meandered(point: Vector2, next: Vector2, step: int) -> Vector2:
	var sideways: Vector2 = (next - point).orthogonal().normalized()
	var reach: float = MEANDER_REACH * minf(step / 12.0, 1.0)

	return point + sideways * _meander.get_noise_2d(point.x, point.y) * reach


func _depth_at(step: int) -> float:
	return lerpf(SOURCE_DEPTH, MOUTH_DEPTH, float(step) / MAX_STEPS)


## Meia largura do canal no nó de número step de um rio (a contar da nascente).
func half_width_at(step: int) -> float:
	return lerpf(SOURCE_HALF_WIDTH, MOUTH_HALF_WIDTH, float(step) / MAX_STEPS)


func _water_at(river: PackedVector3Array, step: int) -> float:
	return river[step].y + _depth_at(step) * WATER_FILL


## Para que lado fica a margem no nó: perpendicular ao rumo entre o nó anterior e o seguinte.
func _side_at(river: PackedVector3Array, step: int) -> Vector2:
	var before: Vector3 = river[maxi(step - 1, 0)]
	var after: Vector3 = river[mini(step + 1, river.size() - 1)]

	return Vector2(after.x - before.x, after.z - before.z).orthogonal().normalized()


func _add_river_segments(river: PackedVector3Array, lake_share: float) -> void:
	var last: int = river.size() - 1
	var mouth: Vector2 = Vector2(river[last].x, river[last].z)
	var source_segment: int = _from.size()
	var lake_center: Vector2 = (mouth / LAKE_GRID).round() * LAKE_GRID
	var lake_radius: float = lerpf(LAKE_RADIUS.x, LAKE_RADIUS.y, lake_share)
	var lake_ground: float = _smooth_height.call(lake_center.x, lake_center.y)
	var lake_water: float = minf(_water_at(river, last), lake_ground - LAKE_WATER_BELOW_GROUND)
	var lake_bed: Vector3 = Vector3(lake_center.x, lake_water - LAKE_DEPTH, lake_center.y)
	var mouth_side: Vector2 = _side_at(river, last)
	var levels: PackedVector2Array = _levels_into_lake(
		river, Vector3(lake_center.x, lake_water, lake_center.y), lake_radius
	)

	for step in last:
		_add_segment(
			[_node_at(river, levels, step), _node_at(river, levels, step + 1)],
			Vector2(half_width_at(step), half_width_at(step + 1)),
			Vector2(levels[step].x, levels[step + 1].x),
			[_side_at(river, step), _side_at(river, step + 1)]
		)

	_add_segment(
		[_node_at(river, levels, last), lake_bed],
		Vector2.ONE * half_width_at(last),
		Vector2(levels[last].x, lake_water),
		[mouth_side, mouth_side]
	)
	_is_source[source_segment] = 1
	_add_segment(
		[lake_bed, lake_bed],
		Vector2.ONE * lake_radius,
		Vector2(lake_water, lake_water),
		[Vector2.ZERO, Vector2.ZERO]
	)


func _node_at(river: PackedVector3Array, levels: PackedVector2Array, step: int) -> Vector3:
	return Vector3(river[step].x, levels[step].y, river[step].z)


## Água (x) e leito (y) de cada nó. A água nunca sobe rio abaixo e, ao chegar perto do lago
## (lake: centro em x e z, nível da água em y), desce até o nível dele antes de entrar no espelho,
## levando o leito junto: a fita do rio não fica pendurada acima da margem do lago.
func _levels_into_lake(
	river: PackedVector3Array, lake: Vector3, lake_radius: float
) -> PackedVector2Array:
	var levels: PackedVector2Array = PackedVector2Array()
	var water: float = _water_at(river, 0)
	var bed: float = river[0].y
	var lake_reach: float = lake_radius * BANK_REACH

	for step in river.size():
		var distance: float = Vector2(river[step].x - lake.x, river[step].z - lake.z).length()
		var arrival: float = 1.0 - smoothstep(lake_reach, lake_reach * LAKE_APPROACH, distance)

		water = minf(water, lerpf(_water_at(river, step), lake.y, arrival))
		bed = minf(minf(bed, river[step].y), water - _depth_at(step) * WATER_FILL)
		levels.append(Vector2(water, bed))

	return levels


## ends: os dois nós (x, leito, z); sides: o lado da margem em cada um.
func _add_segment(
	ends: Array[Vector3], half_widths: Vector2, waters: Vector2, sides: Array[Vector2]
) -> void:
	var segment: int = _from.size()
	var start: Vector2 = Vector2(ends[0].x, ends[0].z)
	var finish: Vector2 = Vector2(ends[1].x, ends[1].z)
	var reach: float = maxf(half_widths.x, half_widths.y) * BANK_REACH + VALLEY_REACH
	var low: Vector2 = start.min(finish) - Vector2.ONE * reach
	var high: Vector2 = start.max(finish) + Vector2.ONE * reach
	var first: Vector2i = Vector2i((low / BUCKET_SIZE).floor())
	var span: Vector2i = Vector2i((high / BUCKET_SIZE).floor()) - first + Vector2i.ONE

	_from.append(start)
	_to.append(finish)
	_bed_from.append(ends[0].y)
	_bed_to.append(ends[1].y)
	_half_from.append(half_widths.x)
	_half_to.append(half_widths.y)
	_water_from.append(waters.x)
	_water_to.append(waters.y)
	_side_from.append(sides[0])
	_side_to.append(sides[1])
	_is_source.append(0)

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var bucket: Vector2i = first + Vector2i(offset % span.x, offset / span.x)

		if not _buckets.has(bucket):
			_buckets[bucket] = PackedInt32Array()

		_buckets[bucket].append(segment)
