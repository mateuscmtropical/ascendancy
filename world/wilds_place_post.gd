class_name WildsPlacePost
extends RefCounted
## O que um posto de vigia põe nos pedaços do mundo: a planta (WildsPostLayout) e, no que os
## bandidos tomaram, as tendas, as fogueiras e as bandeiras deles no pátio. Muros, torres e casas
## são da cena (WatchPost); os bandos são do CreatureWildSites.

## Fogueiras dos bandidos: x, z nos eixos do posto e quantas tendas em volta.
const FIRES: Array[Vector3] = [
	Vector3(15.0, 23.0, 3.0), Vector3(-24.0, 25.0, 3.0), Vector3(22.0, -24.0, 1.0)
]
const TENT_AWAY: float = 6.4
const TENT_SPREAD: float = 1.25
## As bandeiras deles: dentro, à boca do portão e no meio da rua.
const FLAGS: Array[Vector2] = [
	Vector2(8.6, 62.0), Vector2(-8.6, 62.0), Vector2(6.0, 8.0), Vector2(-6.0, 8.0)
]
const LOOT: Array[Vector2] = [Vector2(-14.0, 14.0), Vector2(24.0, 12.0), Vector2(-20.0, -28.0)]
const LOOT_COUNT: int = 6


static func fill(sink: WildsPlaceSink) -> void:
	(sink.place.layout as WildsPostLayout).fill(sink)


static func fill_taken(sink: WildsPlaceSink) -> void:
	var layout: WildsPostLayout = sink.place.layout as WildsPostLayout

	layout.fill(sink)

	for fire in FIRES:
		var middle: Vector2 = layout.spot(fire.x, fire.y)
		var out: float = (middle - sink.place.center).angle()

		WildsPlaceKit.campfire(sink, middle)

		for index in int(fire.z):
			var angle: float = out + (index - (fire.z - 1.0) * 0.5) * TENT_SPREAD

			WildsPlaceKit.tent(sink, middle + Vector2.from_angle(angle) * TENT_AWAY, middle)

	for flag in FLAGS:
		WildsPlaceKit.banner(
			sink,
			layout.spot(flag.x, flag.y),
			layout.turned(0.0),
			WildsPlaceParts.Part.BANNER_BANDIT
		)

	for heap in LOOT:
		WildsPlaceKit.supplies(sink, layout.spot(heap.x, heap.y), LOOT_COUNT)
