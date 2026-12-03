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
