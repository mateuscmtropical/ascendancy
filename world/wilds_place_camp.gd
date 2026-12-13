class_name WildsPlaceCamp
extends RefCounted
## Acampamento de bandidos (paliçada de toras, tendas em roda de uma fogueira, bandeira) e o forte
## deles (paliçada dupla, torres de madeira, portão, fileiras de tendas, tenda do chefe). Os bandos
## em si são do CreatureWildSites; aqui só o cenário. Tudo forma simples, pendente de modelo.

const WALL_INSET: float = 2.0
const PALISADE_HEIGHT: float = 3.6
const CAMP_GATE: float = 6.0
const TENT_RING_SHARE: float = 0.55
const TENT_SPACING: float = 9.0
## Forte: a segunda paliçada fica este tanto para dentro, mais alta.
const INNER_INSET: float = 16.0
const INNER_HEIGHT: float = 4.6
const FORT_GATE: float = 9.0
const TOWER_SPACING: float = 56.0
const ROW_PITCH: Vector2 = Vector2(13.0, 15.0)
const YARD_SHARE: float = 0.86
const CHIEF_TENT_SCALE: float = 2.4
const FIRE_EVERY: int = 4


static func fill(sink: WildsPlaceSink) -> void:
	var place: WildsPlace = sink.place
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var ring: float = (place.core_half - WALL_INSET) * TENT_RING_SHARE
	var tents: int = maxi(floori(TAU * ring / TENT_SPACING), 3)

	WildsPlaceWall.fill(sink, _palisade(place, WALL_INSET, PALISADE_HEIGHT, gate, CAMP_GATE, -1))
	WildsPlaceKit.campfire(sink, place.center)
	WildsPlaceKit.banner(sink, place.center + gate * 5.0, 0.0, WildsPlaceParts.Part.BANNER_BANDIT)
	WildsPlaceKit.supplies(sink, place.center - gate * (ring + 6.0), 5)

	for index in tents:
		var angle: float = TAU * (index + 0.5) / tents

		WildsPlaceKit.tent(sink, place.center + Vector2.from_angle(angle) * ring, place.center)


static func fill_stronghold(sink: WildsPlaceSink) -> void:
	var place: WildsPlace = sink.place
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var outer: WildsPlaceWall.Spec = _palisade(
		place, WALL_INSET, PALISADE_HEIGHT, gate, FORT_GATE, WildsPlaceParts.Part.TOWER_WOOD
	)
	var inner: WildsPlaceWall.Spec = _palisade(
		place, INNER_INSET, INNER_HEIGHT, gate, FORT_GATE, WildsPlaceParts.Part.TOWER_WOOD
	)
	var yard: float = (place.core_half - INNER_INSET) * YARD_SHARE
	var columns: int = maxi(floori(yard * 2.0 / ROW_PITCH.x), 1)
	var rows: int = maxi(floori(yard * 2.0 / ROW_PITCH.y), 1)

	outer.tower_every = TOWER_SPACING
	WildsPlaceWall.fill(sink, outer)
	WildsPlaceWall.fill(sink, inner)
	WildsPlaceKit.tent(sink, place.center, place.center + gate * 10.0, CHIEF_TENT_SCALE)
	WildsPlaceKit.banner(sink, place.center + gate * 9.0, 0.0, WildsPlaceParts.Part.BANNER_BANDIT)
	WildsPlaceKit.banner(
		sink, place.center + gate * (place.core_half + 3.0), 0.0, WildsPlaceParts.Part.BANNER_BANDIT
	)

	for index in columns * rows:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(index % columns + 0.5, index / columns + 0.5)
		var spot: Vector2 = place.center - Vector2.ONE * yard + cell * ROW_PITCH

		_yard_cell(sink, spot, index)


## Uma casa do pátio do forte: tenda, ou fogueira a cada tantas; o meio fica para a tenda do chefe.
static func _yard_cell(sink: WildsPlaceSink, spot: Vector2, index: int) -> void:
	if spot.distance_to(sink.place.center) < TENT_SPACING * 1.6:
		return

	if index % FIRE_EVERY == FIRE_EVERY - 1:
		WildsPlaceKit.campfire(sink, spot)
		WildsPlaceKit.supplies(sink, spot + Vector2(3.5, 3.0), 3)

		return

	WildsPlaceKit.tent(sink, spot, sink.place.center)


static func _palisade(
	place: WildsPlace, inset: float, height: float, gate: Vector2, gap: float, tower: int
) -> WildsPlaceWall.Spec:
	var spec: WildsPlaceWall.Spec = WildsPlaceWall.Spec.new()

	spec.rect = place.core().grow(-inset)
	spec.style = WildsPlaceWall.Style.PALISADE
	spec.thickness = 0.6
	spec.height = height
	spec.piece_length = 6.0
	spec.gates = [gate]
	spec.gate_gap = gap
	spec.tower_part = tower

	return spec
