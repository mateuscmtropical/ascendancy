class_name WildsCampLayout
extends WildsOutlawLayout
## A planta de um acampamento de bandidos: uma parada de tropeiros que o bando tomou e cercou. A
## paliçada fecha a volta inteira, com bosque por fora; onde um morro encosta no acampamento
## (WildsPlace.is_hill_toward) a pedra dele faz o muro daquele lado, e só daquele (o dono, 23/12:
## na planície paredão não faz sentido): o pé do morro desce até as costas da pedra, que o segura.
## A estrada de terra entra pelo portal e acaba na fogueira; barracas, rancho e carga roubada ficam
## em volta dela, cada um ligado por uma trilha pisada. Tudo sai do sorteio do lugar (o centro
## dele): não há dois iguais, e onde o miolo tem patamar nada grande cai na rampa. Os números são
## do Claude, o dono não escolheu.

## Raio médio da roda de paliçada e paredões (partes da metade do miolo) e o quanto ele ondula.
const RING_SHARE: float = 0.86
const RING_WAVES: Vector2 = Vector2(0.07, 0.04)
## Metade do vão do portal.
const GATE_HALF: float = 4.0
## A roda como linha: em quantos pedaços ela é traçada, o comprimento da paliçada (o modelo), o
## tanto de paliçada que fica de cada lado do portal, quanto um paredão entra no vizinho e o menor
## pedaço de roda com morro atrás que ganha paredão.
const RING_STEPS: int = 120
const FENCE_PIECE: float = 4.0
const GATE_FENCE: float = 9.0
const ROCK_JOIN: float = 1.0
const MIN_ROCKS: float = 9.0
## O pé do morro atrás dos paredões: a altura dele, a que distância da roda começa e acaba de
## subir (encostado na pedra, que esconde a parte íngreme, e já ao lado dela), a partir de que
## parte do anel de mistura ele se desfaz na encosta natural, em quantos radianos ele some para os
## lados e entre quantos metros do eixo do portal ele cede à estrada.
const BANK_HEIGHT: float = 7.0
const BANK_RISE: Vector2 = Vector2(1.5, 7.0)
const BANK_RISE_ASIDE: Vector2 = Vector2(2.0, 13.0)
const BANK_END: float = 0.35
const BANK_SIDES: float = 0.4
const BANK_ROAD: Vector2 = Vector2(9.0, 22.0)
## O que fica em volta da fogueira: [peça, raio (partes da metade do miolo), ângulo a partir do
## portal (graus, para qualquer lado), quantas]. As maiores e o saque primeiro, para terem onde
## caber.
const YARD: Array[Array] = [
	[WildsOutlawParts.Part.LODGE, Vector2(0.42, 0.54), Vector2(130.0, 178.0), 1],
	[WildsOutlawParts.Part.TENT_ROUND, Vector2(0.4, 0.56), Vector2(50.0, 150.0), 2],
	[WildsOutlawParts.Part.TENT_RIDGE, Vector2(0.36, 0.58), Vector2(35.0, 180.0), 3],
	[WildsOutlawParts.Part.LOOT_CART, Vector2(0.24, 0.46), Vector2(30.0, 180.0), 1],
	[WildsOutlawParts.Part.LOOT_PILE, Vector2(0.2, 0.5), Vector2(40.0, 180.0), 3],
	[WildsOutlawParts.Part.AWNING, Vector2(0.3, 0.5), Vector2(30.0, 180.0), 2],
	[WildsOutlawParts.Part.SADDLES, Vector2(0.24, 0.46), Vector2(25.0, 110.0), 1],
	[WildsOutlawParts.Part.MEAT_RACK, Vector2(0.2, 0.4), Vector2(40.0, 180.0), 1],
	[WildsOutlawParts.Part.CAGE, Vector2(0.3, 0.55), Vector2(30.0, 180.0), 1],
	[WildsOutlawParts.Part.WEAPON_RACK, Vector2(0.2, 0.46), Vector2(25.0, 180.0), 2],
]
const TRIES: int = 60
## Quanto a faixa de uma peça alarga até a última tentativa (raio, em partes da metade do miolo, e
## graus): onde a rampa entre patamares toma o fundo, o rancho ainda acha lugar.
const WIDENING: Vector2 = Vector2(0.14, 90.0)
## Terra gasta: cheia até a primeira parte da roda, nenhuma a partir da segunda.
const WORN_SHARE: Vector2 = Vector2(0.46, 0.76)
const ROAD_HALF: float = 1.7
const ROAD_REACH: float = 58.0
## Bosques (e pedras, do lado do morro) em volta, a que distância (partes do raio da roda), e moitas
## no pé dela.
const GROVES: int = 18
const GROVE_SHARE: Vector2 = Vector2(1.5, 2.9)
const BUSHES: int = 30
## No alto do pé do morro, rente às costas da pedra: quantos metros de roda por planta, a que
## distância da roda, e de quantas em quantas plantas uma é árvore.
const CREST_STEP: float = 3.5
const CREST_OUT: Vector2 = Vector2(7.0, 12.0)
const CREST_TREE: int = 3
## O que sobra do morro na encosta, atrás dos paredões.
const OUTCROPS: Array[int] = [
	WildsOutlawParts.Part.ROCK_SLAB,
	WildsOutlawParts.Part.ROCK_SLAB,
	WildsOutlawParts.Part.ROCK_SHORT,
]
## Miudeza solta pela terra gasta, além da que fica na frente de cada barraca.
const LOOSE_CLUTTER: int = 14

var _ring: float
var _phases: Vector2
## Os paredões de pé: do ângulo x ao y, contados do portal.
var _rocky: Array[Vector2] = []


static func of(of_place: WildsPlace) -> WildsCampLayout:
	var layout: WildsCampLayout = WildsCampLayout.new(
		of_place, WildsPlacePlan.side_toward(of_place, Vector2.ZERO)
	)

	layout._draw()

	return layout


## O pé do morro atrás dos paredões.
func relief(spot: Vector2) -> float:
	var away: Vector2 = spot - place.center
	var angle: float
	var out: float
	var nearest: float = INF
	var rise: Vector2

	if _rocky.is_empty() or place.distance_to_core(spot.x, spot.y) >= place.ring:
		return 0.0

	angle = _angle_of(spot)
	out = away.length() - _ring_at(angle)

	for span in _rocky:
		nearest = minf(nearest, maxf(maxf(span.x - angle, angle - span.y), 0.0))

	rise = BANK_RISE.lerp(BANK_RISE_ASIDE, smoothstep(0.0, BANK_SIDES * 0.5, nearest))

	return (
		BANK_HEIGHT
		* smoothstep(rise.x, rise.y, out)
		* (1.0 - smoothstep(0.0, BANK_SIDES, nearest))
		* (
			1.0
			- smoothstep(place.ring * BANK_END, place.ring, place.distance_to_core(spot.x, spot.y))
		)
		* (
			1.0
			if away.dot(_gate) < 0.0
			else smoothstep(BANK_ROAD.x, BANK_ROAD.y, absf(away.dot(_side)))
		)
	)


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
	_rocky.map(_plant_crest)


## Ponto a `angle` radianos do portal e `share` do raio da roda naquele ângulo.
func _polar(angle: float, share: float) -> Vector2:
	return at(cos(angle) * _ring_at(angle) * share, sin(angle) * _ring_at(angle) * share)


## O contrário de _polar: o ângulo do ponto, de 0 a TAU a partir do portal.
func _angle_of(spot: Vector2) -> float:
	var away: Vector2 = spot - place.center

	return fposmod(atan2(away.dot(_side), away.dot(_gate)), TAU)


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


## A roda fechada de um lado ao outro do portal: paliçada, e paredão só onde há um morro atrás.
## Cada peça vai de um ponto a outro da roda, encostada na vizinha.
func _raise_ring() -> void:
	var line: Curve2D = Curve2D.new()
	var length: float
	var fenced: float = 0.0
	var gate_turn: float = GATE_HALF / _ring_at(0.0)

	line.bake_interval = 0.5

	for index in RING_STEPS + 1:
		line.add_point(_polar(lerpf(gate_turn, TAU - gate_turn, float(index) / RING_STEPS), 1.0))

	length = line.get_baked_length()

	for stretch in _rock_stretches(line):
		var rocks: Array[int] = _rocks_along(stretch.y - stretch.x)
		var width: float = rocks.reduce(
			func(sum: float, part: int) -> float: return sum + _rock_reach(part), 0.0
		)
		var start: float = clampf(
			(stretch.x + stretch.y - width) * 0.5, GATE_FENCE, length - GATE_FENCE - width
		)

		_raise_fence(line, fenced, start)
		_rocky.append(
			Vector2(
				_angle_of(line.sample_baked(start)), _angle_of(line.sample_baked(start + width))
			)
		)

		for rock in rocks:
			_put_rock(rock, line.sample_baked(start), line.sample_baked(start + _rock_reach(rock)))
			start += _rock_reach(rock)

		fenced = start

	_raise_fence(line, fenced, length)


## Os pedaços da roda, em metros dela (de x a y), que têm um morro atrás e onde cabe um paredão.
func _rock_stretches(line: Curve2D) -> Array[Vector2]:
	var stretches: Array[Vector2] = []
	var last: float = -INF

	for meters in range(ceili(GATE_FENCE), floori(line.get_baked_length() - GATE_FENCE)):
		if not is_hillside(line.sample_baked(meters)):
			continue

		if meters - last > 1.5:
			stretches.append(Vector2(meters, meters))

		last = meters
		stretches[-1].y = meters + 1.0

	return stretches.filter(
		func(stretch: Vector2) -> bool: return stretch.y - stretch.x >= MIN_ROCKS
	)


## Paredões para encher `length` metros, do comprido ao estreito, em ordem sorteada.
func _rocks_along(length: float) -> Array[int]:
	var rocks: Array[int] = []
	var left: float = length

	while left > _rock_reach(WildsOutlawParts.Part.ROCK_TOWER) * 0.6:
		var part: int = WildsOutlawParts.Part.ROCK_TOWER

		if left > _rock_reach(WildsOutlawParts.Part.ROCK_LONG) * 0.8:
			part = WildsOutlawParts.Part.ROCK_LONG
		elif left > _rock_reach(WildsOutlawParts.Part.ROCK_SHORT) * 0.8:
			part = WildsOutlawParts.Part.ROCK_SHORT

		rocks.insert(random.randi_range(0, rocks.size()), part)
		left -= _rock_reach(part)

	return rocks


## Quanto da roda um paredão toma: um entra um pouco no outro, para não abrir fresta.
func _rock_reach(part: int) -> float:
	return HALF_BY_PART[part].x * 2.0 - ROCK_JOIN


## Paliçada de `from` a `to` metros da roda, em pedaços iguais esticados para fechar a conta.
func _raise_fence(line: Curve2D, from: float, to: float) -> void:
	var count: int = maxi(ceili((to - from) / FENCE_PIECE - 0.4), 1)

	if to - from < 0.5:
		return

	for index in count:
		var start: Vector2 = line.sample_baked(lerpf(from, to, float(index) / count))
		var end: Vector2 = line.sample_baked(lerpf(from, to, float(index + 1) / count))

		_put_lot(
			WildsOutlawParts.Part.PALISADE,
			(start + end) * 0.5,
			_out_of(start, end),
			Vector3(start.distance_to(end) / FENCE_PIECE, 1.0, 1.0)
		)


## Paredão entre dois pontos da roda, virado para dentro, um pouco para fora da linha da paliçada.
func _put_rock(part: int, start: Vector2, end: Vector2) -> void:
	var out: Vector2 = _out_of(start, end)

	_put_lot(
		part,
		(start + end) * 0.5 + out * random.randf_range(0.8, 1.6),
		-out.rotated(random.randf_range(-0.06, 0.06)),
		Vector3(1.0, random.randf_range(0.95, 1.3), 1.0)
	)


## A direção para fora da roda, perpendicular ao pedaço dela que vai de `start` a `end`.
func _out_of(start: Vector2, end: Vector2) -> Vector2:
	var out: Vector2 = (end - start).normalized().orthogonal()

	return out if out.dot(start - place.center) > 0.0 else -out


## Barracas, rancho e carga em volta da fogueira, cada um virado para ela e com a trilha dele.
func _fill_yard() -> void:
	for entry: Array in YARD:
		range(entry[3]).map(func(_copy: int) -> void: _find_room(entry[0], entry[1], entry[2]))


func _find_room(part: int, radius: Vector2, degrees: Vector2) -> void:
	for index in TRIES:
		var side: float = -1.0 if random.randf() < 0.5 else 1.0
		var wide: Vector2 = WIDENING * maxf(index * 2.0 / TRIES - 1.0, 0.0)
		var turn: float = random.randf_range(maxf(degrees.x - wide.y, 25.0), degrees.y)
		var share: float = random.randf_range(maxf(radius.x - wide.x, 0.2), radius.y + wide.x * 0.4)
		var spot: Vector2 = _polar(deg_to_rad(turn) * side, share / RING_SHARE)
		var facing: Vector2 = (place.center - spot).normalized().rotated(
			random.randf_range(-0.3, 0.3)
		)

		if _try_lot(part, spot, facing, place.center):
			return


## Ponto solto na terra gasta em volta da fogueira, para a miudeza.
func _loose_spot() -> Vector2:
	return _polar(random.randf() * TAU, random.randf_range(0.14, WORN_SHARE.x))


## Fora da roda: bosques de árvores e moitas, e do lado do morro também pedra solta na encosta. O
## relevo ali já volta ao natural, e tudo assenta nele.
func _scatter_outside() -> void:
	for index in GROVES:
		var angle: float = lerpf(0.45, TAU - 0.45, (index + random.randf()) / GROVES)
		var spot: Vector2 = _polar(angle, random.randf_range(GROVE_SHARE.x, GROVE_SHARE.y))

		if is_hillside(spot) and index % 2 == 0:
			_put_outcrop(spot)
		else:
			_plant_grove(spot)

	for index in BUSHES:
		var kind: WildsFlora.Kind = (
			WildsFlora.Kind.FLOWER_BUSH if index % 4 == 3 else WildsFlora.Kind.BUSH
		)

		plant_free(
			kind,
			_polar(random.randf_range(0.4, TAU - 0.4), random.randf_range(1.08, 1.4)),
			random.randf_range(0.8, 1.5),
			0.9
		)


## Moitas e árvores do mundo no alto do pé do morro, atrás dos paredões de `span`.
func _plant_crest(span: Vector2) -> void:
	var count: int = ceili((span.y - span.x) * _ring / CREST_STEP)

	for index in count:
		var angle: float = lerpf(span.x, span.y, (index + random.randf()) / count)
		var out: float = random.randf_range(CREST_OUT.x, CREST_OUT.y)
		var is_tree: bool = index % CREST_TREE == 1
		var spot: Vector2 = _polar(angle, 1.0 + out / _ring_at(angle))

		plant_free(
			WildsVillageDressing.kind_at(spot, GROVE) if is_tree else WildsFlora.Kind.BUSH,
			spot,
			random.randf_range(0.8, 1.15) if is_tree else random.randf_range(0.9, 1.6),
			1.6 if is_tree else 0.9
		)


## Pedra solta na encosta, meio enterrada, com moitas no pé.
func _put_outcrop(spot: Vector2) -> void:
	var part: int = OUTCROPS[random.randi_range(0, OUTCROPS.size() - 1)]
	var lot: WildsPlaceLot = WildsPlaceLot.new(
		spot, Vector2.from_angle(random.randf() * TAU), HALF_BY_PART[part]
	)

	if _has_space(lot):
		_put_lot(part, spot, lot.facing, Vector3.ONE * random.randf_range(0.8, 1.15), -0.9)

	for index in 3:
		plant_free(
			WildsFlora.Kind.BUSH,
			spot + Vector2.from_angle(random.randf() * TAU) * random.randf_range(4.0, 7.0),
			random.randf_range(0.8, 1.4),
			0.9
		)


func _has_space(lot: WildsPlaceLot) -> bool:
	var grown: WildsPlaceLot = lot.grown(2.0)

	return street_distance(lot.center) > lot.half.length() and not houses.any(grown.overlaps)
