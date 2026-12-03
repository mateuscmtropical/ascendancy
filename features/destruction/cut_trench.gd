class_name CutTrench
extends RefCounted
## O talho que o corte (Impact em linha) abre num chão de mapa de alturas: só onde a lâmina entra no
## chão, e só no chão que sobe acima de onde ela saiu (encosta). Lá dentro tudo o que fica acima do
## fio vai embora, e o fundo desce mais no meio da faixa do que nas beiradas (um vinco, não um
## degrau). Fora da faixa e no chão que fica abaixo do fio, nada muda. Só conta: quem cava é o
## WildsScarGround.

## Quanto o fundo do talho fica abaixo do fio da lâmina: no meio da faixa e nas beiradas.
const CENTER_DEPTH: float = 1.8
const EDGE_DEPTH: float = 0.4
## Lâmina mais em pé que isto (cosseno entre o rumo e o lado, na horizontal) corta numa faixa da
## grossura dela.
const UPRIGHT_LIMIT: float = 0.05
## Passo (m) com que se procura, ao longo da lâmina, chão acima do fio.
const PROBE_STEP: float = 2.0


## Retângulo (x, z do mundo) que a lâmina cobre, com a grossura dela em volta.
static func footprint(impact: Impact) -> Rect2:
	var side: Vector3 = impact.side_axis() * impact.half_width
	var reach: Vector3 = impact.direction * impact.length
	var corners: PackedVector3Array = [
		impact.origin - side, impact.origin + side, impact.origin + reach - side
	]
	var area: Rect2 = Rect2(Vector2(corners[0].x, corners[0].z), Vector2.ZERO)

	corners.append(impact.origin + reach + side)

	for corner in corners:
		area = area.expand(Vector2(corner.x, corner.z))

	return area.grow(impact.radius)


## Altura (y do mundo) do fundo do talho embaixo de point (x, z do mundo); INF onde a lâmina não
## passa por cima.
static func floor_at(impact: Impact, point: Vector2) -> float:
	var blade: Vector2 = blade_at(impact, point)

	return blade.x - blade.y


## A lâmina em cima de point (x, z do mundo): altura do fio (y do mundo) e quanto o fundo do talho
## desce abaixo dele ali; x = INF onde ela não passa.
static func blade_at(impact: Impact, point: Vector2) -> Vector2:
	var reach: Vector2 = Vector2(impact.direction.x, impact.direction.z)
	var side_axis: Vector3 = impact.side_axis()
	var side: Vector2 = Vector2(side_axis.x, side_axis.z)
	var offset: Vector2 = point - Vector2(impact.origin.x, impact.origin.z)
	var turn: float = reach.cross(side)
	var along: float
	var across: float

	if absf(turn) < UPRIGHT_LIMIT:
		return _upright_blade(impact, offset)

	along = offset.cross(side) / turn
	across = reach.cross(offset) / turn

	if along < 0.0 or along > impact.length or absf(across) > impact.half_width:
		return Vector2(INF, 0.0)

	return Vector2(
		impact.origin.y + impact.direction.y * along + side_axis.y * across,
		_depth_at(across / impact.half_width)
	)


## Onde o chão ground_height (y do mundo) em point vira talho: a lâmina passa abaixo dele e ele sobe
## acima de onde o golpe inteiro (whole) saiu. Devolve a altura nova (a mesma fora do talho).
static func dug_height(
	impact: Impact, whole: Impact, point: Vector2, ground_height: float
) -> float:
	var blade: Vector2 = blade_at(impact, point)

	if ground_height <= whole.origin.y or blade.x >= ground_height:
		return ground_height

	return blade.x - blade.y


## Se, em algum ponto da linha da lâmina, o chão (ground: Vector3 -> y do mundo) fica acima do fio
## e de onde ela saiu: só aí vale abrir chão de cratera para o talho.
static func bites(impact: Impact, ground: Callable) -> bool:
	var probes: int = ceili(impact.length / PROBE_STEP) + 1

	for probe in probes:
		var along: float = minf(probe * PROBE_STEP, impact.length)
		var spot: Vector3 = impact.origin + impact.direction * along
		var height: float = ground.call(spot)

		if not is_nan(height) and height > maxf(spot.y, impact.origin.y):
			return true

	return false


## Lâmina em pé: a faixa é a grossura dela em volta da linha, e o fio é a ponta de baixo.
static func _upright_blade(impact: Impact, offset: Vector2) -> Vector2:
	var reach: Vector2 = Vector2(impact.direction.x, impact.direction.z)
	var flat_length: float = reach.length()
	var along: float = offset.dot(reach) / maxf(flat_length * flat_length, 0.0001)
	var across: float = absf(offset.cross(reach)) / maxf(flat_length, 0.0001)

	if along < 0.0 or along > impact.length or across > impact.radius:
		return Vector2(INF, 0.0)

	return Vector2(
		(
			impact.origin.y
			+ impact.direction.y * along
			- absf(impact.side_axis().y) * impact.half_width
		),
		CENTER_DEPTH
	)


## Quanto o fundo desce abaixo do fio em share (-1 a 1 da meia largura).
static func _depth_at(share: float) -> float:
	return lerpf(EDGE_DEPTH, CENTER_DEPTH, 1.0 - share * share)
