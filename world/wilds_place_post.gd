class_name WildsPlacePost
extends RefCounted
## Posto militar: muro de pedra com torre em cada canto e portão, torre de menagem no meio,
## alojamentos e pátio. O posto tomado pelos bandidos é o mesmo com trechos do muro caídos, sem
## portão, e no pátio tendas, fogueiras e as bandeiras deles (os bandos são do CreatureWildSites).

const WALL_INSET: float = 3.0
const WALL_HEIGHT: float = 6.5
const GATE_GAP: float = 22.4
const TAKEN_DECAY: float = 0.45
const BARRACKS: Array[int] = [
	WildsPlaceParts.Part.HOUSE_PEDRA,
	WildsPlaceParts.Part.HOUSE_PEDRA_B,
	WildsPlaceParts.Part.HOUSE_PEDRA
]
const BARRACK_PITCH: float = 12.0
const BARRACK_BACK_SHARE: float = 0.55
const YARD_SHARE: float = 0.5
const TAKEN_TENTS: int = 6


static func fill(sink: WildsPlaceSink) -> void:
	var place: WildsPlace = sink.place
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var spec: WildsPlaceWall.Spec = wall_of(place, gate, 0.0)

	spec.gate_part = WildsPlaceParts.Part.GATE
	WildsPlaceWall.fill(sink, spec)
	_keep_and_barracks(sink, gate)
	WildsPlaceKit.banner(sink, place.center + gate * 12.0, 0.0, WildsPlaceParts.Part.BANNER_RED)
	WildsPlaceKit.supplies(sink, place.center + gate.orthogonal() * place.core_half * YARD_SHARE, 6)
	sink.put(
		WildsPlaceParts.Part.LAMP_POST, place.center + gate * 8.0 + gate.orthogonal() * 5.0, 0.0
	)
	sink.put(
		WildsPlaceParts.Part.LAMP_POST, place.center + gate * 8.0 - gate.orthogonal() * 5.0, 0.0
	)


static func fill_taken(sink: WildsPlaceSink) -> void:
	var place: WildsPlace = sink.place
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var ring: float = place.core_half * YARD_SHARE

	WildsPlaceWall.fill(sink, wall_of(place, gate, TAKEN_DECAY))
	_keep_and_barracks(sink, gate)
	WildsPlaceKit.campfire(sink, place.center + gate * 14.0)
	WildsPlaceKit.campfire(sink, place.center + gate.orthogonal() * ring)
	WildsPlaceKit.banner(sink, place.center + gate * 9.0, 0.0, WildsPlaceParts.Part.BANNER_BANDIT)
	WildsPlaceKit.banner(
		sink, place.center + gate * (place.core_half + 2.0), 0.0, WildsPlaceParts.Part.BANNER_BANDIT
	)
	WildsPlaceKit.supplies(sink, place.center - gate.orthogonal() * ring, 7)

	for index in TAKEN_TENTS:
		var angle: float = gate.angle() + PI * (index + 0.5) / TAKEN_TENTS - PI * 0.5
		var spot: Vector2 = place.center + gate * 14.0 + Vector2.from_angle(angle) * ring * 0.8

		WildsPlaceKit.tent(sink, spot, place.center + gate * 14.0)


## O muro do posto; `decay` > 0 derruba trechos e torres (posto tomado).
static func wall_of(place: WildsPlace, gate: Vector2, decay: float) -> WildsPlaceWall.Spec:
	var spec: WildsPlaceWall.Spec = WildsPlaceWall.Spec.new()

	spec.rect = place.core().grow(-WALL_INSET)
	spec.style = WildsPlaceWall.Style.STONE
	spec.thickness = 1.6
	spec.height = WALL_HEIGHT
	spec.piece_length = 8.0
	spec.gates = [gate]
	spec.gate_gap = GATE_GAP
	spec.tower_part = WildsPlaceParts.Part.TOWER_STONE
	spec.decay = decay

	return spec


## Torre de menagem no meio e os alojamentos em fila no fundo, de frente para o portão.
static func _keep_and_barracks(sink: WildsPlaceSink, gate: Vector2) -> void:
	var place: WildsPlace = sink.place
	var yaw: float = WildsPlaceSink.yaw_toward(gate)
	var back: Vector2 = place.center - gate * place.core_half * BARRACK_BACK_SHARE
	var keep_depth: float = WildsPlaceParts.size_of(WildsPlaceParts.Part.TOWER_STONE).z

	sink.put_landmark(WildsPlaceParts.Part.TOWER_STONE, place.center + gate * keep_depth * 0.5, yaw)

	for index in BARRACKS.size():
		var aside: float = (index - (BARRACKS.size() - 1) * 0.5) * BARRACK_PITCH

		sink.put_landmark(BARRACKS[index], back + gate.orthogonal() * aside, yaw)
