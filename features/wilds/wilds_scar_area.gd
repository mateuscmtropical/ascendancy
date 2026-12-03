class_name WildsScarArea
extends RefCounted
## Quanto de chão de cratera uma explosão pede no mundo gerado (WildsScars): quadrados com os cantos
## na grade de 2 m dos pedaços. fireball é o raio da explosão (ExplosionEffect.blast_radius_of).

## Quanto o chão de cratera passa do alcance do fogo da explosão: o fogo que se espalha morre antes
## de chegar na borda.
const FIRE_MARGIN: float = 8.0
const CELL: float = WildsChunk.CELL
const MAX_SIDE: float = 512.0
## Quantas amostras do chão cada faixa de cratera ou queimado pega.
const SAMPLES_PER_SLICE: int = 1000


## Cobre a cratera, o queimado e o fogo de uma explosão em center.
static func covering(center: Vector3, fireball: float) -> Rect2:
	var reach: float = fireball * ExplosionSpell.FIRE_SHARE + FIRE_MARGIN
	var first: Vector2 = (Vector2(center.x, center.z) - Vector2.ONE * reach) / CELL
	var last: Vector2 = (Vector2(center.x, center.z) + Vector2.ONE * reach) / CELL
	var corner: Vector2 = first.floor() * CELL
	var size: Vector2 = last.ceil() * CELL - corner

	return Rect2(corner, Vector2.ONE * maxf(size.x, size.y))


## Onde a explosão acende o fogo (sem a folga para ele se espalhar): cabendo num chão que já existe,
## a explosão usa esse chão.
static func of_ignition(center: Vector3, fireball: float) -> Rect2:
	var reach: float = fireball * ExplosionSpell.FIRE_SHARE

	return Rect2(center.x - reach, center.z - reach, reach * 2.0, reach * 2.0)


## As faixas (x de y) em que se cava uma área de raio reach (metros) no chão de scar.
static func slices_for(scar: WildsScar, reach: float) -> Array[Vector2i]:
	var samples_per_side: float = reach * 2.0 * scar.ground.vertices_per_meter
	var count: int = maxi(ceili(samples_per_side * samples_per_side / SAMPLES_PER_SLICE), 1)
	var slices: Array[Vector2i] = []

	for index in count:
		slices.append(Vector2i(index, count))

	return slices


## Os chões de scars que area encosta.
static func touching(scars: Array[WildsScar], area: Rect2) -> Array[WildsScar]:
	var touched: Array[WildsScar] = []

	for scar in scars:
		if scar.rect.intersects(area):
			touched.append(scar)

	return touched


## O quadrado do chão novo que a explosão abre, juntando os de scars que ela encosta; vazio se ela
## cabe num deles ou se passaria de MAX_SIDE.
static func to_open(scars: Array[WildsScar], center: Vector3, fireball: float) -> Rect2:
	var needed: Rect2 = covering(center, fireball)
	var touched: Array[WildsScar] = touching(scars, needed)
	var merged: Rect2 = joining(touched, needed)
	var is_covered: bool = (
		touched.size() == 1 and touched[0].rect.encloses(of_ignition(center, fireball))
	)

	return Rect2() if is_covered or merged.size.x > MAX_SIDE else merged


## Quadrado que contém needed e os chões que ele encosta.
static func joining(touched: Array[WildsScar], needed: Rect2) -> Rect2:
	var bounds: Rect2 = needed

	for scar in touched:
		bounds = bounds.merge(scar.rect)

	return Rect2(bounds.position, Vector2.ONE * maxf(bounds.size.x, bounds.size.y))
