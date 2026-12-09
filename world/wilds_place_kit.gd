class_name WildsPlaceKit
extends RefCounted
## Conjuntos pequenos de peças que vários lugares repetem: fogueira, tenda, mastro com bandeira,
## pilha de caixas. Formas simples, pendentes de modelo (WildsPlaceParts).

const TENT_SIZE: Vector3 = Vector3(3.4, 2.3, 4.4)
const FIRE_LOGS: int = 5
const FIRE_LOG_SIZE: Vector3 = Vector3(0.5, 1.1, 0.5)
const FLAME_SIZE: Vector3 = Vector3(0.8, 1.3, 0.8)
const SEAT_DISTANCE: float = 1.9
const POLE_HEIGHT: float = 4.2
const POLE_SIZE: Vector3 = Vector3(0.28, POLE_HEIGHT, 0.28)
const BANNER_LIFT: float = 3.3
const STACK_STEP: float = 0.95


## Fogueira: toras em roda (cada uma um banco) e a chama no meio.
static func campfire(sink: WildsPlaceSink, spot: Vector2) -> void:
	for index in FIRE_LOGS:
		var angle: float = TAU * index / FIRE_LOGS
		var seat: Vector2 = spot + Vector2.from_angle(angle) * SEAT_DISTANCE

		sink.put(WildsPlaceParts.Part.LOG, seat, angle, FIRE_LOG_SIZE * Vector3(1.0, 0.45, 1.0))

	sink.put(WildsPlaceParts.Part.LOG, spot, 0.0, FIRE_LOG_SIZE * Vector3(1.4, 0.25, 1.4))
	sink.put(WildsPlaceParts.Part.FLAME, spot, 0.0, FLAME_SIZE, 0.2)


## Tenda com a boca virada para `toward`.
static func tent(sink: WildsPlaceSink, spot: Vector2, toward: Vector2, scale: float = 1.0) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(toward - spot)
	var part: int = (
		WildsPlaceParts.Part.TENT_B
		if sink.random_at(spot).randf() < 0.3
		else WildsPlaceParts.Part.TENT_A
	)

	sink.put(part, spot, yaw, TENT_SIZE * scale)
	sink.put(WildsPlaceParts.Part.COLLIDER, spot, yaw, TENT_SIZE * scale * Vector3(0.8, 0.7, 0.9))


## Mastro de tora com a bandeira pendurada no alto.
static func banner(sink: WildsPlaceSink, spot: Vector2, yaw: float, part: int) -> void:
	sink.put(WildsPlaceParts.Part.LOG, spot, 0.0, POLE_SIZE)
	sink.put(part, spot, yaw, Vector3.ONE * 1.3, BANNER_LIFT)


## Caixas e barris amontoados em volta de `spot`.
static func supplies(sink: WildsPlaceSink, spot: Vector2, count: int) -> void:
	var random: RandomNumberGenerator = sink.random_at(spot)

	for index in count:
		var part: int = (
			WildsPlaceParts.Part.BARREL if random.randf() < 0.5 else WildsPlaceParts.Part.CRATE
		)
		var offset: Vector2 = Vector2(index % 3, index / 3) * STACK_STEP

		sink.put(part, spot + offset, random.randf() * TAU)
