class_name WildsPlaceSink
extends RefCounted
## Onde os geradores de lugar (cidade, posto, acampamento) põem as peças de um pedaço: cada peça
## cai no pedaço que contém o ponto dela (ela pode passar da borda), então um gerador pode rodar
## inteiro por pedaço e só o que é do pedaço fica. Sem nó; roda na thread que monta o pedaço.

## Desnível do chão sob uma casa a partir do qual ela não é posta.
const LEVEL_TOLERANCE: float = 0.25
const WOOD_TOWER_SIZE: Vector3 = Vector3(4.0, 9.0, 4.0)

var place: WildsPlace
var chunk: WildsChunk
var terrain: WildsTerrain
var area: Rect2


func _init(of_place: WildsPlace, of_chunk: WildsChunk, of_terrain: WildsTerrain) -> void:
	place = of_place
	chunk = of_chunk
	terrain = of_terrain
	area = of_chunk.area()


## Sorteio do lugar para o bloco (bx, bz): o mesmo em todo pedaço que o gera.
func random_for(bx: int, bz: int, salt: int = 0) -> RandomNumberGenerator:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var layer: int = WildsSeed.Layer.PLACE * WildsSeed.KIND_LAYER_STEP + place.id

	generator.seed = (
		WildsSeed.sub_seed(terrain.world_seed, terrain.floor_index, bx, bz, layer) + salt
	)

	return generator


## Sorteio próprio do ponto (o mesmo em todo pedaço que gera a peça dali).
func random_at(spot: Vector2) -> RandomNumberGenerator:
	return random_for(roundi(spot.x * 4.0), roundi(spot.y * 4.0), 5)


## Põe uma peça em `spot` (x, z do mundo), girada em torno de Y, na escala dada e `lift` acima do
## chão do lugar.
func put(
	part: int, spot: Vector2, yaw: float, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	var local: Vector2 = spot - area.position
	var buffer: PackedFloat32Array

	if not area.has_point(spot):
		return

	buffer = chunk.places.get(part, PackedFloat32Array())
	WildsFlora.append_transform(
		buffer, Vector3(local.x, place.floor_at(spot.x, spot.y) + lift, local.y), yaw, scale
	)
	chunk.places[part] = buffer


## O chão é plano em volta de `spot` (não é rampa entre dois patamares): ali se constrói.
func is_level(spot: Vector2, reach: float) -> bool:
	var floor_here: float = place.floor_at(spot.x, spot.y)
	var ahead: Vector2 = spot + place.terrace_axis * reach
	var behind: Vector2 = spot - place.terrace_axis * reach
	var step: float = maxf(
		absf(place.floor_at(ahead.x, ahead.y) - floor_here),
		absf(place.floor_at(behind.x, behind.y) - floor_here)
	)

	return step < LEVEL_TOLERANCE


## Quanto o chão desce de `spot` até a ponta mais baixa de uma peça comprida (muro na rampa): a
## peça afunda isso para não ficar vão embaixo dela.
func drop_along(spot: Vector2, along: Vector2, half_length: float) -> float:
	var ahead: Vector2 = spot + along * half_length
	var behind: Vector2 = spot - along * half_length
	var lowest: float = minf(place.floor_at(ahead.x, ahead.y), place.floor_at(behind.x, behind.y))

	return maxf(place.floor_at(spot.x, spot.y) - lowest, 0.0)


## Peça da planta de um lugar (WildsPlaceLayout.pieces), no chão de verdade do ponto: fora do miolo
## ele já voltou ao relevo natural.
func put_planned(piece: Array) -> void:
	var spot: Vector2 = piece[1]

	if area.has_point(spot):
		var rise: float = chunk.height_at(spot.x, spot.y) - place.floor_at(spot.x, spot.y)

		put(piece[0], spot, piece[2], piece[3], piece[4] + rise)


## Planta da planta do lugar (WildsPlaceLayout.plants), com as do mundo.
func plant(entry: Array) -> void:
	var spot: Vector2 = entry[1]

	if area.has_point(spot):
		WildsFlora.stand(chunk, entry[0], spot - area.position, entry[2], spot.x + spot.y)


## Casa ou loja. Na rampa entre dois patamares não se constrói (a casa ficaria enterrada de um lado
## e no ar do outro). A massa de longe quem desenha é a vista (WildsPlaceView).
func put_house(part: int, spot: Vector2, yaw: float) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var middle: Vector2 = spot - Vector2(sin(yaw), cos(yaw)) * size.z * 0.5

	if not is_level(middle, maxf(size.x, size.z) * 0.5):
		return

	put(part, spot, yaw)


## Prédio que não pode faltar (torre de menagem, catedral): se `spot` cai numa rampa, vai para o
## patamar mais perto ao longo do eixo dos patamares.
func put_landmark(part: int, spot: Vector2, yaw: float) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var reach: float = maxf(size.x, size.z)
	var shift: Vector2 = place.terrace_axis * (place.ramp * 0.5 + reach + 1.0)
	var middle: Vector2 = spot - facing(yaw) * size.z * 0.5
	var options: Array[Vector2] = [Vector2.ZERO, shift, -shift]
	var level: Array[Vector2] = options.filter(
		func(option: Vector2) -> bool: return is_level(middle + option, reach * 0.5)
	)

	if not level.is_empty():
		put_house(part, spot + level[0], yaw)


## Torre do muro com o meio em `spot` e a frente para `out`: a de pedra é uma casa (origem na
## fachada); a de madeira é forma simples (origem no meio da base).
func put_tower(part: int, spot: Vector2, out: Vector2) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)

	if WildsPlaceParts.is_house(part):
		put_house(part, spot + out * size.z * 0.5, yaw_toward(out))

		return

	put(part, spot, yaw_toward(out), WOOD_TOWER_SIZE)
	put(
		WildsPlaceParts.Part.COLLIDER,
		spot,
		yaw_toward(out),
		WOOD_TOWER_SIZE * Vector3(0.8, 1.0, 0.8)
	)


## Direção no plano (x, z) para onde a frente (+Z) de uma peça girada em `yaw` aponta.
static func facing(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## Giro que põe a frente (+Z) de uma peça virada para `direction`.
static func yaw_toward(direction: Vector2) -> float:
	return atan2(direction.x, direction.y)
