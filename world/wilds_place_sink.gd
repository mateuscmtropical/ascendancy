class_name WildsPlaceSink
extends RefCounted
## Onde os geradores de lugar (cidade, posto, acampamento) põem as peças de um pedaço: cada peça
## cai no pedaço que contém o ponto dela (ela pode passar da borda), então um gerador pode rodar
## inteiro por pedaço e só o que é do pedaço fica. Sem nó; roda na thread que monta o pedaço.

const Part = WildsPlaceParts.Part

## Chão da peça: o miolo é plano na altura do lugar.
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


## Ponto do plano (x, z do mundo) a partir do centro do lugar.
func at(offset: Vector2) -> Vector2:
	return place.center + offset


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
	WildsFlora.append_transform(buffer, Vector3(local.x, place.height + lift, local.y), yaw, scale)
	chunk.places[part] = buffer


## Casa ou loja: a peça mais a massa simples que a substitui de longe.
func put_house(part: int, spot: Vector2, yaw: float) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var middle: Vector2 = spot - Vector2(sin(yaw), cos(yaw)) * size.z * 0.5

	put(part, spot, yaw)
	put(Part.PROXY, middle, yaw, size * Vector3(0.96, 0.85, 0.96), -0.1)


## Planta do mundo (árvore de rua) no ponto: entra na flora do pedaço, com tronco e tudo.
func plant(kind: WildsFlora.Kind, spot: Vector2, size: float) -> void:
	var local: Vector2 = spot - area.position
	var key: int = WildsFlora.kind_key(kind, 0)
	var buffer: PackedFloat32Array
	var rule: WildsFloraRule = WildsFlora.rules()[kind]

	if not area.has_point(spot):
		return

	buffer = chunk.flora.get(key, PackedFloat32Array())
	WildsFlora.append_transform(
		buffer, Vector3(local.x, place.height - rule.sink * size, local.y), 0.0, Vector3.ONE * size
	)
	chunk.flora[key] = buffer

	if rule.trunk_radius > 0.0:
		chunk.obstacles.append(Vector3(local.x, rule.trunk_radius * size, local.y))
		chunk.obstacle_feet.append(local)


## Direção no plano (x, z) para onde a frente (+Z) de uma peça girada em `yaw` aponta.
static func facing(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## Giro que põe a frente (+Z) de uma peça virada para `direction`.
static func yaw_toward(direction: Vector2) -> float:
	return atan2(direction.x, direction.y)
