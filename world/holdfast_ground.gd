class_name HoldfastGround
extends RefCounted
## O chão de Holdfast: a árvore colossal que cresceu por dentro de um elo da Corrente, no vale
## vazio ao sul da estrada do norte. Um monte com um patamar em volta, onde mora a vila; a leste
## um córrego nasce no alto, cai na garganta e enche a lagoa; do outro lado, um morro que a ponte
## de raiz alcança. Metros a partir do pé da árvore: x para leste, y para o sul. Conta pura de
## (x, z), pronta quando a classe carrega: as threads do mundo só leem. Números do Claude, o dono
## não escolheu nenhum.

## O pé da árvore no mundo.
const TREE: Vector2 = Vector2(-720.0, -2262.0)
## Até onde o chão muda, e a folga em que nenhum rio sorteado passa.
const REACH: float = 270.0
const TOP: float = 44.0
const TERRACE: float = 37.5
## Raios do monte: o alto, a volta da vila (de, até) e onde ele acaba.
const TOP_RADIUS: float = 27.0
const TERRACE_FROM: float = 41.0
const TERRACE_TO: float = 70.0
const FOOT: float = 128.0
## O morro do outro lado da garganta: meio, alto, raio do alto e do pé.
const BLUFF: Vector2 = Vector2(150.0, 40.0)
const BLUFF_TOP: float = 35.5
const BLUFF_RADIUS: Vector2 = Vector2(24.0, 82.0)
## A lagoa: meio, meias medidas, água e fundo.
const LAGOON: Vector2 = Vector2(176.0, -70.0)
const LAGOON_HALF: Vector2 = Vector2(66.0, 47.0)
const WATER: float = 11.0
const DEEP: float = 3.6
## O chão em volta da água fica pelo menos isto acima dela, e a praia sobe com este declive.
const SHORE: float = 0.5
const BEACH: float = 0.13
## Longe da lagoa (de, até) o chão volta ao que era.
const SHORE_FADE: Vector2 = Vector2(50.0, 85.0)
## Leito mais alto que qualquer chão: o rio não cava.
const NO_BED: float = 1000.0
## Raio do disco de água (WildsRivers multiplica por BANK_REACH).
const POOL: float = 47.0
## Ilhotas: x, y, raio, altura acima da água.
const ISLETS: Array[Vector4] = [
	Vector4(196.0, -88.0, 12.0, 2.8),
	Vector4(150.0, -96.0, 7.0, 1.7),
	Vector4(214.0, -52.0, 5.5, 1.3)
]
## A garganta, da queda à lagoa: x, y, meia largura do fundo.
const GORGE: Array[Vector3] = [
	Vector3(87.0, 27.0, 7.0),
	Vector3(96.0, 10.0, 10.0),
	Vector3(108.0, -12.0, 14.0),
	Vector3(130.0, -40.0, 20.0),
	Vector3(160.0, -62.0, 30.0),
]
## Quanto a parede da garganta sobe por metro.
const WALL: float = 3.4
## O córrego do alto, da nascente à queda: x, y, altura da água.
const BROOK: Array[Vector3] = [
	Vector3(18.0, 118.0, 35.4),
	Vector3(34.0, 98.0, 35.0),
	Vector3(50.0, 80.0, 34.6),
	Vector3(62.0, 62.0, 34.3),
	Vector3(76.0, 45.0, 34.1),
]
## A água da garganta, do pé da queda até onde a lagoa começa.
const RACE: Array[Vector2] = [Vector2(88.0, 24.0), Vector2(96.0, 10.0), Vector2(113.0, -21.0)]
const RACE_HALF: float = 8.0
const RACE_DROP: float = 0.05
const BROOK_HALF: float = 3.2
const BROOK_DEEP: float = 1.1
const SPRING: float = 7.5
## O chão alto por onde o córrego vem: a encosta sul do monte se estende até a nascente.
const BACK: Vector4 = Vector4(48.0, 88.0, 34.0, 40.0)
const BACK_TOP: float = 36.0
const RUGGED: float = 1.7
## Metros sem bando além do pé do monte e da beira da lagoa.
const QUIET: float = 25.0
const RUGGED_FREQUENCY: float = 1.0 / 46.0
## Os caminhos de terra: da estrada à praça, a volta da vila, a descida ao píer e o outro lado.
const PATHS: Array[Array] = [
	[
		Vector2(-34.0, -158.0),
		Vector2(-46.0, -132.0),
		Vector2(-38.0, -110.0),
		Vector2(-14.0, -96.0),
		Vector2(2.0, -80.0),
		Vector2(0.0, -58.0),
	],
	[
		Vector2(50.0, 18.5),
		Vector2(62.0, 6.0),
		Vector2(54.0, -22.0),
		Vector2(34.0, -46.0),
		Vector2(0.0, -57.0),
		Vector2(-36.0, -50.0),
		Vector2(-54.0, -20.0),
		Vector2(-57.0, 12.0),
		Vector2(-44.0, 40.0),
		Vector2(-14.0, 56.0),
		Vector2(22.0, 54.0),
	],
	[
		Vector2(40.0, -42.0),
		Vector2(62.0, -56.0),
		Vector2(74.0, -76.0),
		Vector2(92.0, -84.0),
		Vector2(110.0, -80.0),
	],
	[
		Vector2(126.0, 14.0),
		Vector2(146.0, 28.0),
		Vector2(172.0, 26.0),
		Vector2(196.0, 10.0),
		Vector2(222.0, -8.0),
		Vector2(244.0, -20.0),
	],
	# Por baixo das lajes que sobem da praça à porta da árvore: a relva escondia os degraus.
	[Vector2(0.0, -46.0), Vector2(0.6, -34.0), Vector2(-0.4, -23.0), Vector2(0.4, -14.0)],
]
const PATH_HALF: float = 1.9
const PATH_EDGE: float = 1.5
## A praça da vila, diante da porta da árvore.
const SQUARE: Vector2 = Vector2(0.0, -53.0)
const SQUARE_RADIUS: float = 11.0

## PATHS pronto para as contas: numa constante, uma lista empacotada saía com lixo dentro.
static var paths: Array[PackedVector2Array] = _packed()
static var _rugged: FastNoiseLite = _make_rugged()


static func to_local(x: float, z: float) -> Vector2:
	return Vector2(x, z) - TREE


static func is_near(x: float, z: float) -> bool:
	return absf(x - TREE.x) < REACH and absf(z - TREE.y) < REACH


## O retângulo de onde os rios sorteados ficam fora.
static func room() -> Rect2:
	return Rect2(TREE - Vector2.ONE * REACH, Vector2.ONE * REACH * 2.0)


## Onde é povoado: ali os bichos não entram.
static func village() -> Rect2:
	return Rect2(TREE - Vector2.ONE * TERRACE_TO, Vector2.ONE * TERRACE_TO * 2.0)


## Enche a lagoa, a garganta e o córrego. O leito passa de qualquer chão: quem cava é shaped().
static func pour(rivers: WildsRivers) -> void:
	var middle: Vector2 = TREE + LAGOON
	var pool: Vector3 = Vector3(middle.x, NO_BED, middle.y)
	var brook: PackedVector2Array = PackedVector2Array()
	var levels: PackedFloat32Array = PackedFloat32Array()

	rivers.add_segment(
		[pool, pool], Vector2.ONE * POOL, Vector2.ONE * WATER, [Vector2.ZERO, Vector2.ZERO]
	)

	for node in BROOK:
		brook.append(Vector2(node.x, node.y))
		levels.append(node.z)

	_pour_line(rivers, brook, levels, BROOK_HALF)
	_pour_line(rivers, RACE, [WATER + RACE_DROP * 2.0, WATER + RACE_DROP, WATER], RACE_HALF)


static func _pour_line(
	rivers: WildsRivers, line: PackedVector2Array, levels: PackedFloat32Array, half: float
) -> void:
	var beds: PackedVector3Array = PackedVector3Array()

	for node in line:
		beds.append(Vector3(TREE.x + node.x, NO_BED, TREE.y + node.y))

	for step in beds.size() - 1:
		rivers.add_segment(
			[beds[step], beds[step + 1]],
			Vector2.ONE * half,
			Vector2(levels[step], levels[step + 1]),
			[WildsRiverLevels.side_at(beds, step), WildsRiverLevels.side_at(beds, step + 1)]
		)


## O chão natural (já com estrada) mudado pelo lugar.
static func shaped(x: float, z: float, ground: float) -> float:
	if not is_near(x, z):
		return ground

	var spot: Vector2 = to_local(x, z)
	var noise: float = _rugged.get_noise_2d(x, z) * RUGGED
	var height: float = maxf(ground, _mound(spot, ground, noise))

	height = maxf(height, _hill(spot, BLUFF, BLUFF_TOP, BLUFF_RADIUS, ground, noise))
	height = maxf(height, _back(spot, ground, noise))
	height = _shored(spot, height, noise)
	height = _cut_brook(spot, height)
	height = _cut_gorge(spot, height, noise)

	return height


## Terra batida: os caminhos e a praça.
static func path_share(x: float, z: float) -> float:
	if not is_near(x, z):
		return 0.0

	var spot: Vector2 = to_local(x, z)
	var share: float = (
		1.0 - smoothstep(SQUARE_RADIUS - 2.0, SQUARE_RADIUS + 1.5, spot.distance_to(SQUARE))
	)

	for path in paths:
		var away: float = INF

		for step in path.size() - 1:
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(
				spot, path[step], path[step + 1]
			)

			away = minf(away, near.distance_to(spot))

		share = maxf(share, 1.0 - smoothstep(PATH_HALF, PATH_HALF + PATH_EDGE, away))

	return share


## No monte, na garganta, na lagoa e nos caminhos não nasce árvore, pedra nem bando.
static func is_kept(x: float, z: float, margin: float) -> bool:
	if not is_near(x, z):
		return false

	var spot: Vector2 = to_local(x, z)

	return (
		spot.length() < TERRACE_TO + 14.0 + margin
		or _along(spot, GORGE).x < 26.0 + margin
		or _along(spot, BROOK).x < 8.0 + margin
		or _to_shore(spot, 0.0) < 4.0 + margin
		or path_share(x, z) > 0.0
	)


## A vila, o monte inteiro, a praia e o outro lado da ponte: nenhum bando mora ali.
static func is_lived_in(x: float, z: float) -> bool:
	var spot: Vector2 = to_local(x, z)

	return (
		is_near(x, z)
		and (
			spot.length() < FOOT + QUIET
			or spot.distance_to(BLUFF) < BLUFF_RADIUS.y
			or _to_shore(spot, 0.0) < QUIET
		)
	)


static func _mound(spot: Vector2, ground: float, noise: float) -> float:
	var away: float = spot.length()

	if away < TERRACE_FROM:
		return lerpf(TOP, TERRACE, smoothstep(TOP_RADIUS, TERRACE_FROM, away))

	if away < TERRACE_TO:
		return TERRACE

	return lerpf(TERRACE, ground, smoothstep(TERRACE_TO, FOOT + noise * 6.0, away))


static func _hill(
	spot: Vector2, middle: Vector2, top: float, radii: Vector2, ground: float, noise: float
) -> float:
	var away: float = spot.distance_to(middle)

	return lerpf(top + noise * 0.4, ground, smoothstep(radii.x, radii.y + noise * 5.0, away))


static func _back(spot: Vector2, ground: float, noise: float) -> float:
	var out: Vector2 = (spot - Vector2(BACK.x, BACK.y)) / Vector2(BACK.z, BACK.w)

	return lerpf(BACK_TOP + noise * 0.4, ground, smoothstep(0.75, 2.1 + noise * 0.1, out.length()))


## Metros até a beira da lagoa (negativo dentro dela).
static func _to_shore(spot: Vector2, noise: float) -> float:
	var out: Vector2 = (spot - LAGOON) / LAGOON_HALF
	var angle: float = out.angle()
	var bays: float = 1.0 + 0.1 * sin(angle * 3.0 + 0.7) + 0.06 * sin(angle * 5.0 + 2.1)

	return (out.length() - bays) * minf(LAGOON_HALF.x, LAGOON_HALF.y) + noise * 1.5


static func _shored(spot: Vector2, height: float, noise: float) -> float:
	var away: float = _to_shore(spot, noise)
	var bed: float = WATER - minf(-away * 0.3, DEEP)
	var shore: float = maxf(height, WATER + SHORE * smoothstep(0.0, 4.0, away))

	if away >= SHORE_FADE.y:
		return height

	if away >= 0.0:
		# A praia sobe devagar da água até encontrar o chão.
		shore = minf(shore, WATER + away * BEACH + away * away * 0.02)

		return lerpf(shore, height, smoothstep(SHORE_FADE.x, SHORE_FADE.y, away))

	for islet in ISLETS:
		var out: float = spot.distance_to(Vector2(islet.x, islet.y)) / islet.z

		bed = maxf(bed, WATER + islet.w * (1.0 - out * out))

	return bed


static func _cut_brook(spot: Vector2, height: float) -> float:
	var on: Vector3 = _along(spot, BROOK)
	var half: float = BROOK_HALF
	var spring: float = spot.distance_to(Vector2(BROOK[0].x, BROOK[0].y))

	if spring < SPRING * 2.0:
		half = lerpf(SPRING, BROOK_HALF, smoothstep(SPRING * 0.6, SPRING * 2.0, spring))

	if on.x > half * 3.0:
		return height

	# A margem fica acima da água, e o leito abaixo.
	var bank: float = maxf(height, on.y + 0.5)

	return lerpf(on.y - BROOK_DEEP, bank, smoothstep(half * 0.5, half * 1.7, on.x))


static func _cut_gorge(spot: Vector2, height: float, noise: float) -> float:
	var on: Vector3 = _along(spot, GORGE)
	var out: float = maxf(on.x - on.y - noise * 1.6, 0.0)

	return minf(height, WATER - DEEP * 0.8 + out * WALL)


## O trecho da linha mais perto: x = metros até ela, y = o terceiro número dela ali.
static func _along(spot: Vector2, line: Array[Vector3]) -> Vector3:
	var best: Vector3 = Vector3(INF, 0.0, 0.0)

	for step in line.size() - 1:
		var from: Vector2 = Vector2(line[step].x, line[step].y)
		var way: Vector2 = Vector2(line[step + 1].x, line[step + 1].y) - from
		var share: float = clampf((spot - from).dot(way) / way.length_squared(), 0.0, 1.0)
		var away: float = spot.distance_to(from + way * share)

		if away < best.x:
			best = Vector3(away, lerpf(line[step].z, line[step + 1].z, share), share)

	return best


static func _make_rugged() -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 4117
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = RUGGED_FREQUENCY
	noise.fractal_octaves = 2

	return noise


static func _packed() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []

	for path in PATHS:
		found.append(PackedVector2Array(path))

	return found
