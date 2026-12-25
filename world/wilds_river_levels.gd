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
## A foz fica a tantos metros da margem, dentro do lago grande.
const MOUTH_IN: float = 90.0
const LAKE_WATER_BELOW_GROUND: float = 1.2
## O chão do rio debaixo do lago grande, a tanto do espelho: a água dele fica escondida.
const BELOW_THE_LAKE: float = 0.4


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


## O rio acaba no lago grande: um pouco lá dentro, para a bacia da foz não cavar a praia. Nascido no
## lago, não existe (dois saíam dele para leste, um por cima do outro, num rasgo de 10 m).
static func until_lake(river: PackedVector3Array, great_lake: WildsGreatLake) -> PackedVector3Array:
	if great_lake == null:
		return river

	for step in river.size():
		var out: float = Vector2(river[step].x, river[step].z).distance_to(WildsGreatLake.CENTER)

		if out < WildsGreatLake.RADIUS - (0.0 if step == 0 else MOUTH_IN):
			return river.slice(0, step + 1)

	return river


## O rio com o leito descido do tanto que o lago grande corta o chão em cada nó. Sem isto a praia
## do lago baixava e a fita do rio ficava no ar, até 5 m acima dela.
static func cut(
	river: PackedVector3Array, smooth_height: Callable, great_lake: WildsGreatLake
) -> PackedVector3Array:
	var lowered: PackedVector3Array = river.duplicate()

	for step in river.size():
		var spot: Vector2 = Vector2(river[step].x, river[step].z)

		lowered[step].y -= _dug(spot, smooth_height, great_lake)

	return lowered


## Nível da água do laguinho em que o rio acaba, no meio center.
static func lake_level(
	river: PackedVector3Array, center: Vector2, smooth_height: Callable, great_lake: WildsGreatLake
) -> float:
	var ground: float = smooth_height.call(center.x, center.y)

	ground -= _dug(center, smooth_height, great_lake)

	return minf(water_at(river, river.size() - 1), ground - LAKE_WATER_BELOW_GROUND)


static func _dug(spot: Vector2, smooth_height: Callable, great_lake: WildsGreatLake) -> float:
	var ground: float = 0.0 if great_lake == null else smooth_height.call(spot.x, spot.y)

	if great_lake == null:
		return 0.0

	# Dentro do lago ele vai logo abaixo do espelho (a ilha também o esconde) e, se sai do outro
	# lado, sai ao nível do lago, não ao do fundo.
	var under: float = great_lake.water - BELOW_THE_LAKE

	if spot.distance_to(WildsGreatLake.CENTER) < WildsGreatLake.RADIUS:
		return maxf(ground - under, 0.0)

	return maxf(ground - maxf(great_lake.carve(spot, ground), under), 0.0)


## Se algum nó do rio cai no retângulo.
static func enters(river: PackedVector3Array, area: Rect2) -> bool:
	for node in river:
		if area.has_point(Vector2(node.x, node.z)):
			return true

	return false
