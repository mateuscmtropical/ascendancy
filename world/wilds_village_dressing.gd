class_name WildsVillageDressing
extends RefCounted
## O que enche a vila depois das ruas e casas (WildsVillagePlan): o largo com chafariz, árvore
## velha, bancos e bancas; postes pela rua; quintais com cerca e serviço (WildsVillageYards);
## árvore em todo canto livre; pórtico nas duas pontas; lavoura, moinho e arvoredo do lado de fora.
## A conta de referência é Hateno (Zelda Breath of the Wild): 536 peças de cenário para 24
## prédios, das quais 199 trechos de cerca e 167 lampiões.

const LAMP_EDGE: float = -0.45
const LAMP_STEP: float = 15.0
## Cordões de bandeirinhas de fachada a fachada: um a cada tantos metros da rua, nesta altura.
const BUNTING_STEP: float = 22.0
const BUNTING_HEIGHT: float = 5.2
const ORCHARD: Array[int] = [WildsFlora.Kind.APPLE_TREE, WildsFlora.Kind.ORANGE_TREE]
const GROVE: Array[int] = [
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.BROADLEAF_WIDE,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.BROADLEAF_WIDE,
	WildsFlora.Kind.BLOOM_TREE,
]
## Passo da grade em que se tenta pôr árvore e moita no chão que sobrou.
const TREE_STEP: float = 7.0
const BUSH_STEP: float = 4.2
## Lavouras fora do muro: meio (fora do portão, de lado) e metade do tamanho nos dois sentidos.
const FIELDS: Array[Vector4] = [
	Vector4(87.0, -20.0, 12.0, 11.0),
	Vector4(88.0, 34.0, 10.0, 12.0),
	Vector4(-86.0, 22.0, 10.0, 12.0),
]
## Moinho fora do muro, no lado que se vê de quem chega (fora do portão, de lado).
const WINDMILL: Vector2 = Vector2(0.0, -76.0)
const WINDMILL_SCALE: float = 1.3
## Em volta do miolo: quantas árvores se tenta plantar.
const GROVE_TRIES: int = 230
## De cada lado da estrada de chegada, nada de arvoredo: dali se vê a vila inteira.
const OPEN_VIEW: float = 26.0


static func dress(layout: WildsPlaceLayout) -> void:
	_fill_square(layout)
	_gates(layout)
	_lamps(layout)
	WildsVillageYards.dress(layout)

	for field in FIELDS:
		_field(layout, field)

	_fill_inside(layout, TREE_STEP, _plant_tree)
	_fill_inside(layout, BUSH_STEP, _plant_bush)
	layout.put_free(
		WildsPlaceParts.Part.WINDMILL,
		layout.at(WINDMILL.x, WINDMILL.y),
		_facing(layout, 1.0, 0.5),
		3.6,
		Vector3.ONE * WINDMILL_SCALE
	)
	_grove(layout)


## Chafariz fora do meio, a árvore velha com bancos em roda, bancas de feira, avisos e placas.
static func _fill_square(layout: WildsPlaceLayout) -> void:
	var fountain: Vector2 = layout.at(2.5, -3.5)
	var tree: Vector2 = layout.at(-5.0, 6.0)

	layout.put(WildsPlaceParts.Part.FOUNTAIN_SMALL, fountain, 0.0)
	layout.put(WildsPlaceParts.Part.COLLIDER, fountain, 0.0, Vector3(4.0, 1.2, 4.0))
	layout.plants.append([WildsFlora.Kind.OLD_TREE_WIDE, tree, 0.72])

	for index in 5:
		var out: Vector2 = Vector2.from_angle(TAU * index / 5.0 + 0.3)

		layout.put(WildsPlaceParts.Part.BENCH, tree + out * 2.9, WildsPlaceSink.yaw_toward(out))

	_stall(layout, layout.at(8.5, -8.5), fountain, WildsPlaceParts.Part.STALL)
	_stall(layout, layout.at(3.0, -11.5), fountain, WildsPlaceParts.Part.STALL_CART)
	_stall(layout, layout.at(8.5, 8.0), tree, WildsPlaceParts.Part.STALL)
	layout.put(WildsPlaceParts.Part.NOTICE_BOARD, layout.at(-11.0, -4.5), _facing(layout, 1.0, 0.3))
	layout.put(WildsPlaceParts.Part.SIGNPOST, layout.at(12.2, 4.2), _facing(layout, 1.0, 0.0))

	for degrees: float in [45.0, 135.0, -48.0, -135.0]:
		var out: Vector2 = Vector2.from_angle(deg_to_rad(degrees))
		var spot: Vector2 = out * (WildsVillagePlan.SQUARE_RADIUS - 1.0)

		layout.put(WildsPlaceParts.Part.LAMP_POST, layout.at(spot.x, spot.y), 0.0)


## Banca com mercadoria do lado.
static func _stall(layout: WildsPlaceLayout, spot: Vector2, toward: Vector2, part: int) -> void:
	var front: Vector2 = spot.direction_to(toward)
	var yaw: float = WildsPlaceSink.yaw_toward(front)
	var side: Vector2 = front.orthogonal()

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

		layout.put(
			WildsPlaceParts.Part.VILLAGE_GATE, layout.at(line, 0.0), _facing(layout, end, 0.0)
		)
		_gate_side(layout, line, end, 1.0)
		_gate_side(layout, line, end, -1.0)


## Um pilar do pórtico, com a árvore florida e o poste do lado de fora.
static func _gate_side(layout: WildsPlaceLayout, line: float, end: float, side: float) -> void:
	var tree: Vector2 = layout.at(line + 5.5 * end, 8.5 * side)
	var lamp: Vector2 = layout.at(line + 3.0 * end, 5.4 * side)

	layout.put(
		WildsPlaceParts.Part.COLLIDER, layout.at(line, 4.5 * side), 0.0, Vector3(1.3, 3.2, 1.3)
	)
	layout.plant_free(WildsFlora.Kind.BLOOM_TREE, tree, 0.85, 2.0)
	layout.put_free(WildsPlaceParts.Part.LAMP_POST, lamp, 0.0, 0.5)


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
	WildsVillageYards.plough(layout, lot)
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


static func _plant_tree(layout: WildsPlaceLayout, spot: Vector2) -> void:
	var kinds: Array[int] = ORCHARD + GROVE
	var kind: int = kinds[layout.random.randi() % kinds.size()]
	var size: float = layout.random.randf_range(0.75, 1.05)

	if not layout.yards.any(func(yard: WildsPlaceLot) -> bool: return yard.distance_to(spot) < 1.0):
		layout.plant_free(kind, spot, size, 2.4)


static func _plant_bush(layout: WildsPlaceLayout, spot: Vector2) -> void:
	var kind: int = WildsFlora.Kind.FLOWER_BUSH
	var size: float = layout.random.randf_range(0.5, 0.95)

	if layout.random.randf() < 0.5:
		kind = WildsFlora.Kind.BUSH

	if layout.random.randf() < 0.55:
		layout.plant_free(kind, spot, size, 1.0)


## Arvoredo em volta do muro, mais cheio perto dele.
static func _grove(layout: WildsPlaceLayout) -> void:
	for _try in GROVE_TRIES:
		var out: Vector2 = _grove_spot(layout)
		var kind: int = GROVE[layout.random.randi() % GROVE.size()]
		var size: float = layout.random.randf_range(1.1, 1.7)

		if out.x < layout.place.core_half or absf(out.y) > OPEN_VIEW:
			layout.plant_free(kind, layout.at(out.x, out.y), size, 3.0)


## Um ponto sorteado fora do muro, num dos quatro lados (metros fora do portão e de lado).
static func _grove_spot(layout: WildsPlaceLayout) -> Vector2:
	var line: float = layout.place.core_half
	var spread: float = WildsVillagePlan.OUTSKIRTS * 0.8
	var along: float = layout.random.randf_range(-1.35, 1.35) * line
	var away: float = line + 4.0 + pow(layout.random.randf(), 1.7) * spread
	var turn: int = layout.random.randi() % 4

	return Vector2(away, along).rotated(turn * PI * 0.5)
