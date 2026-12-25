class_name AlmosteadGround
extends RefCounted
## Onde ficam as aldeias dos slimes grandes (Almostead) e o chão delas: uma clareira na mata,
## mansa e um pouco funda no meio, onde a manilha caída enferruja, e a trilha que vem da estrada
## mais perto. O dono (24/12): longe das cidades, algumas comunidades, e slime caçando lobo e
## javali; daqui o CreatureWildSites sabe onde é terreno de caça deles. Achadas por
## tools_src/plan_almosteads.gd. Conta pura de (x, z): as threads do mundo só leem. Números do
## Claude.

## Meio (x, z) e o ponto da estrada de onde sai a trilha.
const PLACES: Array[Array] = [
	[Vector2(-3390.0, -1050.0), Vector2(-3612.0, -1335.0)],
	[Vector2(-150.0, 2910.0), Vector2(-119.0, 3228.0)],
	[Vector2(3930.0, 150.0), Vector2(3715.0, 375.0)],
	[Vector2(990.0, -2850.0), Vector2(718.0, -2757.0)],
	[Vector2(1290.0, 1650.0), Vector2(1380.0, 1560.0)],
]
## Até onde o chão é da aldeia, e onde ele volta a ser o do mundo.
const FLAT: float = 30.0
const REACH: float = 58.0
const LEVEL_SPOTS: int = 8
## Quanto o meio fica mais fundo que a beira, e em que raios.
const SUNKEN: float = 1.2
const SUNKEN_FROM: Vector2 = Vector2(6.0, 24.0)
## Quanto das ondas do chão natural sobra.
const ROLL: float = 0.18
## Mata cerrada em volta: só aqui dentro não nasce árvore.
const CLEARED: float = 31.0
## A volta do poço e as trilhas: raio, meia largura, beira.
const ROUND: float = 9.0
const ROUND_HALF: float = 1.3
const TRAIL_HALF: float = 0.75
const TRAIL_EDGE: float = 0.9
const TRAIL_SWAY: float = 6.0
const TRAIL_WAVE: float = 0.047
## Pernas da volta do poço às portas, em (direita, frente).
const SPOKES: Array[Array] = [
	[Vector2(-8.0, -4.0), Vector2(-13.0, -5.5)],
	[Vector2(-2.0, -9.0), Vector2(-3.0, -15.0)],
	[Vector2(8.0, -5.0), Vector2(12.0, -8.0)],
	[Vector2(8.0, 4.0), Vector2(14.0, 5.5)],
	[Vector2(-8.0, 4.0), Vector2(-14.0, 7.5)],
	[Vector2(6.0, 7.0), Vector2(8.0, 12.0)],
]
## Chão sem capim debaixo da geleia: à direita, à frente, raio.
const YARDS: Array[Vector3] = [
	Vector3(0.0, 0.0, 5.6),
	Vector3(-16.5, -7.0, 3.3),
	Vector3(-3.5, -19.5, 2.8),
	Vector3(15.5, -10.5, 3.3),
	Vector3(18.5, 7.0, 3.3),
	Vector3(-17.5, 9.5, 2.8),
	Vector3(9.0, 14.0, 2.4),
	Vector3(-7.6, 15.6, 1.7),
]
## O esconderijo de quem vigia, na beira da mata: à direita, à frente, raio.
const HIDE: Vector3 = Vector3(-15.5, 46.0, 4.5)
## Até aqui da aldeia eles caçam: ali há lobo e javali, e só ali anda slime grande solto.
const HUNT: float = 420.0
## Nenhum outro bando mora mais perto que isto.
const OWN: float = 72.0


class Home:
	extends RefCounted

	var number: int
	var at: Vector2
	## A altura do chão natural ali (settle); antes disso a aldeia não mexe no chão.
	var level: float = NAN
	## Giro (radianos): a frente (+z) olha para a trilha.
	var turn: float
	## Comprimento da trilha, do meio à estrada.
	var trail: float
	## 1 ou -1: metade das aldeias é o espelho da outra.
	var side: float

	func _init(index: int) -> void:
		var way: Vector2 = PLACES[index][1] - PLACES[index][0]

		number = index
		at = PLACES[index][0]
		turn = atan2(way.x, way.y)
		trail = way.length()
		side = 1.0 if index % 2 == 0 else -1.0

	## Um ponto à direita e à frente, no mapa.
	func beside(right: float, front: float) -> Vector2:
		return at + Vector2(right * side, front).rotated(-turn)

	func to_local(x: float, z: float) -> Vector2:
		var local: Vector2 = (Vector2(x, z) - at).rotated(turn)

		return Vector2(local.x * side, local.y)

	## Quanto a trilha sai do rumo a esta distância do meio.
	func sway(front: float) -> float:
		var calm: float = smoothstep(20.0, 45.0, front) * smoothstep(trail, trail - 30.0, front)

		return TRAIL_SWAY * calm * sin(front * TRAIL_WAVE + number)


static var _homes: Array[Home] = _read()


static func homes() -> Array[Home]:
	return _homes


## A altura de cada uma, do chão natural (height_at, com as aldeias ainda sem mexer nele). O relevo
## chama ao nascer, antes de as threads dos pedaços do mundo perguntarem.
static func settle(height_at: Callable) -> void:
	for home in _homes:
		if not is_nan(home.level):
			continue

		var sum: float = height_at.call(home.at.x, home.at.y)

		for step in LEVEL_SPOTS:
			var way: Vector2 = Vector2.from_angle(TAU * step / LEVEL_SPOTS) * FLAT * 0.6

			sum += height_at.call(home.at.x + way.x, home.at.y + way.y)

		home.level = sum / (LEVEL_SPOTS + 1)


## Metros até o meio da aldeia mais perto.
static func distance_to_home(x: float, z: float) -> float:
	var nearest: float = INF

	for home in _homes:
		nearest = minf(nearest, home.at.distance_to(Vector2(x, z)))

	return nearest


static func shaped(x: float, z: float, ground: float) -> float:
	for home in _homes:
		var away: float = home.at.distance_to(Vector2(x, z))

		if away < REACH and not is_nan(home.level):
			var bowl: float = SUNKEN * (1.0 - smoothstep(SUNKEN_FROM.x, SUNKEN_FROM.y, away))
			var calm: float = home.level + (ground - home.level) * ROLL - bowl

			return lerpf(calm, ground, smoothstep(FLAT, REACH, away))

	return ground


## Terra pisada: a volta do poço, as pernas até as portas e a trilha da estrada.
static func path_share(x: float, z: float) -> float:
	for home in _homes:
		if home.at.distance_squared_to(Vector2(x, z)) > home.trail * home.trail:
			continue

		var spot: Vector2 = home.to_local(x, z)
		var away: float = absf(spot.length() - ROUND) - ROUND_HALF

		if spot.y > ROUND:
			away = minf(away, absf(spot.x - home.sway(spot.y)) - TRAIL_HALF)

		if spot.length() < FLAT:
			for spoke: Array in SPOKES:
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(
					spot, spoke[0], spoke[1]
				)

				away = minf(away, near.distance_to(spot) - TRAIL_HALF)

			for yard in YARDS:
				away = minf(away, spot.distance_to(Vector2(yard.x, yard.y)) - yard.z)

		return 1.0 - smoothstep(0.0, TRAIL_EDGE, away)

	return 0.0


## Na clareira e na trilha não nasce árvore nem pedra.
static func is_kept(x: float, z: float, margin: float) -> bool:
	for home in _homes:
		var spot: Vector2 = home.to_local(x, z)

		if spot.length() < CLEARED + margin:
			return true

		if spot.distance_to(Vector2(HIDE.x, HIDE.y)) < HIDE.z + margin:
			return true

		if spot.y > 0.0 and spot.y < home.trail:
			if absf(spot.x - home.sway(spot.y)) < TRAIL_HALF + margin:
				return true

	return false


static func _read() -> Array[Home]:
	var found: Array[Home] = []

	for index in PLACES.size():
		found.append(Home.new(index))

	return found
