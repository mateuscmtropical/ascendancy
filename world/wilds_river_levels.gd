class_name WildsRiverLevels
extends RefCounted
## Leito e nível da água ao longo de um rio (nós x, leito, z da nascente à foz), como WildsRivers
## o traça: quanto o canal afunda, quanto dele a água ocupa, para que lado fica a margem e como
## leito e água descem até o lago.

const SOURCE_DEPTH: float = 0.9
const MOUTH_DEPTH: float = 2.4
## Parte da profundidade do canal que a água ocupa.
const WATER_FILL: float = 0.6
## O rio começa a descer para o nível do lago a este múltiplo do alcance da bacia.
const LAKE_APPROACH: float = 1.8


static func depth_at(step: int) -> float:
	return lerpf(SOURCE_DEPTH, MOUTH_DEPTH, float(step) / WildsRivers.MAX_STEPS)


static func water_at(river: PackedVector3Array, step: int) -> float:
	return river[step].y + depth_at(step) * WATER_FILL


## Para que lado fica a margem no nó: perpendicular ao rumo entre o nó anterior e o seguinte.
static func side_at(river: PackedVector3Array, step: int) -> Vector2:
	var before: Vector3 = river[maxi(step - 1, 0)]
	var after: Vector3 = river[mini(step + 1, river.size() - 1)]

	return Vector2(after.x - before.x, after.z - before.z).orthogonal().normalized()


## Água (x) e leito (y) de cada nó. A água nunca sobe rio abaixo e, ao chegar perto do lago
## (lake: centro em x e z, nível da água em y), desce até o nível dele antes de entrar no espelho,
## levando o leito junto: a fita do rio não fica pendurada acima da margem do lago.
static func into_lake(
	river: PackedVector3Array, lake: Vector3, lake_radius: float
) -> PackedVector2Array:
	var levels: PackedVector2Array = PackedVector2Array()
	var water: float = water_at(river, 0)
	var bed: float = river[0].y
	var lake_reach: float = lake_radius * WildsRivers.BANK_REACH

	for step in river.size():
		var distance: float = Vector2(river[step].x - lake.x, river[step].z - lake.z).length()
		var arrival: float = 1.0 - smoothstep(lake_reach, lake_reach * LAKE_APPROACH, distance)

		water = minf(water, lerpf(water_at(river, step), lake.y, arrival))
		bed = minf(minf(bed, river[step].y), water - depth_at(step) * WATER_FILL)
		levels.append(Vector2(water, bed))

	return levels
