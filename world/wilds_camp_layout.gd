class_name WildsCampLayout
extends WildsOutlawLayout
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
## Paredões das costas, sorteados de ordem, e a paliçada entre um e outro.
const BACK_ROCKS: Array[int] = [
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_SHORT,
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_TOWER,
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_SHORT,
]
## O que fica em volta da fogueira: [peça, raio (partes da metade do miolo), ângulo a partir do
## portal (graus, para qualquer lado), quantas]. As maiores primeiro, para terem onde caber.
const YARD: Array[Array] = [
	[WildsOutlawParts.Part.RANCHO, Vector2(0.42, 0.54), Vector2(130.0, 178.0), 1],
	[WildsOutlawParts.Part.TENT_ROUND, Vector2(0.4, 0.56), Vector2(50.0, 150.0), 2],
	[WildsOutlawParts.Part.TENT_RIDGE, Vector2(0.36, 0.58), Vector2(35.0, 180.0), 3],
	[WildsOutlawParts.Part.AWNING, Vector2(0.3, 0.5), Vector2(30.0, 180.0), 2],
	[WildsOutlawParts.Part.LOOT_CART, Vector2(0.24, 0.46), Vector2(30.0, 180.0), 1],
	[WildsOutlawParts.Part.SADDLES, Vector2(0.24, 0.46), Vector2(25.0, 110.0), 1],
	[WildsOutlawParts.Part.LOOT_PILE, Vector2(0.2, 0.5), Vector2(40.0, 180.0), 3],
	[WildsOutlawParts.Part.MEAT_RACK, Vector2(0.2, 0.4), Vector2(40.0, 180.0), 1],
	[WildsOutlawParts.Part.CAGE, Vector2(0.3, 0.55), Vector2(30.0, 180.0), 1],
	[WildsOutlawParts.Part.WEAPON_RACK, Vector2(0.2, 0.46), Vector2(25.0, 180.0), 2],
]
const TRIES: int = 40
## Terra gasta: cheia até a primeira parte da roda, nenhuma a partir da segunda.
const WORN_SHARE: Vector2 = Vector2(0.46, 0.76)
const ROAD_HALF: float = 1.7
const ROAD_REACH: float = 58.0
const PINES: int = 9
const BUSHES: int = 26
## Miudeza solta pela terra gasta, além da que fica na frente de cada barraca.
const LOOSE_CLUTTER: int = 14

var _ring: float
var _phases: Vector2


static func of(of_place: WildsPlace) -> WildsCampLayout:
	var layout: WildsCampLayout = WildsCampLayout.new(
		of_place, WildsPlacePlan.side_toward(of_place, Vector2.ZERO)
	)

	layout._draw()

	return layout


## Terra gasta em volta da fogueira, com beira irregular, e nas trilhas.
func earth_share(spot: Vector2) -> float:
	var away: Vector2 = spot - place.center
	var edge: float = (
		_ripple(away.angle() * 2.0) * 0.6 + sin(spot.x * 0.9) * sin(spot.y * 1.1) * 0.06
	)
	var share: float = 1.0 - smoothstep(WORN_SHARE.x, WORN_SHARE.y, away.length() / _ring + edge)

	if away.length() > _ring * WORN_SHARE.x * 0.4:
		share -= _tuft_cut(spot)

	return maxf(share, _trail_share(spot, edge * 4.0))


func _draw() -> void:
	_ring = place.core_half * RING_SHARE
	_tufts.seed = random.randi()
	_tufts.frequency = TUFT_FREQUENCY
	_phases = Vector2(random.randf(), random.randf()) * TAU
	_lay_road()
	_put_lot(WildsOutlawParts.Part.FIRE, place.center, _gate)
	_raise_gate()
	_raise_ring()
	_fill_yard()
	_scatter_outside()
	_scatter_clutter(LOOSE_CLUTTER, _loose_spot)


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


## +1 ou -1: de que lado da estrada fica a carroça tombada, no acampamento espelhado também.
func _hand() -> float:
	return signf(_side.dot(_gate.orthogonal()))


func _raise_gate() -> void:
	var out: float = _ring_at(0.0)
	var tower: Vector2 = at(out - 4.6, 7.4)
	var wreck: Vector2 = at(out + 9.5, -7.6 * _hand())

	_put(WildsOutlawParts.Part.GATE, at(out, 0.0), _gate)
	_put_lot(WildsOutlawParts.Part.WATCH_TOWER, tower, -_gate)
	# A lona e a carga derramada (o lado +X do modelo) viradas para quem chega pela estrada.
	_put_lot(WildsOutlawParts.Part.WAGON_WRECK, wreck, -_gate.orthogonal().rotated(0.35 * _hand()))

	for index in 4:
		var side: float = -1.0 if index % 2 == 0 else 1.0

		@warning_ignore("integer_division")
		_put(WildsOutlawParts.Part.TORCH, at(out + [1.2, -13.0][index / 2], side * 4.6), _gate)
		@warning_ignore("integer_division")
		_put_lot(WildsOutlawParts.Part.STAKES, at(out + 3.4, side * (6.2 + index / 2 * 3.8)), _gate)


## A roda: paliçada dos dois lados do portal, paredões nas costas com paliçada entre eles e um vão
## de fuga no meio. As peças têm largura fixa: o que sobra da volta vira vão igual entre todas.
func _raise_ring() -> void:
	var parts: Array[int] = _ring_parts()
	var around: float = TAU * _ring - GATE_HALF * 2.0 - ESCAPE_GAP
	var width: float = parts.reduce(
		func(sum: float, part: int) -> float: return sum + HALF_BY_PART[part].x * 2.0, 0.0
	)
	var spare: int = maxi(
		floori((around - width) / (HALF_BY_PART[WildsOutlawParts.Part.PALISADE].x * 2.0)), 0
	)
	var gap: float
	var escape: int
	var angle: float = GATE_HALF / _ring_at(0.0)

	for index in spare:
		parts.insert(0 if index % 2 == 0 else parts.size(), WildsOutlawParts.Part.PALISADE)

	@warning_ignore("integer_division")
	escape = parts.size() / 2 + random.randi_range(-1, 1)
	gap = (
		(around - width - spare * HALF_BY_PART[WildsOutlawParts.Part.PALISADE].x * 2.0)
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
		parts.append(WildsOutlawParts.Part.PALISADE)

	return parts


## Paredão virado para dentro; paliçada virada para fora, seguindo a curva da roda.
func _put_on_ring(part: int, angle: float) -> void:
	var step: float = 0.04
	var along: Vector2 = (_polar(angle + step, 1.0) - _polar(angle - step, 1.0)).normalized()
	var out: Vector2 = along.orthogonal()
	var spot: Vector2 = _polar(angle, 1.0)

	out = out if out.dot(spot - place.center) > 0.0 else -out

	if part == WildsOutlawParts.Part.PALISADE:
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

		if _try_lot(part, spot, facing, place.center):
			return


## Ponto solto na terra gasta em volta da fogueira, para a miudeza.
func _loose_spot() -> Vector2:
	return _polar(random.randf() * TAU, random.randf_range(0.14, WORN_SHARE.x))


func _trail_to(spot: Vector2) -> Vector4:
	return Vector4(place.center.x, place.center.y, spot.x, spot.y)


## Fora da roda: a taça de pedra perto da estrada, lajes e torres soltas, pinheiros e moitas no pé
## dos paredões. O relevo ali já volta ao natural, e as pedras afundam com ele.
func _scatter_outside() -> void:
	var lone: Array[int] = [
		WildsOutlawParts.Part.ROCK_SLAB,
		WildsOutlawParts.Part.ROCK_TOWER,
		WildsOutlawParts.Part.ROCK_SLAB,
		WildsOutlawParts.Part.ROCK_SHORT
	]

	_put_lot(
		WildsOutlawParts.Part.ROCK_GOBLET,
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
