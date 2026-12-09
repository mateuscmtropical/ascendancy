class_name WildsPlaceSink
extends RefCounted
## Onde os geradores de lugar (cidade, posto, acampamento) põem as peças de um pedaço: cada peça
## cai no pedaço que contém o ponto dela (ela pode passar da borda), então um gerador pode rodar
## inteiro por pedaço e só o que é do pedaço fica. Sem nó; roda na thread que monta o pedaço.

const Part = WildsPlaceParts.Part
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

	generator.seed = WildsSeed.sub_seed(terrain.world_seed, terrain.floor_index, bx, bz, layer) + salt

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
	WildsFlora.append_transform(buffer, Vector3(local.x, place.floor_at(spot.x, spot.y) + lift, local.y), yaw, scale)
	chunk.places[part] = buffer


## Casa ou loja: a peça mais a massa simples que a substitui de longe.
func put_house(part: int, spot: Vector2, yaw: float) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var middle: Vector2 = spot - Vector2(sin(yaw), cos(yaw)) * size.z * 0.5

	put(part, spot, yaw)
	put(Part.PROXY, middle, yaw, size * Vector3(0.96, 0.85, 0.96), -0.1)


## Torre do muro com o meio em `spot` e a frente para `out`: a de pedra é uma casa (origem na
## fachada); a de madeira é forma simples (origem no meio da base).
func put_tower(part: int, spot: Vector2, out: Vector2) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)

	if WildsPlaceParts.is_house(part):
		put_house(part, spot + out * size.z * 0.5, yaw_toward(out))

		return

	put(part, spot, yaw_toward(out), WOOD_TOWER_SIZE)
	put(Part.COLLIDER, spot, yaw_toward(out), WOOD_TOWER_SIZE * Vector3(0.8, 1.0, 0.8))


## Direção no plano (x, z) para onde a frente (+Z) de uma peça girada em `yaw` aponta.
static func facing(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## Giro que põe a frente (+Z) de uma peça virada para `direction`.
static func yaw_toward(direction: Vector2) -> float:
	return atan2(direction.x, direction.y)
