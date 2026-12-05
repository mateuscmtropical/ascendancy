class_name MaskBrush
extends RefCounted
## Pincelada redonda na máscara de um BlastGround com o meio em cima de uma amostra: que bytes ela
## toca e quanto põe em cada um. O fogo dá milhares de pinceladas iguais por segundo e a conta delas
## é feita uma vez só.

## Até esta parte do raio a pincelada vai cheia; daí à borda ela some.
const FULL_SHARE: float = 0.55
## O meio da pincelada a menos disto (ao quadrado, em amostras) de uma amostra está em cima dela.
const ON_SAMPLE_SQUARED: float = 0.0001

## Distância de cada byte tocado ao do meio, na máscara.
var offsets: PackedInt32Array = []
## Quanto a pincelada põe em cada um, na ordem de offsets.
var values: PackedInt32Array = []


## radius em amostras; amount de -1 a 1; a máscara tem row_bytes por fileira e sample_bytes por
## amostra.
func _init(radius: float, amount: float, row_bytes: int, sample_bytes: int) -> void:
	var reach: int = ceili(radius)
	var side: int = reach * 2 + 1

	for spot in side * side:
		@warning_ignore("integer_division")
		var away: Vector2i = Vector2i(spot % side, spot / side) - Vector2i.ONE * reach
		var along: float = Vector2(away).length() / radius

		if along < 1.0:
			offsets.append(away.y * row_bytes + away.x * sample_bytes)
			values.append(roundi(amount * strength_at(along) * 255.0))


## A pincelada de radius e amount (como em _init) guardada em brushes, feita na primeira vez.
static func cached(
	brushes: Dictionary[Vector2, MaskBrush], radius: float, amount: float, row_bytes: int
) -> MaskBrush:
	var key: Vector2 = Vector2(radius, amount)

	if not brushes.has(key):
		brushes[key] = MaskBrush.new(radius, amount, row_bytes, BlastGround.MASK_CHANNELS)

	return brushes[key]


## Põe a pincelada em mask com o meio no byte middle: soma (is_added) ou só sobe o byte até ela.
func stamp(mask: PackedByteArray, middle: int, is_added: bool) -> void:
	for entry in offsets.size():
		var byte_index: int = middle + offsets[entry]
		var value: int = values[entry]
		var before: int = mask[byte_index]

		mask[byte_index] = clampi(before + value if is_added else maxi(before, value), 0, 255)


## Esta (queimado: só sobe) e heat (brasa, do mesmo raio: soma) de uma vez, com o meio no byte do
## queimado (middle): o byte da brasa de cada amostra é o do lado.
func stamp_with_heat(mask: PackedByteArray, middle: int, heat: MaskBrush) -> void:
	var heat_shift: int = BlastGround.HEAT_CHANNEL - BlastGround.BURN_CHANNEL

	for entry in offsets.size():
		var byte_index: int = middle + offsets[entry]
		var heat_index: int = byte_index + heat_shift

		mask[byte_index] = clampi(maxi(mask[byte_index], values[entry]), 0, 255)
		mask[heat_index] = clampi(mask[heat_index] + heat.values[entry], 0, 255)


## A pincelada que não cabe inteira (fits): amostra por amostra de area, sem as da folga clear. O
## queimado só sobe e a brasa soma.
static func paint_loose(
	mask: PackedByteArray,
	per_side: int,
	area: Rect2i,
	center: Vector2,
	reach: float,
	channel: int,
	amount: float,
	clear: Vector3
) -> void:
	for offset in area.size.x * area.size.y:
		@warning_ignore("integer_division")
		var step: Vector2i = Vector2i(offset % area.size.x, offset / area.size.x)
		var sample: Vector2 = Vector2(area.position + step)
		var along: float = sample.distance_to(center) / reach
		var byte_index: int = byte_of(sample, per_side, channel)
		var value: int = roundi(amount * strength_at(along) * 255.0)

		if along >= 1.0 or sample.distance_to(Vector2(clear.x, clear.y)) < clear.z:
			continue

		if channel == BlastGround.HEAT_CHANNEL:
			mask[byte_index] = clampi(mask[byte_index] + value, 0, 255)
		else:
			mask[byte_index] = maxi(mask[byte_index], clampi(value, 0, 255))


## O byte do canal na amostra mais perto de center, numa máscara de per_side amostras por lado.
static func byte_of(center: Vector2, per_side: int, channel: int) -> int:
	var sample: Vector2i = Vector2i(center.round())

	return (sample.y * per_side + sample.x) * BlastGround.MASK_CHANNELS + channel


## Amostras a até reach de center (em amostras), sem a fileira da borda (que fica na altura zero
## para emendar com o chão em volta).
static func area_of(center: Vector2, reach: float, per_side: int) -> Rect2i:
	var first: Vector2i = Vector2i((center - Vector2.ONE * reach).floor())
	var last: Vector2i = Vector2i((center + Vector2.ONE * reach).ceil())
	var inside: Rect2i = Rect2i(1, 1, per_side - 2, per_side - 2)

	return Rect2i(first, last - first + Vector2i.ONE).intersection(inside)


## Força da pincelada a along raios do meio (0 a 1).
static func strength_at(along: float) -> float:
	return 1.0 - smoothstep(FULL_SHARE, 1.0, along)


## A pincelada de raio reach em center (amostras) tem o meio em cima de uma amostra e cabe inteira
## no chão de per_side amostras por lado, sem a fileira da borda nem a folga clear (centro e raio)?
static func fits(center: Vector2, reach: float, per_side: int, clear: Vector3) -> bool:
	var sample: Vector2 = center.round()
	var inside: Rect2 = Rect2(1.0, 1.0, per_side - 2, per_side - 2)
	var is_clear_far: bool = (
		clear.z <= 0.0 or sample.distance_to(Vector2(clear.x, clear.y)) >= clear.z + reach
	)

	return (
		center.distance_squared_to(sample) < ON_SAMPLE_SQUARED
		and inside.encloses(Rect2(sample, Vector2.ONE).grow(ceilf(reach)))
		and is_clear_far
	)
