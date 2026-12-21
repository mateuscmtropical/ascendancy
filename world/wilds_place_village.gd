class_name WildsPlaceVillage
extends RefCounted
## Vila do plano do andar: põe no pedaço o que a planta dela (WildsVillagePlan) desenhou ali, mais o
## muro baixo em volta, e entrega as ruas ao shader do chão.


static func fill(sink: WildsPlaceSink) -> void:
	var layout: WildsPlaceLayout = sink.place.layout

	sink.chunk.street_map = layout.street_map
	WildsPlaceWall.fill(sink, WildsVillagePlan.wall_of(sink.place))
	layout.pieces.map(sink.put_planned)
	layout.plants.map(sink.plant)
