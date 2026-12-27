class_name WildsChunk
extends RefCounted
## Um pedaço quadrado do mundo gerado, já calculado: só dados (alturas, malha, água, plantas,
## bichos), sem nó de cena. Quem desenha é features/wilds. Os vértices e as plantas ficam em
## coordenadas do pedaço (x e z a partir do canto dele); a altura é a do mundo.

## Lado do pedaço em metros, e de cada célula da malha.
const SIZE: float = 64.0
const CELL: float = 2.0
const CELLS_PER_SIDE: int = 32
const SAMPLES_PER_SIDE: int = CELLS_PER_SIDE + 1
const COLLISION_SAMPLES: int = int(SIZE) + 1
## Números por planta ou fruta: uma Transform3D no formato do buffer do MultiMesh.
const TRANSFORM_FLOATS: int = 12
## Alfa da cor do chão (quanto é areia de margem) a partir do qual o ponto conta como água.
const WET_SHORE: float = 0.95

var coords: Vector2i
## Altura de cada vértice, linha por linha (z), SAMPLES_PER_SIDE por lado.
var heights: PackedFloat32Array = PackedFloat32Array()
## Alturas para a colisão: uma por metro, COLLISION_SAMPLES por lado.
var collision_heights: PackedFloat32Array = PackedFloat32Array()
var vertices: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
## Cor do chão por vértice; o alfa é quanto ali é terra nua (margem de rio, areia) em vez de relva.
var colors: PackedColorArray = PackedColorArray()
## Marcação de estrada por vértice (1 = estrada de terra, sem grama; 0 = chão normal).
var roads: PackedByteArray = PackedByteArray()
var indices: PackedInt32Array = PackedInt32Array()
var water_vertices: PackedVector3Array = PackedVector3Array()
var water_indices: PackedInt32Array = PackedInt32Array()
## Cor de vértice da água, uma por vértice de water_vertices: sentido e velocidade da correnteza
## (WildsRiverFlow.vertex_color).
var water_colors: PackedColorArray = PackedColorArray()
## UV2 da água: x lateral assinado ou raio normalizado, y profundidade nominal no centro (m).
## Não interfere na correnteza, no leito ou na colisão. Zero em y pede o perfil de reserva.
var water_profile: PackedVector2Array = PackedVector2Array()
## UV.x: profundidade amostrada do chão real, só alocado quando alguma amostra é positiva.
var water_floor_profile: PackedVector2Array = PackedVector2Array()
## Espécie de planta (WildsFlora.Kind) -> transformações das plantas dela neste pedaço.
var flora: Dictionary[int, PackedFloat32Array] = {}
## Fruta (WildsFlora.Fruit) -> transformações de cada fruta pendurada.
var fruit: Dictionary[int, PackedFloat32Array] = {}
## Peças dos lugares do plano (WildsPlaceParts.Part) -> transformações, no mesmo formato da
## flora: casas, muros, tendas e as caixas de colisão. Vazio fora de cidades, postos e acampamentos.
var places: Dictionary[int, PackedFloat32Array] = {}
## As ruas da cidade ou vila deste pedaço, para o shader do chão (null na maior parte do mundo).
var street_map: WildsRoadMap
## Troncos e pedras em que se esbarra: x e z no pedaço, raio em y.
var obstacles: PackedVector3Array = PackedVector3Array()
## O pé (x, z) de cada um de obstacles, na mesma ordem: o mesmo, até a última casa, da planta dele.
var obstacle_feet: PackedVector2Array = PackedVector2Array()
## Pé -> altura acima do chão das pedras baixas, em que se sobe; os outros barram como um tronco.
var low_obstacles: Dictionary[Vector2, float] = {}
## O que o capim de longe lê na placa de vídeo, feito na thread que montou o pedaço
## (WildsFarGrass.prepare): relevo e flores por amostra, e a menor e a maior altura.
var grass_relief: Image
var grass_flowers: Image
var height_range: Vector2


func _init(chunk_coords: Vector2i) -> void:
	coords = chunk_coords


## Pedaço que contém o ponto do mundo (x, z).
static func coords_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SIZE), floori(z / SIZE))


## Transformação no formato do buffer do MultiMesh (3 linhas de base + origem) a partir de offset.
static func read_transform(buffer: PackedFloat32Array, offset: int) -> Transform3D:
	var basis: Basis = Basis(
		Vector3(buffer[offset], buffer[offset + 4], buffer[offset + 8]),
		Vector3(buffer[offset + 1], buffer[offset + 5], buffer[offset + 9]),
		Vector3(buffer[offset + 2], buffer[offset + 6], buffer[offset + 10])
	)

	return Transform3D(basis, Vector3(buffer[offset + 3], buffer[offset + 7], buffer[offset + 11]))


## Escreve a transformação no buffer no formato do MultiMesh a partir de offset.
static func write_transform(buffer: PackedFloat32Array, offset: int, placed: Transform3D) -> void:
	var basis: Basis = placed.basis
	var origin: Vector3 = placed.origin

	buffer[offset] = basis.x.x
	buffer[offset + 1] = basis.y.x
	buffer[offset + 2] = basis.z.x
	buffer[offset + 3] = origin.x
	buffer[offset + 4] = basis.x.y
	buffer[offset + 5] = basis.y.y
	buffer[offset + 6] = basis.z.y
	buffer[offset + 7] = origin.y
	buffer[offset + 8] = basis.x.z
	buffer[offset + 9] = basis.y.z
	buffer[offset + 10] = basis.z.z
	buffer[offset + 11] = origin.z


## Troncos e pedras do pedaço no mundo, no formato do Boitatá:
## (x, z, raio) de cada círculo. Só o que está de pé (planta quebrada sai de `obstacles`).
func world_obstacles() -> PackedVector3Array:
	var corner: Vector3 = origin()
	var world: PackedVector3Array = PackedVector3Array()

	for obstacle in obstacles:
		world.append(Vector3(corner.x + obstacle.x, corner.z + obstacle.z, obstacle.y))

	return world


## Canto do pedaço no mundo (x e z mínimos).
func origin() -> Vector3:
	return Vector3(coords.x * SIZE, 0.0, coords.y * SIZE)


func area() -> Rect2:
	return Rect2(Vector2(coords) * SIZE, Vector2(SIZE, SIZE))


## Altura do chão no ponto do mundo (x, z), interpolada entre os vértices do pedaço.
func height_at(x: float, z: float) -> float:
	var local: Vector2 = (Vector2(x, z) - Vector2(coords) * SIZE) / CELL
	var cell: Vector2i = Vector2i(local.floor()).clampi(0, CELLS_PER_SIDE - 1)
	var share: Vector2 = (local - Vector2(cell)).clampf(0.0, 1.0)
	var corner: int = cell.y * SAMPLES_PER_SIDE + cell.x
	var near_row: float = lerpf(heights[corner], heights[corner + 1], share.x)
	var far_row: float = lerpf(
		heights[corner + SAMPLES_PER_SIDE], heights[corner + SAMPLES_PER_SIDE + 1], share.x
	)

	return lerpf(near_row, far_row, share.y)


## Se o ponto (x, z) do mundo é água ou beira encharcada: o vértice mais perto está no nível da
## água ou abaixo (alfa da cor do chão, que o worker já calcula).
func is_wet_at(x: float, z: float) -> bool:
	var local: Vector2 = (Vector2(x, z) - Vector2(coords) * SIZE) / CELL
	var sample: Vector2i = Vector2i(local.round()).clampi(0, CELLS_PER_SIDE)

	return colors[sample.y * SAMPLES_PER_SIDE + sample.x].a >= WET_SHORE


## Quanto o chão é plano no ponto: 1 deitado, 0 parede (componente y da normal).
func flatness_at(x: float, z: float) -> float:
	var rise_x: float = height_at(x + CELL, z) - height_at(x - CELL, z)
	var rise_z: float = height_at(x, z + CELL) - height_at(x, z - CELL)

	return Vector3(-rise_x, 2.0 * CELL, -rise_z).normalized().y
