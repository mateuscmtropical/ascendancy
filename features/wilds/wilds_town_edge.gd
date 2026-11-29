class_name WildsTownEdge
extends RefCounted
## Onde o estrago do mundo gerado para: a pegada das cenas fixas (cidade, lavouras e campo de
## ruínas do hub, footprint_rects da WildsClearing). Lá dentro o chão de cratera não aparece, não
## pega fogo nem afunda a colisão, e a cratera encolhe para a borda dela não chegar. Sem clareira
## (null), nada é cena fixa.

## Tamanho do vetor town_rects nos shaders do chão (wilds_ground e wilds_scar).
const SHADER_RECTS: int = 4


## O ponto (x, z do mundo) cai na pegada?
static func contains(town: WildsClearing, point: Vector2) -> bool:
	return town != null and town.distance_to_footprint(point.x, point.y) <= 0.0


## A área encosta na pegada?
static func touches(town: WildsClearing, area: Rect2) -> bool:
	return (
		town != null
		and town.footprint_rects.any(
			func(footprint: Rect2) -> bool: return footprint.intersects(area)
		)
	)


## Raio de cratera em center encolhido para a borda levantada não entrar na pegada.
static func fit_crater(town: WildsClearing, center: Vector3, radius: float) -> float:
	if town == null:
		return radius

	return minf(radius, town.distance_to_footprint(center.x, center.z) / BlastGround.RIM_REACH)


## A pegada no formato dos shaders (x mínimo, z mínimo, x máximo, z máximo), SHADER_RECTS
## retângulos (os que sobram zerados).
static func shader_rects(town: WildsClearing) -> PackedVector4Array:
	var rects: PackedVector4Array = PackedVector4Array()

	for footprint in town.footprint_rects if town else []:
		rects.append(
			Vector4(footprint.position.x, footprint.position.y, footprint.end.x, footprint.end.y)
		)

	rects.resize(SHADER_RECTS)

	return rects


## Quantos retângulos da pegada valem nos shaders.
static func shader_rect_count(town: WildsClearing) -> int:
	return mini(town.footprint_rects.size(), SHADER_RECTS) if town else 0
