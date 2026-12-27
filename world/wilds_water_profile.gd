class_name WildsWaterProfile
extends RefCounted
## Metadados gráficos da água de longe. O perfil nominal descreve o canal entre seus bancos;
## amostras do chão real nos vértices impedem margens falsas quando a foz atravessa uma lagoa
## (ou outro canal). Cada superfície mantém sua própria altura, mesmo quando as duas se cruzam.

## Pequena folga (m) para não alocar UV de chão onde a margem está seca por arredondamento.
const FLOOR_DEPTH_EPSILON: float = 0.02


static func river_depth_for_width(half_width: float) -> float:
	var along: float = clampf(
		inverse_lerp(WildsRivers.SOURCE_HALF_WIDTH, WildsRivers.MOUTH_HALF_WIDTH, half_width),
		0.0,
		1.0
	)

	return (
		lerpf(WildsRiverLevels.SOURCE_DEPTH, WildsRiverLevels.MOUTH_DEPTH, along)
		* WildsRiverLevels.WATER_FILL
	)


## Uma consulta de altura por vértice de rio/lagoa, não por pixel nem por quadro. Só reserva UV
## quando alguma amostra é positiva. O lago grande tem perfil analítico próprio, sem amostras.
static func sample_floor(chunk: WildsChunk, height_at: Callable) -> void:
	var origin: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE

	for index in chunk.water_vertices.size():
		var vertex: Vector3 = chunk.water_vertices[index]
		var depth: float

		if chunk.water_profile[index].y <= 0.0:
			continue

		depth = vertex.y - float(height_at.call(vertex.x + origin.x, vertex.z + origin.y))

		if depth <= FLOOR_DEPTH_EPSILON:
			continue

		if chunk.water_floor_profile.is_empty():
			chunk.water_floor_profile.resize(chunk.water_vertices.size())

		chunk.water_floor_profile[index] = Vector2(depth, 0.0)
