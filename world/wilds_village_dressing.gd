class_name WildsVillageDressing
extends RefCounted
## O que enche a vila depois das ruas e casas (WildsVillagePlan): o largo com chafariz, árvore
## velha, bancos e bancas; postes pela rua; quintais com cerca e serviço (WildsVillageYards);
## árvore em todo canto livre; pórtico nas duas pontas; lavoura e arvoredo do lado de fora.
## A conta de referência é Hateno (Zelda Breath of the Wild): 536 peças de cenário para 24
## prédios, das quais 199 trechos de cerca e 167 lampiões.

## Bancas da feira do largo (para fora do portão, de lado); a do meio é uma carroça.
const STALLS: Array[Vector2] = [Vector2(7.6, -7.6), Vector2(2.6, -10.4), Vector2(8.2, 6.9)]
## A banca e o que ela vende, na ordem de STALLS.
const STALL_PARTS: Array[Array] = [
	[WildsPlaceParts.Part.STALL, WildsPlaceParts.Part.GOODS_FRUIT],
	[WildsPlaceParts.Part.STALL_CART, WildsPlaceParts.Part.GOODS_BREAD],
	[WildsPlaceParts.Part.STALL, WildsPlaceParts.Part.GOODS_CLOTH],
]
const LAMP_EDGE: float = -0.45
const LAMP_STEP: float = 15.0
## Cordões de bandeirinhas de fachada a fachada: um a cada tantos metros da rua, nesta altura.
const BUNTING_STEP: float = 22.0
const BUNTING_HEIGHT: float = 5.2
const ORCHARD: Array[int] = [WildsFlora.Kind.APPLE_TREE, WildsFlora.Kind.ORANGE_TREE]
## Parte das árvores de dentro do muro que é de fruta (as do quintal à parte).
const ORCHARD_SHARE: float = 0.12
const BUSHES: Array[int] = [WildsFlora.Kind.FLOWER_BUSH, WildsFlora.Kind.BUSH]
## Moita custa tanto quanto casa (4 a 5 mil triângulos com a sombra): pouca, e junto das casas.
const BUSH_SHARE: float = 0.03
## Passo da grade em que se tenta pôr árvore e moita no chão que sobrou.
const TREE_STEP: float = 10.0
const BUSH_STEP: float = 4.2
## Lavouras fora do muro: meio (fora do portão, de lado) e metade do tamanho nos dois sentidos.
const FIELDS: Array[Vector4] = [
	Vector4(87.0, -20.0, 12.0, 11.0),
	Vector4(88.0, 34.0, 10.0, 12.0),
	Vector4(-86.0, 22.0, 10.0, 12.0),
]
## Pinheiros altos: um par em cada portão, um atrás da igreja e touceiras fora do muro.
const TALL_TREES: Array[Vector2] = [
	Vector2(76.0, 15.0),
	Vector2(73.0, -13.0),
	Vector2(-74.0, 13.0),
	Vector2(-76.0, -14.0),
	Vector2(-27.0, 32.0),
	Vector2(98.0, -44.0),
	Vector2(105.0, -38.0),
	Vector2(93.0, -52.0),
	Vector2(38.0, -78.0),
	Vector2(47.0, -84.0),
	Vector2(30.0, -86.0),
	Vector2(-34.0, 78.0),
	Vector2(-24.0, 84.0),
	Vector2(-42.0, 86.0),
	Vector2(58.0, 80.0),
	Vector2(-92.0, -34.0),
	Vector2(-99.0, -24.0),
]
const TALL_TREE_SIZE: Vector2 = Vector2(0.85, 1.2)
## Em volta do miolo: quantas árvores se tenta plantar.
const GROVE_TRIES: int = 110
## De cada lado da estrada de chegada, nada de arvoredo: dali se vê a vila inteira.
const OPEN_VIEW: float = 26.0


static func dress(layout: WildsPlaceLayout) -> void:
	_fill_square(layout)
	_gates(layout)
	_lamps(layout)
	WildsVillageYards.dress(layout)

	for field in FIELDS:
		_field(layout, field)

	_tall_trees(layout)
	_fill_inside(layout, TREE_STEP, _plant_tree)
	# Vila de canteiro e tina não tem moita: a flor já está neles.
	if not WildsVillageTheme.of(layout.place)[&"has_beds"]:
		_fill_inside(layout, BUSH_STEP, _plant_bush)
	_grove(layout)


## O marco (chafariz, ovo pintado) fora do meio, a árvore velha com bancos em roda, bancas de
## feira, avisos e placas.
static func _fill_square(layout: WildsPlaceLayout) -> void:
	var monument: Vector2 = layout.at(1.5, -1.0)
	var tree: Vector2 = layout.at(-6.5, -7.5)
	var theme: Dictionary = WildsVillageTheme.of(layout.place)

	if theme.has(&"monument"):
		layout.put(theme[&"monument"], monument, 0.0)

	layout.put(WildsPlaceParts.Part.COLLIDER, monument, 0.0, Vector3(3.8, 1.0, 3.8))

	if theme[&"has_beds"]:
		_beds(layout, monument)

	layout.plants.append([WildsFlora.Kind.OLD_TREE_WIDE, tree, 0.72])

	for index in 5:
		var out: Vector2 = Vector2.from_angle(TAU * index / 5.0 + 0.3)

		layout.put(WildsPlaceParts.Part.BENCH, tree + out * 2.9, WildsPlaceSink.yaw_toward(out))

	for index in STALLS.size():
		_stall(layout, layout.at(STALLS[index].x, STALLS[index].y), monument, index)

	layout.put(WildsPlaceParts.Part.NOTICE_BOARD, layout.at(-12.0, -2.8), _facing(layout, 1.0, 0.3))
	layout.put(WildsPlaceParts.Part.SIGNPOST, layout.at(12.2, 4.2), _facing(layout, 1.0, 0.0))

	# Nenhum poste na frente do marco (WildsVillageTheme: 128 graus).
	for degrees: float in [45.0, 156.0, -48.0, -135.0]:
		var out: Vector2 = Vector2.from_angle(deg_to_rad(degrees))
		var spot: Vector2 = out * (WildsVillagePlan.SQUARE_RADIUS - 1.0)

		layout.put(WildsPlaceParts.Part.LAMP_POST, layout.at(spot.x, spot.y), 0.0)


## Canteiros de flor vermelha em roda do marco e dos dois lados da porta da igreja.
static func _beds(layout: WildsPlaceLayout, monument: Vector2) -> void:
	for index in 4:
		var out: Vector2 = Vector2.from_angle(PI * 0.5 * index + PI * 0.25)

		layout.put(
			WildsPlaceParts.Part.FLOWER_BED, monument + out * 2.9, WildsPlaceSink.yaw_toward(out)
		)

	for across: float in [-6.2, -3.7, 3.7, 6.2]:
		var church: WildsPlaceLot = layout.houses[0]

		layout.put(
			WildsPlaceParts.Part.FLOWER_BED,
			church.at(across, -0.6),
			WildsPlaceSink.yaw_toward(church.facing)
		)


## Os pinheiros de copa alta, onde o tema os tem.
static func _tall_trees(layout: WildsPlaceLayout) -> void:
	var theme: Dictionary = WildsVillageTheme.of(layout.place)

	for spot in TALL_TREES if theme.has(&"tall_tree") else [] as Array[Vector2]:
		var size: float = layout.random.randf_range(TALL_TREE_SIZE.x, TALL_TREE_SIZE.y)
		var yaw: float = layout.random.randf() * TAU

		layout.put_free(
			theme[&"tall_tree"], layout.at(spot.x, spot.y), yaw, 1.5, Vector3.ONE * size
		)


## Banca com a mercadoria em cima e do lado.
static func _stall(layout: WildsPlaceLayout, spot: Vector2, toward: Vector2, index: int) -> void:
	var front: Vector2 = spot.direction_to(toward)
	var yaw: float = WildsPlaceSink.yaw_toward(front)
	var side: Vector2 = front.orthogonal()

	for part: int in STALL_PARTS[index]:
		layout.put(part, spot, yaw)

	layout.put(WildsPlaceParts.Part.COLLIDER, spot, yaw, Vector3(2.0, 1.1, 1.0))
	layout.put(WildsPlaceParts.Part.BARREL_APPLES, spot + side * 1.9, yaw)
	layout.put(WildsPlaceParts.Part.CRATE, spot - side * 2.4 - front * 0.5, yaw + 0.2)
	layout.put(WildsPlaceParts.Part.BARREL, spot + side * 2.6 - front * 0.6, yaw)


static func _facing(layout: WildsPlaceLayout, out: float, across: float) -> float:
	return WildsPlaceSink.yaw_toward(layout.way(out, across))


## Pórtico no vão do muro de cada ponta.
static func _gates(layout: WildsPlaceLayout) -> void:
	for end: float in [1.0, -1.0]:
		var line: float = (layout.place.core_half - WildsVillagePlan.WALL_INSET) * end
		var part: int = WildsVillageTheme.of(layout.place)[&"gate"]

		layout.put(part, layout.at(line, 0.0), _facing(layout, end, 0.0))
		_gate_side(layout, line, end, 1.0)
		_gate_side(layout, line, end, -1.0)


## Um pilar do pórtico, com a árvore florida e o poste do lado de fora.
static func _gate_side(layout: WildsPlaceLayout, line: float, end: float, side: float) -> void:
	var theme: Dictionary = WildsVillageTheme.of(layout.place)
	var pillar: float = theme[&"gate_side"]
	var tree: Vector2 = layout.at(line + 5.5 * end, (pillar + 4.0) * side)
	var lamp: Vector2 = layout.at(line + 3.0 * end, (pillar + 0.9) * side)
	var bed: Vector2 = layout.at(line + 2.6 * end, (pillar + 3.6) * side)

	layout.put(
		WildsPlaceParts.Part.COLLIDER,
		layout.at(line, pillar * side),
		0.0,
		Vector3(pillar - 3.2, 3.2, pillar - 3.2)
	)
	layout.put_free(WildsPlaceParts.Part.LAMP_POST, lamp, 0.0, 0.5)

	if theme[&"has_beds"]:
		layout.put_free(WildsPlaceParts.Part.FLOWER_BED, bed, _facing(layout, end, 0.0), 1.2)
	else:
		layout.plant_free(WildsFlora.Kind.BLOOM_TREE, tree, 0.85, 2.0)


## Um poste a cada LAMP_STEP metros da rua principal, ora de um lado, ora do outro, e os cordões de
## bandeirinhas entre eles.
static func _lamps(layout: WildsPlaceLayout) -> void:
	var street: Curve2D = Curve2D.new()
	var edge: float = WildsVillagePlan.MAIN_HALF + LAMP_EDGE

	for point in WildsVillagePlan.MAIN_STREET:
		street.add_point(layout.at(point.x, point.y))

	for index in floori(street.get_baked_length() / LAMP_STEP):
		var along: float = (index + 0.5) * LAMP_STEP
		var spot: Vector2 = street.sample_baked(along)
		var way: Vector2 = spot.direction_to(street.sample_baked(along + 1.0))
		var side: float = edge if index % 2 == 0 else -edge

		layout.put_on_street(
			WildsPlaceParts.Part.LAMP_POST, spot + way.orthogonal() * side, 0.0, 0.3
		)

	for index in floori(street.get_baked_length() / BUNTING_STEP):
		var along: float = (index + 0.75) * BUNTING_STEP
		var spot: Vector2 = street.sample_baked(along)
		var way: Vector2 = spot.direction_to(street.sample_baked(along + 1.0))

		# Só entre fachadas: no largo não há onde amarrar.
		if spot.distance_to(layout.place.center) > WildsVillagePlan.SQUARE_RADIUS + 4.0:
			layout.put(
				WildsPlaceParts.Part.BUNTING,
				spot,
				WildsPlaceSink.yaw_toward(way),
				Vector3.ONE * 1.12,
				BUNTING_HEIGHT
			)


## Lavoura cercada na chegada, com espantalho no meio.
static func _field(layout: WildsPlaceLayout, field: Vector4) -> void:
	var lot: WildsPlaceLot = WildsPlaceLot.new(
		layout.at(field.x, field.y), layout.way(1.0, 0.0), Vector2(field.w, field.z)
	)

	layout.put(
		WildsPlaceParts.Part.SCARECROW, lot.at(0.6, lot.half.y + 0.4), _facing(layout, 1.0, 0.0)
	)
	WildsVillageYards.plough(layout, lot, WildsVillageTheme.of(layout.place)[&"field"])
	WildsVillageYards.fence_around(layout, lot)


## Uma tentativa por célula da grade de `step` metros do miolo, com o ponto sorteado dentro dela.
static func _fill_inside(layout: WildsPlaceLayout, step: float, plant: Callable) -> void:
	var reach: float = layout.place.core_half - WildsVillagePlan.WALL_INSET - 1.5
	var side: int = floori(reach * 2.0 / step)

	for index in side * side:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(index % side, index / side) * step - Vector2.ONE * reach
		var spot: Vector2 = cell + Vector2(layout.random.randf(), layout.random.randf()) * step

		plant.call(layout, layout.at(spot.x, spot.y))


## A espécie daquele pedaço do mundo: cada uma a mais no pedaço é mais um desenho por superfície e
## por cascata de sombra. De um pedaço para o outro ela muda.
static func kind_at(spot: Vector2, kinds: Array) -> int:
	return kinds[posmod(hash(Vector2i((spot / WildsChunk.SIZE).floor())), kinds.size())]


static func _plant_tree(layout: WildsPlaceLayout, spot: Vector2) -> void:
	var size: float = layout.random.randf_range(0.75, 1.05)

	if layout.yards.any(func(yard: WildsPlaceLot) -> bool: return yard.distance_to(spot) < 1.0):
		return

	if layout.random.randf() < ORCHARD_SHARE:
		fruit_tree(layout, spot, size, 2.4)
	else:
		_grow(layout, spot, size, 2.4)


static func _plant_bush(layout: WildsPlaceLayout, spot: Vector2) -> void:
	var kind: int = kind_at(spot, BUSHES)
	var size: float = layout.random.randf_range(0.5, 0.95)

	if layout.random.randf() < BUSH_SHARE:
		layout.plant_free(kind, spot, size, 1.0)


## Uma árvore da vila: a de copa cheia do tema (peça pintada: o pedaço desenha todas juntas) ou uma
## das espécies do mundo.
static func _grow(layout: WildsPlaceLayout, spot: Vector2, size: float, radius: float) -> void:
	var theme: Dictionary = WildsVillageTheme.of(layout.place)

	if not theme.has(&"shade_tree"):
		layout.plant_free(kind_at(spot, theme[&"grove"]), spot, size, radius)

		return

	layout.put_free(
		theme[&"shade_tree"], spot, layout.random.randf() * TAU, radius, Vector3.ONE * size
	)


## Árvore de fruta: a pintada do tema (forma simples de longe) ou macieira e laranjeira do mundo.
static func fruit_tree(layout: WildsPlaceLayout, spot: Vector2, size: float, radius: float) -> void:
	var theme: Dictionary = WildsVillageTheme.of(layout.place)

	if not theme.has(&"fruit_tree"):
		layout.plant_free(kind_at(spot, ORCHARD), spot, size, radius)

		return

	layout.put_free(
		theme[&"fruit_tree"], spot, layout.random.randf() * TAU, radius, Vector3.ONE * size * 1.3
	)


## Arvoredo em volta do muro, mais cheio perto dele.
static func _grove(layout: WildsPlaceLayout) -> void:
	for _try in GROVE_TRIES:
		var out: Vector2 = _grove_spot(layout)
		var spot: Vector2 = layout.at(out.x, out.y)
		var size: float = layout.random.randf_range(1.1, 1.7)

		if out.x < layout.place.core_half or absf(out.y) > OPEN_VIEW:
			_grow(layout, spot, size, 3.0)


## Um ponto sorteado fora do muro, num dos quatro lados (metros fora do portão e de lado).
static func _grove_spot(layout: WildsPlaceLayout) -> Vector2:
	var line: float = layout.place.core_half
	var spread: float = WildsVillagePlan.OUTSKIRTS * 0.8
	var along: float = layout.random.randf_range(-1.35, 1.35) * line
	var away: float = line + 4.0 + pow(layout.random.randf(), 1.7) * spread
	var turn: int = layout.random.randi() % 4

	return Vector2(away, along).rotated(turn * PI * 0.5)
