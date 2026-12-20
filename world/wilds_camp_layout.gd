class_name WildsCampLayout
extends WildsPlaceLayout
## A planta de um acampamento de bandidos: uma parada de tropeiros entre paredões de arenito que o
## bando tomou. Os paredões fecham as costas, a paliçada fecha a frente, a estrada de terra entra
## pelo portal e acaba na fogueira; barracas, rancho e carga roubada ficam em volta dela, cada um
## ligado por uma trilha pisada. Tudo sai do sorteio do lugar (o centro dele): não há dois iguais, e
## onde o miolo tem patamar nada grande cai na rampa. Os números são do Claude, o dono não escolheu.

## Raio médio da roda de paredões e paliçada (partes da metade do miolo) e o quanto ele ondula.
const RING_SHARE: float = 0.86
const RING_WAVES: Vector2 = Vector2(0.07, 0.04)
## Metade do vão do portal, e o vão de fuga nas costas.
const GATE_HALF: float = 4.0
const ESCAPE_GAP: float = 4.5
## Metade da largura e da profundidade que cada peça ocupa no chão.
const HALF_BY_PART: Dictionary[int, Vector2] = {
	WildsPlaceParts.Part.CAMP_ROCK_LONG: Vector2(9.0, 3.4),
	WildsPlaceParts.Part.CAMP_ROCK_SHORT: Vector2(5.6, 3.0),
	WildsPlaceParts.Part.CAMP_ROCK_TOWER: Vector2(4.0, 3.4),
	WildsPlaceParts.Part.CAMP_ROCK_GOBLET: Vector2(4.6, 4.0),
	WildsPlaceParts.Part.CAMP_ROCK_SLAB: Vector2(4.6, 3.0),
	WildsPlaceParts.Part.CAMP_PALISADE: Vector2(2.0, 0.4),
	WildsPlaceParts.Part.CAMP_STAKES: Vector2(1.7, 1.0),
	WildsPlaceParts.Part.CAMP_RANCHO: Vector2(5.1, 3.4),
	WildsPlaceParts.Part.CAMP_WATCH_TOWER: Vector2(2.0, 2.4),
	WildsPlaceParts.Part.CAMP_TENT_RIDGE: Vector2(2.7, 2.9),
	WildsPlaceParts.Part.CAMP_TENT_ROUND: Vector2(2.8, 3.0),
	WildsPlaceParts.Part.CAMP_AWNING: Vector2(3.1, 2.4),
	WildsPlaceParts.Part.CAMP_WAGON_WRECK: Vector2(3.8, 2.8),
	WildsPlaceParts.Part.CAMP_LOOT_CART: Vector2(1.4, 2.8),
	WildsPlaceParts.Part.CAMP_LOOT_PILE: Vector2(2.0, 1.3),
	WildsPlaceParts.Part.CAMP_SADDLES: Vector2(2.7, 1.4),
	WildsPlaceParts.Part.CAMP_FIRE: Vector2(2.9, 2.9),
	WildsPlaceParts.Part.CAMP_MEAT_RACK: Vector2(2.8, 0.7),
	WildsPlaceParts.Part.CAMP_CAGE: Vector2(1.5, 1.6),
	WildsPlaceParts.Part.CAMP_WEAPON_RACK: Vector2(1.4, 0.6),
}
## Paredões das costas, sorteados de ordem, e a paliçada entre um e outro.
const BACK_ROCKS: Array[int] = [
	WildsPlaceParts.Part.CAMP_ROCK_LONG,
	WildsPlaceParts.Part.CAMP_ROCK_SHORT,
	WildsPlaceParts.Part.CAMP_ROCK_LONG,
	WildsPlaceParts.Part.CAMP_ROCK_TOWER,
	WildsPlaceParts.Part.CAMP_ROCK_LONG,
	WildsPlaceParts.Part.CAMP_ROCK_SHORT,
]
## O que fica em volta da fogueira: [peça, raio (partes da metade do miolo), ângulo a partir do
## portal (graus, para qualquer lado), quantas]. As maiores primeiro, para terem onde caber.
const YARD: Array[Array] = [
	[WildsPlaceParts.Part.CAMP_RANCHO, Vector2(0.42, 0.54), Vector2(130.0, 178.0), 1],
	[WildsPlaceParts.Part.CAMP_TENT_ROUND, Vector2(0.4, 0.56), Vector2(50.0, 150.0), 2],
	[WildsPlaceParts.Part.CAMP_TENT_RIDGE, Vector2(0.36, 0.58), Vector2(35.0, 180.0), 3],
	[WildsPlaceParts.Part.CAMP_AWNING, Vector2(0.3, 0.5), Vector2(30.0, 180.0), 2],
	[WildsPlaceParts.Part.CAMP_LOOT_CART, Vector2(0.24, 0.46), Vector2(30.0, 180.0), 1],
	[WildsPlaceParts.Part.CAMP_SADDLES, Vector2(0.24, 0.46), Vector2(25.0, 110.0), 1],
	[WildsPlaceParts.Part.CAMP_LOOT_PILE, Vector2(0.2, 0.5), Vector2(40.0, 180.0), 3],
	[WildsPlaceParts.Part.CAMP_MEAT_RACK, Vector2(0.2, 0.4), Vector2(40.0, 180.0), 1],
	[WildsPlaceParts.Part.CAMP_CAGE, Vector2(0.3, 0.55), Vector2(30.0, 180.0), 1],
	[WildsPlaceParts.Part.CAMP_WEAPON_RACK, Vector2(0.2, 0.46), Vector2(25.0, 180.0), 2],
]
const TRIES: int = 40
const YARD_GAP: float = 0.9
## Terra gasta: cheia até a primeira parte da roda, nenhuma a partir da segunda; a trilha até cada
## barraca, cheia até x metros do meio dela e nenhuma a partir de y.
const WORN_SHARE: Vector2 = Vector2(0.46, 0.76)
const TRAIL_HALF: Vector2 = Vector2(0.7, 2.1)
## Manchas de capim na terra gasta: quanto tiram dela, e o tamanho delas (frequência do ruído).
const TUFT_CUT: float = 1.1
const TUFT_FREQUENCY: float = 0.085
const BARE_SHARE: float = 0.6
const ROAD_HALF: float = 1.7
const ROAD_REACH: float = 58.0
## Maior desnível (m) debaixo de uma peça grande.
const LEVEL_TOLERANCE: float = 0.3
const PINES: int = 9
const BUSHES: int = 26

var _ring: float
var _tufts: FastNoiseLite = FastNoiseLite.new()
var _phases: Vector2
## Trilhas pisadas: de (x, y) até (z, w).
var _trails: Array[Vector4] = []
## O chão das barracas e do rancho: ali também não nasce relva.
var _floors: Array[WildsPlaceLot] = []


static func of(of_place: WildsPlace) -> WildsCampLayout:
	var layout: WildsCampLayout = WildsCampLayout.new(
		of_place, WildsPlacePlan.side_toward(of_place, Vector2.ZERO)
	)

	layout._draw()

	return layout


## O chão das barracas, do rancho e da carga em volta da fogueira.
func floors() -> Array[WildsPlaceLot]:
	return _floors


## A relva em volta é a do campo, sem aparar.
func lawn() -> Rect2:
	return Rect2()


## Terra gasta em volta da fogueira, com beira irregular, e nas trilhas.
func earth_share(spot: Vector2) -> float:
	var away: Vector2 = spot - place.center
	var edge: float = (
		_ripple(away.angle() * 2.0) * 0.6 + sin(spot.x * 0.9) * sin(spot.y * 1.1) * 0.06
	)
	var share: float = 1.0 - smoothstep(WORN_SHARE.x, WORN_SHARE.y, away.length() / _ring + edge)

	if away.length() > _ring * WORN_SHARE.x * 0.4:
		share -= TUFT_CUT * smoothstep(0.12, 0.4, _tufts.get_noise_2dv(spot))

	for trail in _trails:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(
			spot, Vector2(trail.x, trail.y), Vector2(trail.z, trail.w)
		)
		var off: float = spot.distance_to(nearest) + edge * 4.0

		share = maxf(share, 1.0 - smoothstep(TRAIL_HALF.x, TRAIL_HALF.y, off))

	return share


func is_house_ground(spot: Vector2) -> bool:
	if earth_share(spot) > BARE_SHARE:
		return true

	return _floors.any(func(lot: WildsPlaceLot) -> bool: return lot.distance_to(spot) == 0.0)


func _draw() -> void:
	_ring = place.core_half * RING_SHARE
	_tufts.seed = random.randi()
	_tufts.frequency = TUFT_FREQUENCY
	_phases = Vector2(random.randf(), random.randf()) * TAU
	_lay_road()
	_put_lot(WildsPlaceParts.Part.CAMP_FIRE, place.center, _gate)
	_raise_gate()
	_raise_ring()
	_fill_yard()
	_scatter_outside()


## Ponto a `angle` radianos do portal e `share` do raio da roda naquele ângulo.
func _polar(angle: float, share: float) -> Vector2:
	return at(cos(angle) * _ring_at(angle) * share, sin(angle) * _ring_at(angle) * share)


func _ring_at(angle: float) -> float:
	return _ring * (1.0 + _ripple(angle))


func _ripple(angle: float) -> float:
	return RING_WAVES.x * sin(angle * 2.0 + _phases.x) + RING_WAVES.y * sin(angle * 3.0 + _phases.y)


## A estrada vem do lado da vila inicial, entra pelo portal numa curva leve e acaba no terreiro.
func _lay_road() -> void:
	var bend: float = random.randf_range(5.0, 11.0) * _hand()
	var gate_out: float = _ring_at(0.0)

	(
		streets
		. add_street(
			PackedVector2Array(
				[
					at(ROAD_REACH, bend * 1.6),
					at(gate_out + 13.0, bend * 0.8),
					at(gate_out + 5.0, 0.6),
					at(gate_out - 4.0, 0.0),
					at(_ring * 0.42, 0.0),
				]
			),
			ROAD_HALF,
			false
		)
	)
	# A carroça saiu da estrada até onde tombou: o capim não cobre a carga derramada.
	streets.add_street(
		PackedVector2Array([at(gate_out + 14.0, bend * 0.8), at(gate_out + 9.5, -5.0 * _hand())]),
		ROAD_HALF * 1.4,
		false
	)
	settle_streets()


## +1 ou -1: a carroça tombada mostra a lona e a carga para a estrada só quando fica à esquerda de
## quem sai, no acampamento espelhado também.
func _hand() -> float:
	return signf(_side.dot(_gate.orthogonal()))


func _raise_gate() -> void:
	var out: float = _ring_at(0.0)
	var tower: Vector2 = at(out - 4.6, 7.4)
	var wreck: Vector2 = at(out + 9.5, -7.6 * _hand())

	_put(WildsPlaceParts.Part.CAMP_GATE, at(out, 0.0), _gate)
	_put_lot(WildsPlaceParts.Part.CAMP_WATCH_TOWER, tower, -_gate)
	_put_lot(WildsPlaceParts.Part.CAMP_WAGON_WRECK, wreck, _gate.rotated(-0.3))

	for index in 4:
		var side: float = -1.0 if index % 2 == 0 else 1.0

		@warning_ignore("integer_division")
		_put(WildsPlaceParts.Part.CAMP_TORCH, at(out + [1.2, -13.0][index / 2], side * 4.6), _gate)
		@warning_ignore("integer_division")
		_put_lot(
			WildsPlaceParts.Part.CAMP_STAKES, at(out + 3.4, side * (6.2 + index / 2 * 3.8)), _gate
		)


## A roda: paliçada dos dois lados do portal, paredões nas costas com paliçada entre eles e um vão
## de fuga no meio. As peças têm largura fixa: o que sobra da volta vira vão igual entre todas.
func _raise_ring() -> void:
	var parts: Array[int] = _ring_parts()
	var around: float = TAU * _ring - GATE_HALF * 2.0 - ESCAPE_GAP
	var width: float = parts.reduce(
		func(sum: float, part: int) -> float: return sum + HALF_BY_PART[part].x * 2.0, 0.0
	)
	var spare: int = maxi(
		floori((around - width) / (HALF_BY_PART[WildsPlaceParts.Part.CAMP_PALISADE].x * 2.0)), 0
	)
	var gap: float
	var escape: int
	var angle: float = GATE_HALF / _ring_at(0.0)

	for index in spare:
		parts.insert(0 if index % 2 == 0 else parts.size(), WildsPlaceParts.Part.CAMP_PALISADE)

	@warning_ignore("integer_division")
	escape = parts.size() / 2 + random.randi_range(-1, 1)
	gap = (
		(around - width - spare * HALF_BY_PART[WildsPlaceParts.Part.CAMP_PALISADE].x * 2.0)
		/ parts.size()
	)

	for index in parts.size():
		var turn: float = (HALF_BY_PART[parts[index]].x * 2.0 + gap) / _ring

		angle += ESCAPE_GAP / _ring if index == escape else 0.0

		if index == escape:
			_trails.append(_trail_to(_polar(angle - ESCAPE_GAP * 0.5 / _ring, 1.2)))

		_put_on_ring(parts[index], angle + turn * 0.5)
		angle += turn


func _ring_parts() -> Array[int]:
	var rocks: Array[int] = BACK_ROCKS.duplicate()
	var parts: Array[int] = []

	for index in range(rocks.size() - 1, 0, -1):
		var other: int = random.randi_range(0, index)
		var moved: int = rocks[index]

		rocks[index] = rocks[other]
		rocks[other] = moved

	for rock in rocks:
		parts.append(rock)
		parts.append(WildsPlaceParts.Part.CAMP_PALISADE)

	return parts


## Paredão virado para dentro; paliçada virada para fora, seguindo a curva da roda.
func _put_on_ring(part: int, angle: float) -> void:
	var step: float = 0.04
	var along: Vector2 = (_polar(angle + step, 1.0) - _polar(angle - step, 1.0)).normalized()
	var out: Vector2 = along.orthogonal()
	var spot: Vector2 = _polar(angle, 1.0)

	out = out if out.dot(spot - place.center) > 0.0 else -out

	if part == WildsPlaceParts.Part.CAMP_PALISADE:
		_put_lot(part, spot, out)

		return

	_put_lot(
		part,
		spot + out * random.randf_range(0.6, 2.2),
		-out.rotated(random.randf_range(-0.12, 0.12)),
		Vector3(1.0, random.randf_range(1.05, 1.36), 1.0)
	)


## Barracas, rancho e carga em volta da fogueira, cada um virado para ela e com a trilha dele.
func _fill_yard() -> void:
	for entry: Array in YARD:
		range(entry[3]).map(func(_copy: int) -> void: _find_room(entry[0], entry[1], entry[2]))


func _find_room(part: int, radius: Vector2, degrees: Vector2) -> void:
	for _try in TRIES:
		var side: float = -1.0 if random.randf() < 0.5 else 1.0
		var angle: float = deg_to_rad(random.randf_range(degrees.x, degrees.y)) * side
		var spot: Vector2 = _polar(angle, random.randf_range(radius.x, radius.y) / RING_SHARE)
		var facing: Vector2 = (place.center - spot).normalized().rotated(
			random.randf_range(-0.3, 0.3)
		)
		var lot: WildsPlaceLot = WildsPlaceLot.new(spot, facing, HALF_BY_PART[part])

		if _has_room(lot):
			_put_lot(part, spot, facing)
			_floors.append(lot)
			_trails.append(_trail_to(spot + facing * lot.half.y))

			return


func _has_room(lot: WildsPlaceLot) -> bool:
	var grown: WildsPlaceLot = lot.grown(YARD_GAP)

	for point in lot.outline():
		if street_distance(point) < STREET_MARGIN or not _is_level(lot.center, point):
			return false

	return not houses.any(grown.overlaps)


func _is_level(spot: Vector2, point: Vector2) -> bool:
	return absf(place.floor_at(spot.x, spot.y) - place.floor_at(point.x, point.y)) < LEVEL_TOLERANCE


func _trail_to(spot: Vector2) -> Vector4:
	return Vector4(place.center.x, place.center.y, spot.x, spot.y)


## Fora da roda: a taça de pedra perto da estrada, lajes e torres soltas, pinheiros e moitas no pé
## dos paredões. O relevo ali já volta ao natural, e as pedras afundam com ele.
func _scatter_outside() -> void:
	var lone: Array[int] = [
		WildsPlaceParts.Part.CAMP_ROCK_SLAB,
		WildsPlaceParts.Part.CAMP_ROCK_TOWER,
		WildsPlaceParts.Part.CAMP_ROCK_SLAB,
		WildsPlaceParts.Part.CAMP_ROCK_SHORT
	]

	_put_lot(
		WildsPlaceParts.Part.CAMP_ROCK_GOBLET,
		_polar(random.randf_range(0.62, 0.8), 1.36),
		_gate,
		Vector3.ONE,
		-0.4
	)

	for index in lone.size():
		var spot: Vector2 = _polar(
			TAU * (index + random.randf_range(0.6, 1.0)) / lone.size(),
			random.randf_range(1.45, 1.75)
		)
		var lot: WildsPlaceLot = WildsPlaceLot.new(
			spot, Vector2.from_angle(random.randf() * TAU), HALF_BY_PART[lone[index]]
		)

		if _has_space(lot):
			_put_lot(lone[index], spot, lot.facing, Vector3.ONE, -0.7)

	for index in PINES:
		var angle: float = lerpf(0.9, TAU - 0.9, (index + random.randf()) / PINES)
		var spot: Vector2 = _polar(angle, random.randf_range(1.28, 1.85))

		if _clear_of_lots(spot, 2.0):
			put_free(
				WildsPlaceParts.Part.UMBRELLA_PINE,
				spot,
				random.randf() * TAU,
				1.5,
				Vector3.ONE * random.randf_range(0.8, 1.2)
			)

	for index in BUSHES:
		var spot: Vector2 = _polar(
			random.randf_range(0.5, TAU - 0.5), random.randf_range(0.86, 1.4)
		)
		var kind: WildsFlora.Kind = [WildsFlora.Kind.BUSH, WildsFlora.Kind.FLOWER_BUSH][
			index % 4 / 3
		]

		plant_free(kind, spot, random.randf_range(0.8, 1.5), 0.9)


func _has_space(lot: WildsPlaceLot) -> bool:
	var grown: WildsPlaceLot = lot.grown(2.0)

	return street_distance(lot.center) > lot.half.length() and not houses.any(grown.overlaps)


func _clear_of_lots(spot: Vector2, margin: float) -> bool:
	return house_distance(spot) > margin


## Peça que ocupa chão: entra na lista dos terrenos tomados.
func _put_lot(
	part: int, spot: Vector2, facing: Vector2, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	houses.append(WildsPlaceLot.new(spot, facing, HALF_BY_PART[part]))
	house_parts.append(part)
	_put(part, spot, facing, scale, lift)


## Na rampa entre dois patamares a peça afunda até a ponta mais baixa dela encostar no chão.
func _put(
	part: int, spot: Vector2, facing: Vector2, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	var reach: Vector2 = facing.orthogonal() * HALF_BY_PART.get(part, Vector2.ONE).x
	var ends: Array[Vector2] = [spot + reach, spot - reach]
	var lowest: float = ends.reduce(
		func(low: float, end: Vector2) -> float: return minf(low, place.floor_at(end.x, end.y)), INF
	)

	put(
		part,
		spot,
		WildsPlaceSink.yaw_toward(facing),
		scale,
		lift + minf(lowest - place.floor_at(spot.x, spot.y), 0.0)
	)
