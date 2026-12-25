class_name WildsSwell
extends RefCounted
## Quanto os morros do campo crescem em cada ponto: cheios no campo aberto e no tamanho antigo em
## volta dos lugares do plano, das paradas da estrada, dos chefes, de Holdfast e dos Arcos Longos
## (as alturas de todos foram tiradas desse chão).
## A conta fica numa grade de CELL metros, feita uma vez ao nascer o relevo: a altura do chão é
## perguntada milhões de vezes.

const CELL: float = 64.0
## WildsTerrain.WORLD_HALF_SIZE e uma casa.
const HALF_SIZE: float = 5064.0
const SIDE: int = int(HALF_SIZE * 2.0 / CELL) + 2
## Metros em volta de um lugar com o chão antigo, e em quantos mais os morros crescem.
const KEPT: float = 50.0
const FADE: float = 150.0
const ARCHES_KEPT: float = 90.0
## De quantos em quantos pilares os arcos guardam o chão.
const PIER_STEP: int = 4

var _shares: PackedFloat32Array = PackedFloat32Array()


func _init(places: Array[WildsPlace], floor_index: int) -> void:
	_shares.resize(SIDE * SIDE)
	_shares.fill(1.0)

	for place in places:
		_keep(place.center, place.core_half + place.ring + KEPT)

	if floor_index != 0:
		return

	# O nível do lago grande sai da beira dele, e a ilha do templo, desse nível.
	_keep(WildsGreatLake.CENTER, WildsGreatLake.RADIUS)

	for site in BossGround.sites():
		_keep(site.origin, site.reach + KEPT)

	_keep(HoldfastGround.TREE, HoldfastGround.REACH + KEPT)

	for spot in WaysidePlan.spots():
		if not RoadBridges.has(spot.kind):
			_keep(spot.at, WaysidePlan.ROOM[spot.kind])

	for line in LongArches.lines:
		for index in range(0, line.piers.size(), PIER_STEP):
			_keep(Vector2(line.piers[index].x, line.piers[index].z), ARCHES_KEPT)


## 1 no campo aberto, 0 nos lugares.
func share_at(x: float, z: float) -> float:
	var column: float = clampf((x + HALF_SIZE) / CELL, 0.0, SIDE - 1.001)
	var row: float = clampf((z + HALF_SIZE) / CELL, 0.0, SIDE - 1.001)
	var first: int = int(row) * SIDE + int(column)
	var along: float = column - int(column)
	var near: float = lerpf(_shares[first], _shares[first + 1], along)
	var far: float = lerpf(_shares[first + SIDE], _shares[first + SIDE + 1], along)

	return lerpf(near, far, row - int(row))


func _keep(center: Vector2, reach: float) -> void:
	var middle: Vector2 = (center + Vector2.ONE * HALF_SIZE) / CELL
	var cells: float = (reach + FADE) / CELL

	for row in range(maxi(0, floori(middle.y - cells)), mini(SIDE, ceili(middle.y + cells) + 1)):
		for column in range(
			maxi(0, floori(middle.x - cells)), mini(SIDE, ceili(middle.x + cells) + 1)
		):
			var away: float = Vector2(column, row).distance_to(middle) * CELL
			var index: int = row * SIDE + column

			# Uma casa de folga: entre as casas da grade a conta é uma média.
			_shares[index] = minf(_shares[index], smoothstep(reach + CELL, reach + FADE, away))
