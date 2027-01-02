class_name WildsRivers
extends RefCounted
## Rios do mundo gerado. Cada região (quadrado de REGION_SIZE) sorteia nascentes pela própria
## semente; de cada uma o rio desce o relevo liso (sem morrinhos nem cristas) sempre para o lado
## mais baixo, até a bacia onde não há mais para onde descer: ali fica um lago. O leito nunca
## sobe ao longo do caminho. O traçado de uma região não depende de qual pedaço pediu primeiro.
##
## O rio é uma fila de trechos (de, até, leito, meia largura, nível da água); o lago é um trecho de
## comprimento zero. `carve` escava o terreno em volta deles.
##
## O jogo e a thread que monta pedaços perguntam ao mesmo tempo: toda leitura e escrita dos trechos
## passa por `_lock`. O traçado (até 80 ms) fica fora dele, para um lado nunca esperar o outro.

const REGION_SIZE: float = 512.0
const SOURCES_PER_REGION: int = 2
const STEP_LENGTH: float = 8.0
const MAX_STEPS: int = 160
## Regiões vizinhas que podem mandar um rio até aqui.
const REACH_IN_REGIONS: int = 3
const MIN_RIVER_NODES: int = 14
## Nascente só em terreno acima disto (metros do relevo liso): rio nasce no alto.
const SOURCE_MIN_HEIGHT: float = 14.0
const SLOPE_PROBE: float = 4.0
const MIN_DROP: float = 0.01  # por passo; menos que isso o rio chegou à bacia
const SOURCE_HALF_WIDTH: float = 1.2
const MOUTH_HALF_WIDTH: float = 4.5
const MEANDER_REACH: float = 7.0
const MEANDER_FREQUENCY: float = 0.012
const LAKE_RADIUS: Vector2 = Vector2(16.0, 30.0)
const LAKE_GRID: float = 16.0
const LAKE_DEPTH: float = 2.6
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
## Folga além da margem para que a clareira não rebaixe o barranco abaixo da água.
const CLEARING_BANK_MARGIN: float = 16.0

## Onde nenhum rio sorteado passa (Holdfast); posto antes de o primeiro nascer.
var kept_out: Rect2 = Rect2()
## O lago grande do andar, que corta o chão em que o rio corre; posto antes de o primeiro nascer.
var great_lake: WildsGreatLake
var _lock: Mutex = Mutex.new()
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
var _bank_spots: PackedVector3Array = PackedVector3Array()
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
	var rivers: Array

	_trace_region(region)
	_lock.lock()
	rivers = _rivers_by_region[region]
	_lock.unlock()

	return rivers


func region_of(point: Vector2) -> Vector2i:
	return Vector2i((point / REGION_SIZE).floor())


## Índices dos trechos que podem alcançar o ponto (rios de todas as regiões em volta já traçados).
## Volta com `_lock` preso: quem chama lê os trechos e solta.
func _lock_segments_near(point: Vector2) -> PackedInt32Array:
	var region: Vector2i = region_of(point)

	_lock.lock()
	if not _ready_regions.has(region):
		# O traçado é caro: só a leitura quente mantém a mesma trava até o fim.
		_lock.unlock()
		_ensure_rivers_around(region)
		_lock.lock()

	return _buckets.get(Vector2i((point / BUCKET_SIZE).floor()), _no_segments)


## 0 no eixo de um rio, 1 fora do vale: quanto dos morrinhos e cristas o terreno mantém ali.
func detail_share(point: Vector2) -> float:
	var share: float = 1.0

	for segment in _lock_segments_near(point):
		var spot: Vector3 = _spot_on_segment(point, segment)

		share = minf(share, smoothstep(spot.z, spot.z + VALLEY_REACH, spot.x))

	_lock.unlock()

	return share


## Altura do terreno escavado: ground é a altura sem rio (já com detail_share aplicado). A margem
## sobe até ficar acima da água; depois cada canal desce dali até o leito.
func carve(point: Vector2, ground: float) -> float:
	var segments: PackedInt32Array = _lock_segments_near(point)
	var bank: float = ground
	var height: float

	# As margens dependem do chão original; o leito só pode ser calculado
	# depois do maior barranco. As projeções das duas passagens são iguais.
	# O vetor temporário é privado enquanto a trava do rio estiver presa.
	if _bank_spots.size() < segments.size():
		_bank_spots.resize(segments.size())

	for offset in segments.size():
		var segment: int = segments[offset]
		var spot: Vector3 = _spot_on_segment(point, segment)

		_bank_spots[offset] = spot
		bank = maxf(bank, _levee_of(segment, spot, ground))

	height = bank

	for offset in segments.size():
		height = minf(height, _carved_by(segments[offset], _bank_spots[offset], bank))

	_lock.unlock()

	return height


## Nível da água sobre o ponto, ou NO_WATER onde não há rio nem lago.
func water_level(point: Vector2) -> float:
	var level: float = NO_WATER

	for segment in _lock_segments_near(point):
		var spot: Vector3 = _spot_on_segment(point, segment)

		if spot.x < spot.z * BANK_REACH:
			level = maxf(level, lerpf(_water_from[segment], _water_to[segment], spot.y))

	_lock.unlock()

	return level


## Velocidade da água (m/s, x e z) sobre o ponto: rio abaixo, mais rápida onde cai mais. Zero fora
## da água e no lago.
func flow_at(point: Vector2) -> Vector2:
	var flow: Vector2 = Vector2.ZERO
	var nearest: float = INF

	for segment in _lock_segments_near(point):
		var spot: Vector3 = _spot_on_segment(point, segment)
		var closeness: float = spot.x / maxf(spot.z, 0.01)

		if spot.x < spot.z * BANK_REACH and closeness <= nearest:
			nearest = closeness
			flow = _flow_of(segment, spot.z)

	_lock.unlock()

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
	_lock.lock()
	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var bucket: Vector2i = first + Vector2i(offset % span.x, offset / span.x)

		_collect_strips(_buckets.get(bucket, _no_segments), area, seen, strips)

	_lock.unlock()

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


## Meia largura do trecho ali; a do lago (um trecho sem comprimento) muda com o rumo.
func _half_width(segment: int, point: Vector2, share: float) -> float:
	var start: Vector2 = _from[segment]

	if start == _to[segment]:
		return _half_from[segment] * WildsRiverFlow.pond_reach(point - start, start)

	return lerpf(_half_from[segment], _half_to[segment], share)


## x = distância do ponto ao trecho, y = onde ao longo dele (0 a 1) fica o ponto mais perto, z = a
## meia largura do trecho ali.
func _spot_on_segment(point: Vector2, segment: int) -> Vector3:
	var start: Vector2 = _from[segment]
	var along: Vector2 = _to[segment] - start
	var length_squared: float = along.length_squared()
	var share: float = 0.0

	if length_squared > 0.0:
		share = clampf((point - start).dot(along) / length_squared, 0.0, 1.0)

	return Vector3(
		point.distance_to(start + along * share), share, _half_width(segment, point, share)
	)


## Altura mínima da margem deste trecho no ponto: um pouco acima da água junto ao canal, caindo até
## o chão no fim do vale (sem esse encontro a margem seguia como represa, com paredão no fim).
func _levee_of(segment: int, spot: Vector3, ground: float) -> float:
	var water: float = lerpf(_water_from[segment], _water_to[segment], spot.y)
	var beyond_bank: float = maxf(spot.x - spot.z * BANK_REACH, 0.0)
	var levee: float = water + LEVEE_HEIGHT - beyond_bank * LEVEE_SLOPE

	return lerpf(levee, ground, smoothstep(0.0, VALLEY_REACH, beyond_bank))


func _carved_by(segment: int, spot: Vector3, bank: float) -> float:
	var bed: float = lerpf(_bed_from[segment], _bed_to[segment], spot.y)
	var rise: float = smoothstep(spot.z * BED_REACH, spot.z * BANK_REACH, spot.x)

	return lerpf(bed, bank, rise)


func _ensure_rivers_around(region: Vector2i) -> void:
	var side: int = REACH_IN_REGIONS * 2 + 1

	if _is_known(_ready_regions, region):
		return

	for offset in side * side:
		@warning_ignore("integer_division")
		var step: Vector2i = (
			Vector2i(offset % side, offset / side) - Vector2i.ONE * REACH_IN_REGIONS
		)

		_trace_region(region + step)

	_lock.lock()
	_ready_regions[region] = true
	_lock.unlock()


func _is_known(regions: Dictionary[Vector2i, bool], region: Vector2i) -> bool:
	_lock.lock()
	var known: bool = regions.has(region)
	_lock.unlock()

	return known


func _trace_region(region: Vector2i) -> void:
	if _is_known(_traced_regions, region):
		return

	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var rivers: Array = []
	var lake_shares: PackedFloat32Array = PackedFloat32Array()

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
		lake_shares.append(lake_share)

	_publish(region, rivers, lake_shares)


## Entrega os rios traçados. Se a outra thread traçou a mesma região antes, vale a dela (é igual).
func _publish(region: Vector2i, rivers: Array, lake_shares: PackedFloat32Array) -> void:
	_lock.lock()

	if not _traced_regions.has(region):
		_traced_regions[region] = true
		_rivers_by_region[region] = rivers

		for index in rivers.size():
			_add_river_segments(rivers[index], lake_shares[index])

	_lock.unlock()


## Verdadeiro se algum trecho ou o lago do rio alcança a zona excluída da clareira (+ margem).
func _touches_clearing(river: PackedVector3Array, lake_share: float) -> bool:
	if WildsRiverLevels.enters(river, kept_out):
		return true

	if _clearing == null:
		return false

	var mouth: Vector2 = Vector2(river[-1].x, river[-1].z)
	var lake_center: Vector2 = (mouth / LAKE_GRID).round() * LAKE_GRID
	var lake_radius: float = lerpf(LAKE_RADIUS.x, LAKE_RADIUS.y, lake_share)
	var lake_clearance: float = lake_radius * BANK_REACH + CLEARING_BANK_MARGIN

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
	var bed: float = ground - WildsRiverLevels.SOURCE_DEPTH

	if ground < SOURCE_MIN_HEIGHT:
		return river

	for step in MAX_STEPS:
		var next: Vector2 = point - _slope_at(point) * STEP_LENGTH
		var next_ground: float = _smooth_height.call(next.x, next.y)
		var bent: Vector2 = _meandered(point, next, step)

		bed = minf(bed, _smooth_height.call(bent.x, bent.y) - WildsRiverLevels.depth_at(step))
		river.append(Vector3(bent.x, bed, bent.y))

		if next_ground > ground - MIN_DROP:
			break

		point = next
		ground = next_ground

	return WildsRiverLevels.until_lake(river, great_lake)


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


## Meia largura do canal no nó de número step de um rio (a contar da nascente).
func half_width_at(step: int) -> float:
	return lerpf(SOURCE_HALF_WIDTH, MOUTH_HALF_WIDTH, float(step) / MAX_STEPS)


func _add_river_segments(traced: PackedVector3Array, lake_share: float) -> void:
	var river: PackedVector3Array = WildsRiverLevels.cut(traced, _smooth_height, great_lake)
	var last: int = river.size() - 1
	var mouth: Vector2 = Vector2(river[last].x, river[last].z)
	var source_segment: int = _from.size()
	var lake_center: Vector2 = (mouth / LAKE_GRID).round() * LAKE_GRID
	var lake_radius: float = lerpf(LAKE_RADIUS.x, LAKE_RADIUS.y, lake_share)
	var lake_water: float = WildsRiverLevels.lake_level(
		river, lake_center, _smooth_height, great_lake
	)
	var lake_bed: Vector3 = Vector3(lake_center.x, lake_water - LAKE_DEPTH, lake_center.y)
	var mouth_side: Vector2 = WildsRiverLevels.side_at(river, last)
	var levels: PackedVector2Array = WildsRiverLevels.into_lake(
		river, Vector3(lake_center.x, lake_water, lake_center.y), lake_radius
	)

	for step in last:
		add_segment(
			[_node_at(river, levels, step), _node_at(river, levels, step + 1)],
			Vector2(half_width_at(step), half_width_at(step + 1)),
			Vector2(levels[step].x, levels[step + 1].x),
			[WildsRiverLevels.side_at(river, step), WildsRiverLevels.side_at(river, step + 1)]
		)

	add_segment(
		[_node_at(river, levels, last), lake_bed],
		Vector2.ONE * half_width_at(last),
		Vector2(levels[last].x, lake_water),
		[mouth_side, mouth_side]
	)
	_is_source[source_segment] = 1
	add_segment(
		[lake_bed, lake_bed],
		Vector2.ONE * lake_radius,
		Vector2(lake_water, lake_water),
		[Vector2.ZERO, Vector2.ZERO]
	)


func _node_at(river: PackedVector3Array, levels: PackedVector2Array, step: int) -> Vector3:
	return Vector3(river[step].x, levels[step].y, river[step].z)


## ends: os dois nós (x, leito, z); sides: o lado da margem em cada um. De fora (o rio da garganta,
## ArchesGround.pour) só antes de o mundo abrir, sem outra thread.
func add_segment(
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
