class_name CutTrench
extends RefCounted
## O talho que o corte (Impact em linha) abre num chão de mapa de alturas, só onde a lâmina entra
## no chão. No chão que sobe acima de onde ela saiu (encosta) tudo o que fica acima do fio vai
## embora, e o fundo desce mais no meio da faixa do que nas beiradas (um vinco, não um degrau); as
## paredes são de rocha quebrada, inclinadas. Onde a lâmina só atravessa a superfície (um risco
## puxado para o chão à frente), abre uma vala estreita em cima da linha em que o plano dela
## encontra o chão, a mesma que o jogador riscou na tela. Fora da faixa e no chão longe do plano,
## nada muda. Só conta: quem cava é o WildsScarGround.

## Quanto o fundo do talho fica abaixo do fio da lâmina: no meio da faixa e nas beiradas.
const CENTER_DEPTH: float = 1.8
const EDGE_DEPTH: float = 0.4
## Lâmina mais em pé que isto (cosseno entre o rumo e o lado, na horizontal) corta numa faixa da
## grossura dela.
const UPRIGHT_LIMIT: float = 0.05
## As paredes ocupam no máximo esta parte da meia largura (o resto é fundo) e entortam até esta
## fração para lá e para cá.
const WALL_SHARE: float = 0.6
const WALL_ROUGHNESS: float = 0.35
## Passo (m) com que se procura, ao longo da lâmina, chão acima do fio.
const PROBE_STEP: float = 2.0
## Só o corte que corre deitado (seno da descida das lâminas dele, na média, até isto) leva embora
## a encosta acima do fio. O que desce para o morro levava tudo o que fica acima do plano dele até o
## fim: um cânion de dezenas de metros. Ele abre só a vala onde atravessa o chão. A média vale para
## o risco inteiro: um zigue-zague no morro não sai metade talho, metade vala.
const LEVEL_PITCH: float = 0.1
## A vala vai até isto para cada lado da linha em que a lâmina cruza o chão, medido no chão: lâmina
## quase deitada cruza o chão de raspão, e a grossura dela viraria uma vala de muitos metros.
const SLIT_REACH: float = 1.2
## Lâmina deitada rente ao chão não abre vala (quem cava ali é a encosta acima do fio).
const MIN_SLIT_BAND: float = 0.05
## A procura corre no meio da lâmina e nas duas beiradas dela (inclinada, só um lado toca o chão).
const PROBE_LINES: PackedFloat32Array = [0.0, -1.0, 1.0]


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
	return _blade_along(impact, impact.side_axis(), point)


## blade_at com o eixo de lado da lâmina (Impact.side_axis) já contado.
static func _blade_along(impact: Impact, side_axis: Vector3, point: Vector2) -> Vector2:
	var reach: Vector2 = Vector2(impact.direction.x, impact.direction.z)
	var side: Vector2 = Vector2(side_axis.x, side_axis.z)
	var offset: Vector2 = point - Vector2(impact.origin.x, impact.origin.z)
	var turn: float = reach.cross(side)
	var along: float
	var across: float

	if absf(turn) < UPRIGHT_LIMIT:
		return _upright_blade(impact, side_axis, offset)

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
## roughness (-1 a 1) entorta a parede.
static func dug_height(
	impact: Impact, whole: Impact, point: Vector2, ground_height: float, roughness: float = 0.0
) -> float:
	return dug_by(TrenchBlade.new(impact, whole), point, ground_height, roughness)


## dug_height para muitas amostras do mesmo trecho: blade leva pronto o que não muda de uma amostra
## para outra.
static func dug_by(
	blade: TrenchBlade, point: Vector2, ground_height: float, roughness: float = 0.0
) -> float:
	var over: Vector2 = _blade_along(blade.impact, blade.side_axis, point)
	var depth: float = ground_height - over.x + over.y
	# A altura dada menos o que a vala desce, e não a altura que volta de um Vector3: essa vem
	# arredondada, e o chão que a lâmina nem toca saía "cavado" um décimo de mícron e queimado.
	var slit: float = (
		ground_height - _slit_depth_of(blade, Vector3(point.x, ground_height, point.y))
	)
	var wall: float

	if ground_height <= blade.whole.origin.y or over.x >= ground_height:
		return slit

	if not blade.carves_slope:
		return slit

	wall = minf(depth / CraterProfile.CLIFF_SLOPE, blade.wall_limit)
	wall *= 1.0 + roughness * WALL_ROUGHNESS

	return minf(
		slit, ground_height - depth * clampf(_edge_distance(blade.whole, point) / wall, 0.0, 1.0)
	)


## A vala onde o plano da lâmina atravessa o chão em ground (ponto da superfície, no mundo): funda
## (CENTER_DEPTH) em cima da linha em que os dois se cruzam, rasa até a grossura da lâmina
## (Impact.radius) ou SLIT_REACH no chão para cada lado dela. Devolve a altura nova (a mesma longe
## do plano ou fora da lâmina).
static func slit_height(impact: Impact, ground: Vector3) -> float:
	return ground.y - slit_depth(impact, ground)


## Quanto a vala de slit_height desce em ground: zero longe do plano ou fora da lâmina.
static func slit_depth(impact: Impact, ground: Vector3) -> float:
	return _slit_depth_of(TrenchBlade.new(impact, impact), ground)


## Meia grossura da vala para fora do plano plane da lâmina de impact: a grossura dela, ou
## SLIT_REACH medido no chão quando ela o cruza de raspão.
static func slit_band(impact: Impact, plane: Plane) -> float:
	var steepness: float = Vector2(plane.normal.x, plane.normal.z).length()

	return maxf(minf(impact.radius, steepness * SLIT_REACH), MIN_SLIT_BAND)


## Até onde a parede do talho do golpe whole vai para dentro da faixa dele.
static func wall_limit(whole: Impact) -> float:
	return _half_strip(whole) * WALL_SHARE


static func _slit_depth_of(blade: TrenchBlade, ground: Vector3) -> float:
	var impact: Impact = blade.impact
	var offset: Vector3 = ground - impact.origin
	var along: float = offset.dot(impact.direction)
	var across: float = offset.dot(blade.side_axis)
	var gap: float = blade.plane.distance_to(ground) / blade.slit_band

	if along < 0.0 or along > impact.length or absf(across) > impact.half_width:
		return 0.0

	if absf(gap) >= 1.0:
		return 0.0

	return CENTER_DEPTH * (1.0 - gap * gap)


## O corte leva embora o chão debaixo de foot (o pé de uma planta, no mundo)?
static func undermines(impact: Impact, foot: Vector3) -> bool:
	var whole: Impact = impact.whole if impact.whole != null else impact
	var blade: Vector2 = blade_at(impact, Vector2(foot.x, foot.z))

	return foot.y > whole.origin.y and blade.x < foot.y and carves_slope(impact)


## O corte de que impact é um trecho corre deitado (leva a encosta acima do fio) ou desce para o
## chão (só abre a vala)? Conta todas as lâminas do risco (Impact.parts) ou só a inteira.
static func carves_slope(impact: Impact) -> bool:
	var whole: Impact = impact.whole if impact.whole != null else impact
	var blades: Array[Impact] = [whole]
	var pitch: float = 0.0

	if not impact.parts.is_empty():
		blades = impact.parts

	for blade in blades:
		pitch += absf(blade.direction.y)

	return pitch / blades.size() <= LEVEL_PITCH


## Se, em algum ponto do meio ou das beiradas da lâmina, o chão (ground: Vector3 -> y do mundo)
## chega até a grossura dela embaixo do fio: só aí vale abrir chão de cratera para o talho.
static func bites(impact: Impact, ground: Callable) -> bool:
	var probes_per_line: int = ceili(impact.length / PROBE_STEP) + 1
	var side: Vector3 = impact.side_axis() * impact.half_width

	for probe in probes_per_line * PROBE_LINES.size():
		var row: float = floorf(float(probe) / PROBE_LINES.size())
		var along: float = minf(row * PROBE_STEP, impact.length)
		var line: float = PROBE_LINES[probe % PROBE_LINES.size()]
		var spot: Vector3 = impact.origin + impact.direction * along + side * line
		var height: float = ground.call(spot)

		if not is_nan(height) and height > spot.y - impact.radius:
			return true

	return false


## Meia largura da faixa, vista de cima.
static func _half_strip(impact: Impact) -> float:
	var side_axis: Vector3 = impact.side_axis()
	var flat: float = Vector2(side_axis.x, side_axis.z).length()

	return maxf(impact.half_width * flat, impact.radius)


## Quanto point, dentro da faixa, está longe da beirada dela (os lados e o fim da lâmina).
static func _edge_distance(impact: Impact, point: Vector2) -> float:
	var reach: Vector2 = Vector2(impact.direction.x, impact.direction.z)
	var offset: Vector2 = point - Vector2(impact.origin.x, impact.origin.z)
	var across: float = absf(offset.cross(reach.normalized()))
	var ahead: float = reach.length() * impact.length - offset.dot(reach.normalized())

	return maxf(minf(_half_strip(impact) - across, ahead), 0.0)


## Lâmina em pé: a faixa é a grossura dela em volta da linha, e o fio é a ponta de baixo.
static func _upright_blade(impact: Impact, side_axis: Vector3, offset: Vector2) -> Vector2:
	var reach: Vector2 = Vector2(impact.direction.x, impact.direction.z)
	var flat_length: float = reach.length()
	var along: float = offset.dot(reach) / maxf(flat_length * flat_length, 0.0001)
	var across: float = absf(offset.cross(reach)) / maxf(flat_length, 0.0001)

	if along < 0.0 or along > impact.length or across > impact.radius:
		return Vector2(INF, 0.0)

	return Vector2(
		impact.origin.y + impact.direction.y * along - absf(side_axis.y) * impact.half_width,
		CENTER_DEPTH
	)


## Quanto o fundo desce abaixo do fio em share (-1 a 1 da meia largura).
static func _depth_at(share: float) -> float:
	return lerpf(EDGE_DEPTH, CENTER_DEPTH, 1.0 - share * share)
