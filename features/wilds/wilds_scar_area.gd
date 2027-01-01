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
## Amostras a mais por lado na varredura de uma pegada: o arredondamento das pontas e uma de folga
## de cada lado.
const SWEEP_MARGIN: float = 5.0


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

	return slices_of(samples_per_side * samples_per_side)


## As faixas (x de y) em que se varre o que fica debaixo de footprint (x, z do mundo) no chão de
## scar, com a folga de WildsScarGround.trench_area. Só conta com o tamanho: vale antes de o chão
## entrar na cena.
static func slices_under(scar: WildsScar, footprint: Rect2) -> Array[Vector2i]:
	var samples: Vector2 = (
		footprint.size * scar.ground.vertices_per_meter + Vector2.ONE * SWEEP_MARGIN
	)

	return slices_of(samples.x * samples.y)


## As faixas (x de y) em que se varre uma área de sample_count amostras.
static func slices_of(sample_count: float) -> Array[Vector2i]:
	var count: int = maxi(ceili(sample_count / SAMPLES_PER_SLICE), 1)
	var slices: Array[Vector2i] = []

	for index in count:
		slices.append(Vector2i(index, count))

	return slices


## O chão mais novo de scars que tem o ponto (um chão juntado entra depois dos que ele vai
## substituir); nenhum para quem está nos salões debaixo do mundo.
static func newest_at(scars: Array[WildsScar], point: Vector3) -> WildsScar:
	if WildsStreamer.is_underworld(point):
		return null

	for index in range(scars.size() - 1, -1, -1):
		if scars[index].rect.has_point(Vector2(point.x, point.z)):
			return scars[index]

	return null


## Os chões de scars que area encosta.
static func touching(scars: Array[WildsScar], area: Rect2) -> Array[WildsScar]:
	var touched: Array[WildsScar] = []

	for scar in scars:
		if scar.rect.intersects(area):
			touched.append(scar)

	return touched


## O quadrado do chão novo que a explosão abre, juntando os de scars que ela encosta; vazio se ela
## cabe num deles ou se passaria de MAX_SIDE.
static func to_open(
	scars: Array[WildsScar], center: Vector3, fireball: float, town: WildsClearing = null
) -> Rect2:
	var needed: Rect2 = _over_the_straw(scars, center, covering(center, fireball), town)
	var touched: Array[WildsScar] = touching(scars, needed)
	var merged: Rect2 = joining(touched, needed)
	var is_covered: bool = (
		touched.size() == 1 and touched[0].rect.encloses(of_ignition(center, fireball))
	)

	return Rect2() if is_covered or merged.size.x > MAX_SIDE else merged


## No trigo o fogo corre o talhão inteiro: o chão novo já nasce do maior tamanho que ainda é fino.
## ponytail: com outro chão perto fica o tamanho de sempre, e o fogo para na borda dele.
static func _over_the_straw(
	scars: Array[WildsScar], center: Vector3, needed: Rect2, town: WildsClearing
) -> Rect2:
	var side: float = WildsScar.FINE_SIDE
	var corner: Vector2 = (needed.get_center() / CELL).round() * CELL - Vector2.ONE * side / 2.0
	var field: Rect2 = Rect2(corner, Vector2.ONE * side)

	if not field.encloses(needed) or not touching(scars, field).is_empty():
		return needed

	return field if WheatFire.straw_at(center, field, town) > 0.0 else needed


## Quadrado que contém needed e os chões que ele encosta.
static func joining(touched: Array[WildsScar], needed: Rect2) -> Rect2:
	var bounds: Rect2 = needed

	for scar in touched:
		bounds = bounds.merge(scar.rect)

	return Rect2(bounds.position, Vector2.ONE * maxf(bounds.size.x, bounds.size.y))
