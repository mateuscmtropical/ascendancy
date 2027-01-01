class_name WornYard
extends RefCounted
## O chão diante de um portão por onde muita gente passou: terra nua que estreita até virar trilha
## e some no campo, e a relva que volta aos poucos dos dois lados, em moitas de altura desigual:
## rala e rasteira na beira, alta no pé dos muros, onde ninguém pisa, com falhas e ervas soltas na
## terra. A cor do chão muda de vértice em vértice (2 m) e por isso não desenha beira nenhuma: quem
## a desenha é a relva, tufo a tufo (tuft_height). Só lê depois de feito: pode ser chamado de
## qualquer thread. Números do Claude.

## Camadas do ruído: cada uma lê o seu pedaço dele.
enum Layer { BEND, FRAY, CLUMP, FIELD, BALD, WEED, SOIL }

## Até onde o pátio manda na relva, contado do portão, e a faixa em que a desigualdade dela vai
## dando lugar ao campo comum (m).
const REACH: float = 82.0
const WILD: Vector2 = Vector2(48.0, 80.0)
## Tamanho de cada camada do ruído (m) e quantos metros as duas primeiras levam a beira.
const SIZES: Dictionary[Layer, float] = {
	Layer.BEND: 9.0,
	Layer.FRAY: 2.8,
	Layer.CLUMP: 1.5,
	Layer.FIELD: 6.5,
	Layer.BALD: 4.2,
	Layer.WEED: 3.0,
	Layer.SOIL: 5.5,
}
const BEND: float = 3.4
const FRAY: float = 1.5
## Metros fora da terra batida (negativo dentro dela) entre os quais: o chão pintado passa de terra
## a relva; o tufo passa de nunca a sempre; e a altura dele passa de LOW a inteira.
const SOIL_EDGE: Vector2 = Vector2(-1.6, 1.4)
const SPROUT_EDGE: Vector2 = Vector2(-1.2, 2.0)
const GROWTH_EDGE: Vector2 = Vector2(-0.6, 5.0)
const LOW: float = 0.26
## Quanto sobra da altura da relva debaixo de uma armadura caída.
const FLAT: float = 0.3
## Relva baixa com moitas altas espalhadas: quanto da altura comum tem uma e outra, e de que ruído
## a que ruído se passa dela para elas. Um tufo sozinho vai de SINGLE.x a SINGLE.y da moita dele.
const CLUMP_HEIGHT: Vector2 = Vector2(0.42, 1.95)
const CLUMP_RANGE: Vector2 = Vector2(-0.4, 0.62)
const SINGLE: Vector2 = Vector2(0.68, 1.25)
## Falhas da relva: o ruído em que começam e em que já são terra, e quanto do chão aparece nelas.
const BALD: Vector2 = Vector2(0.2, 0.48)
const BALD_SOIL: float = 0.55
const BALD_LEFT: float = 0.22
## As clareiras de areia do campo (WornGround) aqui são terra do pátio, e a relva as invade.
const WORN_LEFT: float = 0.16
## Ervas que nascem na terra pisada: que parte das casas tem uma, fora e dentro das manchas delas.
const WEEDS: Vector2 = Vector2(0.015, 0.2)
const WEED_HEIGHT: Vector2 = Vector2(0.24, 0.55)
## Da pedra: onde nada nasce, até onde o mato é mais alto por ninguém pisar, e quanto.
const WALL_GAP: float = 0.55
const SHELTER: Vector2 = Vector2(0.7, 2.6)
const SHELTER_CHANCE: float = 0.62
const SHELTER_HEIGHT: float = 0.8
## O pé do muro é terra até aqui, mais ou menos WALL_FRAY, e some em WALL_FADE.
const WALL_FOOT: float = 0.9
const WALL_FRAY: float = 1.1
const WALL_FADE: float = 1.8
## Diante da porta até esta distância e este tanto para cada lado, nem no pé da pedra nasce mato.
const THRESHOLD: Vector2 = Vector2(8.0, 3.4)
## Árvore e arbusto só a partir desta distância da terra batida, e sem falha depois da segunda.
const CLEAR: Vector2 = Vector2(2.0, 7.0)
const DRY_SOIL: Color = Color(0.42, 0.37, 0.305)
const DAMP_SOIL: Color = Color(0.31, 0.275, 0.23)
const MOSSY_SOIL: Color = Color(0.33, 0.36, 0.23)
## A relva perto do castelo é mais seca, em manchas, até estes metros do portão.
const DRY_GRASS: Color = Color(0.5, 0.55, 0.25)
const DRY_REACH: Vector2 = Vector2(6.0, 64.0)

static var _noise: FastNoiseLite = _make_noise()

var gate: Vector2
## O caminho, no mundo: x, z e metade da largura da terra (negativa = ele já sumiu).
var path: Array[Vector3] = []
## Os pisos e muros, e as torres redondas (x, z, raio).
var stones: Array[Rect2] = []
var towers: Array[Vector3] = []
## Onde alguém caiu em cima da relva (x, z, raio).
var beds: Array[Vector3] = []
var reach: Rect2

## Os trechos do caminho que valem para esta cópia (near).
var _legs: PackedInt32Array = PackedInt32Array()


## Tudo no mundo: x, z e, conforme a lista, a meia largura da terra, o raio da torre ou o do capim
## amassado.
static func make(
	walked: Array[Vector3],
	round_towers: Array[Vector3],
	lain_on: Array[Vector3],
	built: Array[Rect2]
) -> WornYard:
	var yard: WornYard = WornYard.new()

	yard.path = walked
	yard.towers = round_towers
	yard.beds = lain_on
	yard.gate = Vector2(walked[0].x, walked[0].y)
	yard.reach = Rect2(yard.gate, Vector2.ZERO).grow(REACH)
	yard._legs = PackedInt32Array(range(walked.size() - 1))
	yard._keep_stones(built, yard.reach)

	for leg in yard._legs:
		yard.reach = yard.reach.merge(yard._leg_area(leg))

	return yard


## O pátio com só o que alcança area, para perguntar por muitos pontos dela (null fora dele).
func near(area: Rect2) -> WornYard:
	var part: WornYard = WornYard.new()

	if not reach.intersects(area):
		return null

	part.gate = gate
	part.path = path
	part.towers = towers
	part.beds = beds
	part.reach = reach
	part._keep_stones(stones, area)

	for leg in _legs:
		if _leg_area(leg).intersects(area):
			part._legs.append(leg)

	return part


## Quanto do chão é terra: 0 na relva, 1 no meio do caminho.
func share_at(point: Vector2) -> float:
	var trodden: float = 1.0 - smoothstep(SOIL_EDGE.x, SOIL_EDGE.y, edge_at(point))
	var wall: float = wall_distance(point) - WALL_FOOT + _rough(point, Layer.FRAY) * WALL_FRAY
	var foot: float = 1.0 - smoothstep(0.0, WALL_FADE, wall)

	var wildness: float = wildness_at(point)
	var bald: float = _baldness(point, wildness) * BALD_SOIL

	return maxf(maxf(trodden, foot), maxf(bald, WornGround.share(point.x, point.y) * wildness))


## O alfa da cor do chão (WildsChunkBuilder.ground_color) naquele ponto vem só da terra daqui, e não
## de areia ou de outra terra, onde a relva não nasce.
func is_own_soil(point: Vector2, alpha: float) -> bool:
	return alpha <= share_at(point) * WildsChunkBuilder.PACKED_EARTH_ALPHA + 0.01


## A cor da terra no ponto: seca, úmida ou com limo, em manchas.
func soil_at(point: Vector2) -> Color:
	var damp: float = smoothstep(-0.35, 0.4, _rough(point, Layer.SOIL))
	var moss: float = smoothstep(0.1, 0.55, _rough(point, Layer.WEED))
	var beaten: float = 1.0 - smoothstep(-3.0, 0.0, edge_at(point))

	return DRY_SOIL.lerp(DAMP_SOIL, damp).lerp(MOSSY_SOIL, moss * (1.0 - beaten) * 0.7)


## A cor da relva no ponto, a partir da do campo: o ladrilho lê a dos quatro cantos dele.
func grass_at(point: Vector2, meadow: Color) -> Color:
	var near_gate: float = 1.0 - smoothstep(DRY_REACH.x, DRY_REACH.y, point.distance_to(gate))
	var dryness: float = smoothstep(-0.5, 0.45, _rough(point * 0.3, Layer.SOIL))

	return meadow.lerp(DRY_GRASS, near_gate * lerpf(0.25, 1.0, dryness))


## Por quanto multiplicar a altura do tufo daquele ponto (0 = não nasce). draw: o sorteio dele.
func tuft_height(point: Vector2, draw: float) -> float:
	var wall: float = wall_distance(point)
	var shelter: float = 1.0 - smoothstep(SHELTER.x, SHELTER.y, wall)
	var wildness: float = wildness_at(point)
	# Dois sorteios novos tirados do dele: o dele já escolhe o giro e o tamanho no shader.
	var luck: float = fposmod(draw * 1021.0, 1.0)
	var single: float = lerpf(SINGLE.x, SINGLE.y, fposmod(draw * 7919.0, 1.0))
	var edge: float
	var sprout: float
	var height: float

	if wall < WALL_GAP or (shelter > 0.0 and _is_threshold(point)):
		return 0.0

	edge = edge_at(point)
	sprout = smoothstep(SPROUT_EDGE.x, SPROUT_EDGE.y, edge)
	sprout *= lerpf(1.0, BALD_LEFT, _baldness(point, wildness))
	sprout *= lerpf(1.0, WORN_LEFT, WornGround.share(point.x, point.y))

	if luck >= maxf(sprout, shelter * SHELTER_CHANCE):
		return _weed_height(point, luck, single)

	height = lerpf(LOW, 1.0, smoothstep(GROWTH_EDGE.x, GROWTH_EDGE.y, edge))
	height = maxf(height, shelter * SHELTER_HEIGHT) * (1.0 + shelter * 0.3)

	return height * lerpf(1.0, _clump_at(point) * single, wildness) * _lain_on(point)


## Quanto da mata cresce no ponto: nada na terra batida nem colado nela.
func flora_share(point: Vector2) -> float:
	return smoothstep(CLEAR.x, CLEAR.y, edge_at(point))


## Metros do ponto à beira da terra batida, que vai e vem (negativo dentro; INF longe do caminho).
func edge_at(point: Vector2) -> float:
	var nearest: float = INF

	for leg in _legs:
		nearest = minf(nearest, _away_from_leg(point, path[leg], path[leg + 1]))

	return nearest + _rough(point, Layer.BEND) * BEND + _rough(point, Layer.FRAY) * FRAY


## Metros do ponto à pedra mais perto (INF sem nenhuma por perto).
func wall_distance(point: Vector2) -> float:
	var nearest: float = INF

	for rect in stones:
		nearest = minf(nearest, WildsPlace.distance_to_rect(rect, point.x, point.y))

	for tower in towers:
		nearest = minf(nearest, point.distance_to(Vector2(tower.x, tower.y)) - tower.z)

	return nearest


## 1 onde a relva é toda desigual, 0 onde ela já é a do campo.
func wildness_at(point: Vector2) -> float:
	return 1.0 - smoothstep(WILD.x, WILD.y, point.distance_to(gate))


func _baldness(point: Vector2, wildness: float) -> float:
	if wildness <= 0.0:
		return 0.0

	return smoothstep(BALD.x, BALD.y, _rough(point, Layer.BALD)) * wildness


## O que resta da altura da relva debaixo e em volta de quem caiu nela.
func _lain_on(point: Vector2) -> float:
	var left: float = 1.0

	for bed in beds:
		var away: float = point.distance_to(Vector2(bed.x, bed.y)) / bed.z

		left = minf(left, lerpf(FLAT, 1.0, smoothstep(0.6, 1.3, away)))

	return left


## Quanto a moita do ponto passa da altura comum, ou fica abaixo dela.
func _clump_at(point: Vector2) -> float:
	var swell: float = _rough(point, Layer.CLUMP) * 0.6 + _rough(point, Layer.FIELD) * 0.6

	return lerpf(CLUMP_HEIGHT.x, CLUMP_HEIGHT.y, smoothstep(CLUMP_RANGE.x, CLUMP_RANGE.y, swell))


## As ervas que furam a terra pisada, em manchas.
func _weed_height(point: Vector2, luck: float, single: float) -> float:
	var patch: float = smoothstep(0.1, 0.5, _rough(point, Layer.WEED))

	if luck < 1.0 - lerpf(WEEDS.x, WEEDS.y, patch):
		return 0.0

	return lerpf(WEED_HEIGHT.x, WEED_HEIGHT.y, patch) * single


func _is_threshold(point: Vector2) -> bool:
	var away: Vector2 = (point - gate).abs()

	return away.x < THRESHOLD.x and away.y < THRESHOLD.y


func _keep_stones(all: Array[Rect2], area: Rect2) -> void:
	var wide: Rect2 = area.grow(SHELTER.y + WALL_FADE)

	stones.assign(all.filter(wide.intersects))


## Até onde um trecho do caminho muda a relva.
func _leg_area(leg: int) -> Rect2:
	var start: Vector3 = path[leg]
	var end: Vector3 = path[leg + 1]
	var widest: float = maxf(start.z, end.z)
	var area: Rect2 = Rect2(Vector2(start.x, start.y), Vector2.ZERO)

	return area.expand(Vector2(end.x, end.y)).grow(widest + GROWTH_EDGE.y + BEND + FRAY)


static func _away_from_leg(point: Vector2, start: Vector3, end: Vector3) -> float:
	var first: Vector2 = Vector2(start.x, start.y)
	var line: Vector2 = Vector2(end.x, end.y) - first
	var along: float = clampf((point - first).dot(line) / line.length_squared(), 0.0, 1.0)

	return point.distance_to(first + line * along) - lerpf(start.z, end.z, along)


static func _rough(point: Vector2, layer: Layer) -> float:
	var size: float = SIZES[layer]

	return _noise.get_noise_2d(point.x / size + layer * 41.0, point.y / size)


static func _make_noise() -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 1313
	noise.frequency = 1.0
	noise.fractal_octaves = 2

	return noise
