class_name WildsPads
extends RefCounted
## Os chãos achatados dos lugares do plano do andar (WildsPlace): cada um com a própria altura (a
## clareira da vila inicial só tem uma). Dentro do miolo o chão fica exatamente na altura do lugar
## (em dois ou três patamares onde o relevo natural passa de TERRACE_RELIEF, decisão do dono);
## fora dele há um anel que devolve o relevo natural com inclinação zero nas duas bordas. Os
## lugares ficam numa grade de CELL metros: achar quem toca um ponto não passa de uma ou duas
## contas. Só lê depois do `settle`, então pode ser chamado de qualquer thread.

## Lado da célula da grade, e quanto o chão limpo vale além dele para a grade (a flora e os rios
## perguntam até BLEND_REACH metros fora do chão limpo).
const CELL: float = 512.0
const BLEND_REACH: float = 90.0
## Amostras por lado do miolo para achar a altura (mediana) e o desvio do relevo natural.
const SAMPLES: int = 9
## O anel cresce com o desvio: metros de anel por metro de corte ou aterro (mantém a ladeira mansa).
const RING_PER_DEVIATION: float = 4.0
## Teto do anel; onde o dono desenhou chão limpo mais largo que isto (cidade grande, encostada na
## serra), o anel pode tomar o chão limpo inteiro.
const MAX_RING: float = 320.0
## Folga em volta do miolo onde também não nasce relva (o pé do muro).
const BUILT_MARGIN: float = 1.5
## Relevo natural (máximo - mínimo no miolo) acima do qual o miolo vira patamares, um a mais a
## cada tanto, até MAX_LEVELS.
const TERRACE_RELIEF: float = 15.0
const MAX_LEVELS: int = 3
## Rampa entre dois patamares: metros de rampa por metro de degrau, e o mínimo.
const RAMP_PER_METER: float = 3.0
const MIN_RAMP: float = 10.0
## O paredão entre os dois patamares da masmorra (WildsPlace.step): dois quadrados da planta dela.
const STEP_RAMP: float = 8.0
## Parte da faixa de um patamar que a rampa pode tomar.
const MAX_RAMP_SHARE: float = 0.6
## Metros fora do chão limpo em que a flora volta à densidade normal.
const FLORA_RING: float = 30.0

var places: Array[WildsPlace] = []

var _cells: Dictionary[Vector2i, Array] = {}


## Acha a altura e o anel de cada lugar pelo relevo natural (ground_at: (x, z) -> altura) e monta a
## grade. As alturas são de um mundo só (semente e andar): cada WildsTerrain tem os próprios
## WildsPads, numa cópia só dele da clareira, e chama isto uma vez, antes de qualquer leitura.
func settle(layout_places: Array[WildsPlace], ground_at: Callable) -> void:
	for place in layout_places:
		if place.kind == WildsPlace.Kind.VILLAGE:
			place.layout = WildsVillagePlan.of(place)
		elif place.name == WildsSpirePlan.TOWN:
			place.layout = WildsSpirePlan.of(place)
		elif place.kind in [WildsPlace.Kind.POST, WildsPlace.Kind.POST_TAKEN]:
			place.layout = WildsPostLayout.of(place)

		if not place.shapes_own_ground():
			_measure(place, ground_at)

		# A dos bandidos vem depois da medida: ela foge da rampa entre os patamares do miolo.
		if place.kind == WildsPlace.Kind.CAMP:
			_look_for_hills(place, ground_at)
			place.layout = WildsCampLayout.of(place)
		elif place.kind == WildsPlace.Kind.STRONGHOLD:
			_look_for_hills(place, ground_at)
			place.layout = WildsFortLayout.of(place)
		elif place.name == GlasshavenSite.TOWN:
			place.layout = WildsHavenLayout.new(place)

		_register(place, _cells)

	places = layout_places


## Mistura a altura natural com o chão do lugar que cobre o ponto (o próprio natural fora deles).
func blend_height(x: float, z: float, natural_height: float) -> float:
	for place: WildsPlace in near(x, z):
		var away: float = place.distance_to_core(x, z)

		if away < place.ring and place.layout != null:
			return (
				lerpf(place.floor_at(x, z), natural_height, smoothstep(0.0, place.ring, away))
				+ place.layout.relief(Vector2(x, z))
			)

		if away < place.ring:
			return lerpf(place.floor_at(x, z), natural_height, smoothstep(0.0, place.ring, away))

	return natural_height


## Quanto o chão é terra batida de um lugar: 1 no miolo, 0 a EARTH_FADE metros dele. Onde há planta
## desenhada, só em volta das casas; diante de um portão, onde se pisou.
func earth_share(x: float, z: float) -> float:
	var share: float = 0.0

	for place: WildsPlace in near(x, z):
		if place.yard != null and place.yard.reach.has_point(Vector2(x, z)):
			share = maxf(share, place.yard.share_at(Vector2(x, z)))
			continue

		var away: float = place.distance_to_earth(x, z)

		if away < place.earth_fade and place.layout != null:
			share = maxf(share, place.layout.earth_share(Vector2(x, z)))
		elif away < place.earth_fade:
			share = maxf(share, 1.0 - smoothstep(0.0, place.earth_fade, away))

	return share


## A cor da terra batida do ponto.
func soil_at(x: float, z: float) -> Color:
	for place: WildsPlace in near(x, z):
		if place.yard != null and place.yard.reach.has_point(Vector2(x, z)):
			return place.yard.soil_at(Vector2(x, z))

	return WildsChunkBuilder.PACKED_EARTH


## O pátio que manda na relva da área, só com o que a alcança (null onde não há um).
func yard_near(area: Rect2) -> WornYard:
	for place: WildsPlace in near(area.get_center().x, area.get_center().y):
		if place.yard != null:
			return place.yard.near(area)

	return null


## O ponto está numa rua de cidade ou vila, ou a menos de `margin` metros dela.
func is_street(x: float, z: float, margin: float) -> bool:
	return street_layout(Vector2(x, z), margin) != null


## A planta do lugar que tem rua a menos de `margin` metros do ponto (null sem nenhuma).
func street_layout(point: Vector2, margin: float) -> WildsPlaceLayout:
	for place: WildsPlace in near(point.x, point.y):
		if place.layout != null and place.layout.streets.is_on_road(point.x, point.y, margin):
			return place.layout

	return null


## O gramado aparado do lugar que cobre o ponto (vazio onde a relva é a do campo).
func lawn_at(point: Vector2) -> Rect2:
	for place: WildsPlace in near(point.x, point.y):
		if place.layout != null and place.layout.lawn().has_point(point):
			return place.layout.lawn()

	return Rect2()


## O ponto mais perto de `point` com `radius` metros livres das peças do lugar dos bandidos que o
## cobre (o próprio ponto fora deles): onde um bando pode nascer sem cair dentro de pedra ou
## barraca.
func free_spot(point: Vector2, radius: float) -> Vector2:
	for place: WildsPlace in near(point.x, point.y):
		if place.layout is WildsOutlawLayout and place.clear().has_point(point):
			return (place.layout as WildsOutlawLayout).free_spot(point, radius)

	return point


## Fração da densidade normal de flora: 0 no chão limpo e no caminho gasto até um portão, 1 a
## FLORA_RING metros do chão limpo.
func flora_share(x: float, z: float) -> float:
	var nearest: float = INF
	var beside_path: float = 1.0

	for place: WildsPlace in near(x, z):
		nearest = minf(nearest, WildsPlace.distance_to_rect(place.bare(), x, z))

		if place.yard != null and place.yard.reach.has_point(Vector2(x, z)):
			beside_path = place.yard.flora_share(Vector2(x, z))

	return smoothstep(0.0, FLORA_RING, nearest) * beside_path


## Lugares cuja grade cobre o ponto.
func near(x: float, z: float) -> Array:
	return _cells.get(_cell_of(x, z), [])


## Distância do ponto ao chão limpo do lugar mais perto (INF se nenhum perto).
func distance_to_clear(x: float, z: float) -> float:
	var nearest: float = INF

	for place in near(x, z):
		nearest = minf(nearest, place.distance_to_clear(x, z))

	return nearest


## O retângulo inteiro cabe no chão limpo de um lugar, a `margin` metros além dele.
func covers_area(area: Rect2, margin: float) -> bool:
	return _places_near(area).any(
		func(place: WildsPlace) -> bool: return place.clear().grow(margin).encloses(area)
	)


## O retângulo inteiro cai onde nenhuma planta nasce.
func is_area_bare(area: Rect2) -> bool:
	return _places_near(area).any(
		func(place: WildsPlace) -> bool: return place.bare().encloses(area)
	)


func is_built(x: float, z: float) -> bool:
	return near(x, z).any(
		func(place: WildsPlace) -> bool:
			if place.distance_to_built(x, z) >= BUILT_MARGIN:
				return false

			return place.layout == null or place.layout.is_house_ground(Vector2(x, z))
	)


## O retângulo inteiro está sobre o miolo construído de um lugar.
func is_area_built(area: Rect2) -> bool:
	return _places_near(area).any(
		func(place: WildsPlace) -> bool:
			return (
				(place.layout == null or place.layout.is_solid_area(area))
				and place.built_rects().any(
					func(rect: Rect2) -> bool: return rect.grow(BUILT_MARGIN).encloses(area)
				)
			)
	)


## Os lugares que tocam o retângulo (pelo chão limpo).
func places_in(area: Rect2) -> Array[WildsPlace]:
	var found: Array[WildsPlace] = []

	for place in _places_near(area):
		if place.clear().intersects(area):
			found.append(place)

	return found


func _places_near(area: Rect2) -> Array:
	var found: Dictionary[WildsPlace, bool] = {}

	for cell in _cells_over(area):
		_collect(cell, found)

	return found.keys()


func _collect(cell: Vector2i, found: Dictionary[WildsPlace, bool]) -> void:
	for place: WildsPlace in _cells.get(cell, []):
		found[place] = true


static func _register(place: WildsPlace, cells: Dictionary[Vector2i, Array]) -> void:
	for cell in _cells_over(place.clear().grow(BLEND_REACH)):
		var members: Array = cells.get_or_add(cell, [])

		members.append(place)


static func _cells_over(area: Rect2) -> Array[Vector2i]:
	var first: Vector2i = _cell_of(area.position.x, area.position.y)
	var last: Vector2i = _cell_of(area.end.x, area.end.y)
	var span: Vector2i = last - first + Vector2i.ONE
	var cells: Array[Vector2i] = []

	for index in span.x * span.y:
		@warning_ignore("integer_division")
		cells.append(first + Vector2i(index % span.x, index / span.x))

	return cells


static func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## Altura = mediana do relevo no miolo (por patamar, se o relevo pede patamares); anel = quanto o
## desvio pede, e o chão limpo cobre o anel.
static func _measure(place: WildsPlace, ground_at: Callable) -> void:
	var heights: Array[float] = []
	var points: Array[Vector2] = []
	var deviation: float = 0.0
	var relief: float

	for index in SAMPLES * SAMPLES:
		@warning_ignore("integer_division")
		var unit: Vector2 = (
			Vector2(index % SAMPLES, index / SAMPLES) / (SAMPLES - 1) - Vector2(0.5, 0.5)
		)
		var point: Vector2 = place.center + unit * place.core_half * 2.0

		points.append(point)
		heights.append(ground_at.call(point.x, point.y))

	relief = heights.max() - heights.min()
	place.levels = PackedFloat32Array([_median(heights)])
	place.ramp = 0.0

	if place.step > 0.0:
		_step(place, points, heights)
	elif relief > TERRACE_RELIEF and place.layout == null:
		_terrace(place, points, heights, mini(ceili(relief / TERRACE_RELIEF), MAX_LEVELS))

	for index in heights.size():
		var floor_here: float = place.floor_at(points[index].x, points[index].y)

		deviation = maxf(deviation, absf(heights[index] - floor_here))

	place.ring = clampf(
		deviation * RING_PER_DEVIATION,
		place.ring,
		maxf(MAX_RING, place.clear_half - place.core_half)
	)
	place.clear_half = maxf(place.clear_half, place.core_half + place.ring)


## Quanto o relevo natural sobe em volta do lugar, contado do chão da beira daquele lado.
static func _look_for_hills(place: WildsPlace, ground_at: Callable) -> void:
	place.hills.resize(WildsPlace.HILL_WAYS)

	for index in WildsPlace.HILL_WAYS:
		var way: Vector2 = Vector2.from_angle(TAU * index / WildsPlace.HILL_WAYS)
		var spot: Vector2 = place.center + way * (place.core_half + WildsPlace.HILL_REACH)

		place.hills[index] = ground_at.call(spot.x, spot.y) - place.floor_at(spot.x, spot.y)


## Parte o miolo em `count` faixas ao longo do eixo em que o relevo mais sobe, cada uma na mediana
## das próprias amostras.
static func _terrace(
	place: WildsPlace, points: Array[Vector2], heights: Array[float], count: int
) -> void:
	var lean: Vector2 = Vector2.ZERO
	var strips: Array[Array] = []
	var strip_width: float = place.core_half * 2.0 / count
	var steepest: float = 0.0

	for index in heights.size():
		lean += (points[index] - place.center) * heights[index]

	place.terrace_axis = Vector2.RIGHT if absf(lean.x) > absf(lean.y) else Vector2.DOWN
	strips.resize(count)
	strips.assign(strips.map(func(_strip: Variant) -> Array: return []))

	for index in heights.size():
		var along: float = (points[index] - place.center).dot(place.terrace_axis)
		var strip: int = clampi(floori((along + place.core_half) / strip_width), 0, count - 1)

		strips[strip].append(heights[index])

	place.levels = PackedFloat32Array(strips.map(_median))

	for edge in range(1, count):
		steepest = maxf(steepest, absf(place.levels[edge] - place.levels[edge - 1]))

	place.ramp = clampf(steepest * RAMP_PER_METER, MIN_RAMP, strip_width * MAX_RAMP_SHARE)


## A masmorra em dois patamares: a diferença é a da planta dela, e a altura, a que menos corta e
## aterra o relevo.
static func _step(place: WildsPlace, points: Array[Vector2], heights: Array[float]) -> void:
	var leveled: Array = range(heights.size()).map(
		func(index: int) -> float:
			var is_south: bool = points[index].y > place.center.y

			return heights[index] - (place.step if is_south else 0.0)
	)
	var low: float = _median(leveled)

	place.terrace_axis = Vector2.DOWN
	place.levels = PackedFloat32Array([low, low + place.step])
	place.ramp = STEP_RAMP


static func _median(values: Array) -> float:
	var sorted: Array = values.duplicate()

	sorted.sort()
	@warning_ignore("integer_division")
	return sorted[sorted.size() / 2]
