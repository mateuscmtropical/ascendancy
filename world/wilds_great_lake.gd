class_name WildsGreatLake
extends RefCounted
## O lago grande do andar 1, desenhado pelo dono (world/floors/floor1_layout.json): um círculo de
## RADIUS metros com a ilha do mini chefe no meio. A água fica num nível só, um pouco abaixo do
## ponto mais baixo da margem (assim nunca transborda pela borda); o chão lá dentro desce em rampa
## de praia até DEPTH abaixo dela, e a ilha sobe ISLAND_HEIGHT acima. Só corta o terreno (nunca
## levanta fora da ilha), e fora da margem o corte se desfaz em SHORE_REACH. A superfície em
## cada pedaço é o pedaço do círculo que cai nele.

const CENTER: Vector2 = Vector2(170.0, 4090.0)
const RADIUS: float = 760.0
const ISLAND_RADIUS: float = 130.0
const ISLAND_HEIGHT: float = 4.0
const DEPTH: float = 6.0
## Rampa da ilha para dentro da água, em metros de descida por metro andado: funda logo, sem degrau.
const ISLAND_SLOPE: float = 0.3
const ISLAND_SKIRT: float = 25.0
## Rampa da praia: metros de altura por metro andado para fora da água.
const SHORE_SLOPE: float = 0.08
## Da margem até isto para fora o chão cortado volta aos poucos ao natural (sem degrau no fim).
const SHORE_REACH: float = 200.0
const RIM_SAMPLES: int = 64
const WATER_BELOW_RIM: float = 0.6
## Lados do círculo da superfície.
const SURFACE_SIDES: int = 96

## Sem árvore nem pedra: do ponto x, y ao z, w, a tantos metros. O caminho da parada ao trapiche, o
## pé dos trapiches, o vão em que o cesto do elo passa baixo e o pé da escada dele (DrownedLink).
const KEPT: Array[Vector4] = [
	Vector4(176.0, 3206.0, 176.0, 3322.0),
	Vector4(176.0, 3978.0, 176.0, 3992.0),
	Vector4(208.0, 4060.0, 186.0, 3981.0),
	Vector4(246.0, 4112.0, 246.0, 4112.5),
	Vector4(215.0, 4125.0, 212.0, 4127.0),
]
const KEPT_REACH: Array[float] = [2.6, 5.0, 4.0, 10.5, 6.5]

var water: float = 0.0


## ground_at: (x, z) -> altura do chão sem o lago, para achar a margem mais baixa.
func _init(ground_at: Callable) -> void:
	var lowest: float = INF

	for sample in RIM_SAMPLES:
		var rim: Vector2 = CENTER + Vector2.from_angle(TAU * sample / RIM_SAMPLES) * RADIUS

		lowest = minf(lowest, ground_at.call(rim.x, rim.y))

	water = lowest - WATER_BELOW_RIM


## O chão com o lago: ground cortado pela rampa da praia e pelo fundo; a ilha por cima.
func carve(point: Vector2, ground: float) -> float:
	var distance: float = point.distance_to(CENTER)
	var shore: float
	var island: float

	if distance > RADIUS + SHORE_REACH:
		return ground

	shore = maxf(water + (distance - RADIUS) * SHORE_SLOPE, water - DEPTH)
	island = water + ISLAND_HEIGHT * smoothstep(ISLAND_RADIUS, ISLAND_RADIUS * 0.4, distance)

	if distance < ISLAND_RADIUS:
		return island

	shore = maxf(shore, water - (distance - ISLAND_RADIUS) * ISLAND_SLOPE)

	return lerpf(minf(ground, shore), ground, smoothstep(RADIUS, RADIUS + SHORE_REACH, distance))


func is_by_the_island(point: Vector2) -> bool:
	return point.distance_to(CENTER) < ISLAND_RADIUS + ISLAND_SKIRT


## Nível da água no ponto, ou WildsRivers.NO_WATER fora do círculo.
func water_level(point: Vector2) -> float:
	return water if point.distance_to(CENTER) < RADIUS else WildsRivers.NO_WATER


static func is_kept(x: float, z: float, margin: float) -> bool:
	var spot: Vector2 = Vector2(x, z)

	for index in KEPT.size():
		var line: Vector4 = KEPT[index]
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(
			spot, Vector2(line.x, line.y), Vector2(line.z, line.w)
		)

		if near.distance_to(spot) < KEPT_REACH[index] + margin:
			return true

	return false


## Triângulos (pontos de três em três, no mundo) da superfície que caem dentro de area.
func surface_in(area: Rect2) -> PackedVector2Array:
	var dry: Rect2 = BossGround.dry_in(area)
	var triangles: PackedVector2Array = PackedVector2Array()

	if not dry.has_area():
		return _surface_of(area)

	# Em volta do buraco: a faixa do norte, a do sul e as duas dos lados.
	for part: Rect2 in [
		Rect2(area.position, Vector2(area.size.x, dry.position.y - area.position.y)),
		Rect2(area.position.x, dry.end.y, area.size.x, area.end.y - dry.end.y),
		Rect2(area.position.x, dry.position.y, dry.position.x - area.position.x, dry.size.y),
		Rect2(dry.end.x, dry.position.y, area.end.x - dry.end.x, dry.size.y),
	]:
		if part.has_area():
			triangles.append_array(_surface_of(part))

	return triangles


func _surface_of(area: Rect2) -> PackedVector2Array:
	var nearest: Vector2 = CENTER.clamp(area.position, area.end)
	var circle: PackedVector2Array = PackedVector2Array()
	var square: PackedVector2Array = PackedVector2Array(
		[
			area.position,
			Vector2(area.end.x, area.position.y),
			area.end,
			Vector2(area.position.x, area.end.y)
		]
	)
	var triangles: PackedVector2Array = PackedVector2Array()

	if nearest.distance_to(CENTER) >= RADIUS:
		return triangles

	for side in SURFACE_SIDES:
		circle.append(CENTER + Vector2.from_angle(TAU * side / SURFACE_SIDES) * RADIUS)

	for piece in Geometry2D.intersect_polygons(square, circle):
		_append_triangles(piece, triangles)

	return triangles


## Cada triângulo no mesmo giro dos lagos pequenos (WildsChunkBuilder._add_lake: ângulo crescendo).
static func _append_triangles(polygon: PackedVector2Array, triangles: PackedVector2Array) -> void:
	var corners: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)

	for first in range(0, corners.size(), 3):
		var a: Vector2 = polygon[corners[first]]
		var b: Vector2 = polygon[corners[first + 1]]
		var c: Vector2 = polygon[corners[first + 2]]

		triangles.append_array([a, b, c] if (b - a).cross(c - a) > 0.0 else [a, c, b])
