class_name WildsTownEdge
extends RefCounted
## Onde o estrago do mundo gerado para: o pé do muro, os portões e as lavouras das cenas fixas
## (kept_rects; o campo aberto não conta). Lá dentro o chão de cratera
## não aparece, não pega fogo nem afunda a colisão, e a cratera encolhe para a borda dela não
## chegar. Sem clareira (null), nada é cena fixa.

## Cratera menor que isto (encolhida pela pegada de uma cena fixa) nem é cavada.
const MIN_CRATER_RADIUS: float = 0.5
## Mais alto que o raio e isto do chão, o estouro não chega nele.
const AIR_ROOM: float = 2.0
## Tamanho do vetor town_rects nos shaders do chão (wilds_ground e wilds_scar).
const SHADER_RECTS: int = 4
## Quanto o chão de cratera fica abaixo da cidade onde nenhum pedaço é carregado: ele é sólido, e
## a cripta da catedral desce a quase 5 m.
const HIDDEN_DROP: float = WildsScarCollision.COLLISION_DROP


## Onde nenhuma cratera mexe: as cenas fixas, o pé do muro e o que fica em volta dos portões.
static func kept_rects(town: WildsClearing) -> Array[Rect2]:
	return town.built_rects() + town.gate_rects


## O ponto (x, z do mundo) cai na pegada?
static func contains(town: WildsClearing, point: Vector2) -> bool:
	return town != null and town.distance_to_kept(point.x, point.y) <= 0.0


## A área encosta na pegada?
static func touches(town: WildsClearing, area: Rect2) -> bool:
	return (
		town != null
		and kept_rects(town).any(func(built: Rect2) -> bool: return built.intersects(area))
	)


## Raio de cratera em center encolhido para a borda levantada não entrar na pegada; 0 se sobra
## pequena demais para cavar. Estouro num telhado, numa ponte ou no convés da Old Barrow não cava o
## chão que está lá embaixo.
static func fit_crater(scars: WildsScars, center: Vector3, radius: float) -> float:
	var town: WildsClearing = scars.town()

	if center.y - scars.height_at(center) > radius + AIR_ROOM:
		return 0.0

	var room: float = _room_at(town, center.x, center.z) if town != null else INF
	var fitted: float = minf(radius, room / BlastGround.RIM_REACH)

	return fitted if fitted >= MIN_CRATER_RADIUS else 0.0


## Metros até a cena fixa mais perto, contando as peças feitas à mão fora da vila: uma cratera
## debaixo do calçamento de Glasshaven ou do elo de Westfold deixava tudo no ar.
static func _room_at(town: WildsClearing, x: float, z: float) -> float:
	var room: float = town.distance_to_kept(x, z)

	if town.trails != null:
		room = minf(room, WildsPlace.distance_to_rect(GlasshavenSite.paved(), x, z))
		room = minf(room, WildsPlace.distance_to_rect(WestfoldSite.FOOT, x, z))

	return room


## A pegada no formato dos shaders (x mínimo, z mínimo, x máximo, z máximo), SHADER_RECTS
## retângulos (os que sobram zerados).
static func shader_rects(town: WildsClearing) -> PackedVector4Array:
	var rects: PackedVector4Array = PackedVector4Array()

	for built in kept_rects(town) if town else []:
		rects.append(Vector4(built.position.x, built.position.y, built.end.x, built.end.y))

	rects.resize(SHADER_RECTS)

	return rects


## Quantos retângulos da pegada valem nos shaders.
static func shader_rect_count(town: WildsClearing) -> int:
	return mini(kept_rects(town).size(), SHADER_RECTS) if town else 0


## Chão liso no lugar do pedaço todo escondido pela cidade, que nunca é carregado e onde nada do
## chão de cratera aparece; null fora dela.
static func hidden_chunk(town: WildsClearing, coords: Vector2i) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(coords)

	if town == null or not town.is_area_hidden(chunk.area()):
		return null

	chunk.heights.resize(WildsChunk.SAMPLES_PER_SIDE * WildsChunk.SAMPLES_PER_SIDE)
	chunk.heights.fill(town.ground_height - HIDDEN_DROP)
	chunk.colors.resize(chunk.heights.size())
	chunk.colors.fill(Color.WHITE)

	return chunk
