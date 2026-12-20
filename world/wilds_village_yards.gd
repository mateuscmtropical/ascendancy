class_name WildsVillageYards
extends RefCounted
## O chão de cada casa da vila: flores no pé da fachada, quintal cercado atrás e o serviço que
## muda de casa para casa (horta, varal, pomar, lenha). Também ara e cerca as lavouras de fora.

const YARD_DEPTHS: Array[float] = [9.0, 6.5, 4.5]
const FENCE_PIECE: float = 2.4
const FENCE_HEIGHT: float = 1.0
const CROP_PIECE: float = 2.4
## Metros de uma fileira à outra.
const ROW_STEPS: Dictionary[int, float] = {
	WildsPlaceParts.Part.CROP_ROW: 1.35,
	WildsPlaceParts.Part.WHEAT: 1.15,
}
## Janela nas paredes lisas do modelo (as dos lados e a de trás), que sem ela viram empena cega:
## metros da fachada; quanto a parede recua do tamanho da casa (lado, fundo); altura do andar.
const WINDOW_DEPTHS: Array[float] = [2.7, 6.1]
const WALL_RECESS: Vector2 = Vector2(0.15, 0.6)
const STOREY: float = 3.1
const TWO_STOREY: Array[int] = [WildsPlaceParts.Part.HOUSE_CHALE, WildsPlaceParts.Part.HOUSE_TUDOR]
## O que fica na soleira das casas da rua de pedra, uma coisa por casa.
const DOORSTEP: Array[int] = [
	WildsPlaceParts.Part.FLOWER_TUB,
	WildsPlaceParts.Part.BENCH,
	WildsPlaceParts.Part.BARREL,
	WildsPlaceParts.Part.FLOWER_TUB,
	WildsPlaceParts.Part.CRATE,
]
const FLOWER_SIZE: Vector2 = Vector2(0.42, 0.62)


static func dress(layout: WildsPlaceLayout) -> void:
	for index in layout.houses.size():
		_dress_house(layout, layout.houses[index], index)


## Fileiras de horta ou de trigo no terreno inteiro, ao longo da largura.
static func plough(
	layout: WildsPlaceLayout, lot: WildsPlaceLot, part: int = WildsPlaceParts.Part.CROP_ROW
) -> void:
	for row in maxi(floori((lot.half.y * 2.0 - 1.6) / ROW_STEPS[part]), 1):
		var back: float = 1.3 + row * ROW_STEPS[part]

		_crop_row(layout, lot.at(0.9 - lot.half.x, back), lot.at(lot.half.x - 0.9, back), part)


static func fence_around(layout: WildsPlaceLayout, lot: WildsPlaceLot) -> void:
	_fence(layout, lot.at(-lot.half.x, 0.0), lot.at(lot.half.x, 0.0))
	_fence_behind(layout, lot)


static func _dress_house(layout: WildsPlaceLayout, lot: WildsPlaceLot, index: int) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(lot.facing)
	var part: int = DOORSTEP[index % DOORSTEP.size()]

	if not WildsPlaceParts.is_house(layout.house_parts[index]):
		return

	if WildsVillageTheme.of(layout.place)[&"has_blank_walls"]:
		_windows(layout, lot, layout.house_parts[index])

	for side: float in [-1.0, 1.0]:
		layout.put_on_street(part, lot.at((lot.half.x - 1.1) * side, -0.5), yaw, 0.45)
		_flowers(layout, lot.at((lot.half.x - 0.5) * side, -0.75))
		_flowers(layout, lot.at((lot.half.x + 0.75) * side, 1.6))
		_flowers(layout, lot.at((lot.half.x + 0.8) * side, lot.half.y * 1.2))

	for depth in YARD_DEPTHS:
		if _make_yard(layout, lot, depth, index):
			return


static func _windows(layout: WildsPlaceLayout, lot: WildsPlaceLot, house_part: int) -> void:
	var wall: float = lot.half.x - WALL_RECESS.x
	var back: float = lot.half.y * 2.0 - WALL_RECESS.y
	var side: Vector2 = lot.facing.orthogonal()
	var lifts: Array[float] = [0.0]

	if house_part == WildsPlaceParts.Part.TOWER_STONE:
		return

	if TWO_STOREY.has(house_part):
		lifts.append(STOREY)

	for lift in lifts:
		_window(layout, lot.at(wall, WINDOW_DEPTHS[0]), side, lift)
		_window(layout, lot.at(wall, WINDOW_DEPTHS[1]), side, lift)
		_window(layout, lot.at(-wall, WINDOW_DEPTHS[0]), -side, lift)
		_window(layout, lot.at(-wall, WINDOW_DEPTHS[1]), -side, lift)
		_window(layout, lot.at(-lot.half.x * 0.45, back), -lot.facing, lift)
		_window(layout, lot.at(lot.half.x * 0.45, back), -lot.facing, lift)


static func _window(layout: WildsPlaceLayout, spot: Vector2, out: Vector2, lift: float) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(out)

	layout.put(WildsPlaceParts.Part.SIDE_WINDOW, spot, yaw, Vector3.ONE, lift)


static func _flowers(layout: WildsPlaceLayout, spot: Vector2) -> void:
	var size: float = layout.random.randf_range(FLOWER_SIZE.x, FLOWER_SIZE.y)
	var kind: int = WildsFlora.Kind.FLOWER_BUSH

	if layout.random.randf() > 0.65:
		kind = WildsFlora.Kind.BUSH

	layout.plant_free(kind, spot, size, 0.3)


## Quintal cercado atrás da casa, se o chão de trás está livre até `depth` metros.
static func _make_yard(
	layout: WildsPlaceLayout, house: WildsPlaceLot, depth: float, index: int
) -> bool:
	var yard: WildsPlaceLot = WildsPlaceLot.new(
		house.at(0.0, house.half.y * 2.0 + depth * 0.5 + 0.2),
		house.facing,
		Vector2(house.half.x + 0.6, depth * 0.5)
	)
	var chores: Array[Callable] = [plough, _washing, _orchard, _woodshed]

	if not layout.fits(yard, 0.0):
		return false

	layout.yards.append(yard)
	_fence_behind(layout, yard)
	chores[index % chores.size()].call(layout, yard)

	return true


## Cerca nos fundos e nos dois lados; a frente é a casa.
static func _fence_behind(layout: WildsPlaceLayout, lot: WildsPlaceLot) -> void:
	var depth: float = lot.half.y * 2.0

	_fence(layout, lot.at(-lot.half.x, depth), lot.at(lot.half.x, depth))
	_fence(layout, lot.at(-lot.half.x, 0.0), lot.at(-lot.half.x, depth))
	_fence(layout, lot.at(lot.half.x, 0.0), lot.at(lot.half.x, depth))


static func _fence(layout: WildsPlaceLayout, from: Vector2, to: Vector2) -> void:
	for piece in _pieces_between(from, to, FENCE_PIECE):
		var spot: Vector2 = Vector2(piece.x, piece.y)
		var yaw: float = _yaw_along(from, to)

		layout.put(WildsPlaceParts.Part.FENCE, spot, yaw, Vector3(piece.z, FENCE_HEIGHT, 1.0))


static func _crop_row(layout: WildsPlaceLayout, from: Vector2, to: Vector2, part: int) -> void:
	for piece in _pieces_between(from, to, CROP_PIECE):
		var spot: Vector2 = Vector2(piece.x, piece.y)
		# A horta tem 1 m de comprimento e estica; o trigo já tem o da peça.
		var stretch: float = piece.z if part == WildsPlaceParts.Part.CROP_ROW else 1.0

		layout.take(spot, 0.8)
		layout.put(part, spot, _yaw_along(from, to), Vector3(stretch, 1.0, 1.0))


## Corta a linha em peças iguais de perto de `length` metros: x e z do meio e o comprimento.
static func _pieces_between(from: Vector2, to: Vector2, length: float) -> PackedVector3Array:
	var count: int = maxi(roundi(from.distance_to(to) / length), 1)
	var pieces: PackedVector3Array = PackedVector3Array()

	for index in count:
		var spot: Vector2 = from.lerp(to, (index + 0.5) / count)

		pieces.append(Vector3(spot.x, spot.y, from.distance_to(to) / count))

	return pieces


## Giro que leva o X da peça para o sentido da linha.
static func _yaw_along(from: Vector2, to: Vector2) -> float:
	return -(to - from).angle()


static func _washing(layout: WildsPlaceLayout, yard: WildsPlaceLot) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(yard.facing)
	var corner: Vector2 = yard.at(yard.half.x - 1.6, yard.half.y * 2.0 - 1.6)

	layout.put_free(WildsPlaceParts.Part.CLOTHESLINE, yard.at(0.0, yard.half.y), yaw, 1.4)
	layout.put_free(WildsPlaceParts.Part.BUCKET, yard.at(1.6, yard.half.y - 1.8), yaw, 0.3)
	layout.plant_free(
		WildsVillageDressing.kind_at(corner, WildsVillageDressing.ORCHARD), corner, 0.7, 1.2
	)


static func _orchard(layout: WildsPlaceLayout, yard: WildsPlaceLot) -> void:
	var kind: int = WildsVillageDressing.kind_at(yard.center, WildsVillageDressing.ORCHARD)

	for side: float in [-0.5, 0.5]:
		layout.plant_free(kind, yard.at(yard.half.x * side, yard.half.y * 1.1), 0.8, 1.4)


static func _woodshed(layout: WildsPlaceLayout, yard: WildsPlaceLot) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(yard.facing)
	var third: float = yard.half.x * 0.55
	var back: float = yard.half.y * 2.0

	layout.put_free(WildsPlaceParts.Part.WOODPILE, yard.at(-third, 1.3), yaw, 0.9)
	layout.put_free(WildsPlaceParts.Part.HAYSTACK, yard.at(third, back - 2.0), yaw, 1.5)
	layout.put_free(WildsPlaceParts.Part.WELL, yard.at(-third, back - 1.6), yaw, 1.2)
