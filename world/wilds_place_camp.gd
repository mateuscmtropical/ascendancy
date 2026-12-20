class_name WildsPlaceCamp
extends RefCounted
## Acampamento e forte dos bandidos: a planta é do WildsCampLayout e do WildsFortLayout; aqui só se
## copia o que cai no pedaço. Os bandos em si são do CreatureWildSites; aqui só o cenário.


static func fill(sink: WildsPlaceSink) -> void:
	var layout: WildsPlaceLayout = sink.place.layout

	sink.chunk.street_map = layout.street_map
	layout.pieces.map(sink.put_planned)
	layout.plants.map(sink.plant)
