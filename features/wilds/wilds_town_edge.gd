class_name WildsTownEdge
extends RefCounted
## Onde o estrago do mundo gerado para: a pegada das cenas fixas (cidade e lavouras do hub,
## footprint_rects da WildsClearing; o campo aberto não conta). Lá dentro o chão de cratera não
## aparece, não pega fogo nem afunda a colisão, e a cratera encolhe para a borda dela não chegar.
## Sem clareira (null), nada é cena fixa.

## Cratera menor que isto (encolhida pela pegada de uma cena fixa) nem é cavada.
const MIN_CRATER_RADIUS: float = 0.5
## Tamanho do vetor town_rects nos shaders do chão (wilds_ground e wilds_scar).
const SHADER_RECTS: int = 4


## O ponto (x, z do mundo) cai na pegada?
static func contains(town: WildsClearing, point: Vector2) -> bool:
	return town != null and town.distance_to_town(point.x, point.y) <= 0.0


## A área encosta na pegada?
static func touches(town: WildsClearing, area: Rect2) -> bool:
	return (
		town != null
		and town.footprint_rects.any(
			func(footprint: Rect2) -> bool: return footprint.intersects(area)
		)
	)


## Raio de cratera em center encolhido para a borda levantada não entrar na pegada; 0 se sobra
## pequena demais para cavar.
static func fit_crater(town: WildsClearing, center: Vector3, radius: float) -> float:
	var room: float = town.distance_to_town(center.x, center.z) if town != null else INF
	var fitted: float = minf(radius, room / BlastGround.RIM_REACH)

	return fitted if fitted >= MIN_CRATER_RADIUS else 0.0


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
