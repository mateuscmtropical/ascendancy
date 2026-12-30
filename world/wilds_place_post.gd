class_name WildsPlacePost
extends RefCounted
## O que um posto de vigia põe nos pedaços do mundo: a planta (WildsPostLayout) e, no que os
## bandidos tomaram, as tendas, as fogueiras e as bandeiras deles no pátio. Muros, torres e casas
## são da cena (WatchPost); os bandos são do CreatureWildSites.

## As fogueiras dos bandidos (x, z nos eixos do posto) e o que fica em volta de cada uma: peça, para
## que lado (graus a partir do meio do posto) e a quantos metros. Tudo olha para o fogo.
const FIRES: Array[Vector2] = [Vector2(16.0, 23.0), Vector2(-23.0, 24.0), Vector2(20.0, -24.0)]
const ROUND_FIRE: Array[Array] = [
	[
		[WildsOutlawParts.Part.TENT_ROUND, -55.0, 8.0],
		[WildsOutlawParts.Part.TENT_RIDGE, 10.0, 7.4],
		[WildsOutlawParts.Part.TENT_RIDGE, 68.0, 7.8],
		[WildsOutlawParts.Part.STOOLS, 170.0, 2.6],
		[WildsOutlawParts.Part.MEAT_RACK, 120.0, 5.0],
		[WildsOutlawParts.Part.WEAPON_RACK, -110.0, 6.0],
	],
	[
		[WildsOutlawParts.Part.TENT_RIDGE, -50.0, 7.6],
		[WildsOutlawParts.Part.TENT_ROUND, 20.0, 8.0],
		[WildsOutlawParts.Part.STOOLS, 150.0, 2.6],
		[WildsOutlawParts.Part.LOOT_PILE, 80.0, 6.4],
		[WildsOutlawParts.Part.BONES, -120.0, 5.0],
	],
	[
		[WildsOutlawParts.Part.TENT_RIDGE, -20.0, 7.0],
		[WildsOutlawParts.Part.CAGE, 60.0, 5.6],
		[WildsOutlawParts.Part.STOOLS, 200.0, 2.6],
	],
]
## As bandeiras deles: dentro, à boca do portão e no meio da rua.
const FLAGS: Array[Vector2] = [
	Vector2(8.6, 59.2), Vector2(-8.6, 59.2), Vector2(6.0, 8.0), Vector2(-6.0, 8.0)
]
const LOOT: Array[Vector2] = [Vector2(-14.0, 14.0), Vector2(24.0, 12.0), Vector2(-20.0, -28.0)]
const LOOT_COUNT: int = 6


static func fill(sink: WildsPlaceSink) -> void:
	(sink.place.layout as WildsPostLayout).fill(sink)


static func fill_taken(sink: WildsPlaceSink) -> void:
	var layout: WildsPostLayout = sink.place.layout as WildsPostLayout

	layout.fill(sink)

	for index in FIRES.size():
		_camp(sink, layout.spot(FIRES[index].x, FIRES[index].y), ROUND_FIRE[index])

	for flag in FLAGS:
		WildsPlaceKit.banner(
			sink,
			layout.spot(flag.x, flag.y),
			layout.turned(0.0),
			WildsPlaceParts.Part.BANNER_BANDIT
		)

	for heap in LOOT:
		WildsPlaceKit.supplies(sink, layout.spot(heap.x, heap.y), LOOT_COUNT)


## Uma fogueira e o que os bandidos puseram em volta.
static func _camp(sink: WildsPlaceSink, fire: Vector2, things: Array) -> void:
	var out: float = (fire - sink.place.center).angle()

	sink.put(WildsOutlawParts.Part.FIRE, fire, 0.0)

	for thing: Array in things:
		var way: Vector2 = Vector2.from_angle(out + deg_to_rad(thing[1]))

		sink.put(thing[0], fire + way * thing[2], WildsPlaceSink.yaw_toward(-way))
