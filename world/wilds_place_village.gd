class_name WildsPlaceVillage
extends RefCounted
## Vila pequena: cerca baixa de madeira com duas porteiras, fonte no meio de um largo e as casas
## em roda dele, de frente para a fonte, com bancos, postes e uma banca.

const PALETTE: Array[int] = [
	WildsPlaceParts.Part.HOUSE_TERREA,
	WildsPlaceParts.Part.HOUSE_PEDRA,
	WildsPlaceParts.Part.HOUSE_CHALE,
	WildsPlaceParts.Part.HOUSE_TERREA_B,
	WildsPlaceParts.Part.HOUSE_PEDRA_B
]
const FENCE_INSET: float = 3.0
const FENCE_HEIGHT: float = 1.1
const GATE_GAP: float = 6.0
## Raio do largo até a fachada das casas, e o da segunda roda (casas atrás das primeiras).
const GREEN_RADIUS: float = 22.0
const OUTER_RADIUS: float = 50.0
const INNER_HOUSES: int = 9
const OUTER_HOUSES: int = 15
const BENCH_RADIUS: float = 7.0
const LAMPS: int = 4


static func fill(sink: WildsPlaceSink) -> void:
	var place: WildsPlace = sink.place
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)

	WildsPlaceWall.fill(sink, _fence(place, gate))
	sink.put(WildsPlaceParts.Part.FOUNTAIN_SMALL, place.center, 0.0)
	sink.put(WildsPlaceParts.Part.COLLIDER, place.center, 0.0, Vector3(4.0, 1.2, 4.0))
	sink.put(WildsPlaceParts.Part.STALL, place.center + gate.orthogonal() * 12.0, 0.0)
	WildsPlaceKit.supplies(sink, place.center - gate.orthogonal() * 12.0, 4)
	_ring_of_houses(sink, GREEN_RADIUS, INNER_HOUSES, gate, 0)
	_ring_of_houses(sink, OUTER_RADIUS, OUTER_HOUSES, gate, 1)

	for index in LAMPS:
		var angle: float = TAU * (index + 0.5) / LAMPS
		var out: Vector2 = Vector2.from_angle(angle)

		sink.put(WildsPlaceParts.Part.LAMP_POST, place.center + out * (GREEN_RADIUS - 3.0), 0.0)
		sink.put(
			WildsPlaceParts.Part.BENCH,
			place.center + out * BENCH_RADIUS,
			WildsPlaceSink.yaw_toward(-out)
		)


## Casas em roda do largo, de frente para a fonte; a rua que vem de cada porteira fica livre.
static func _ring_of_houses(
	sink: WildsPlaceSink, radius: float, count: int, gate: Vector2, ring: int
) -> void:
	var random: RandomNumberGenerator = sink.random_for(ring, 0, 11)

	for index in count:
		var angle: float = TAU * (index + 0.5 * ring) / count
		var out: Vector2 = Vector2.from_angle(angle)
		var part: int = PALETTE[random.randi() % PALETTE.size()]

		if absf(out.dot(gate)) < 0.94:
			sink.put_house(part, sink.place.center + out * radius, WildsPlaceSink.yaw_toward(-out))


static func _fence(place: WildsPlace, gate: Vector2) -> WildsPlaceWall.Spec:
	var spec: WildsPlaceWall.Spec = WildsPlaceWall.Spec.new()

	spec.rect = place.core().grow(-FENCE_INSET)
	spec.style = WildsPlaceWall.Style.FENCE
	spec.thickness = 0.18
	spec.height = FENCE_HEIGHT
	spec.piece_length = 4.0
	spec.gates = [gate, -gate]
	spec.gate_gap = GATE_GAP

	return spec
