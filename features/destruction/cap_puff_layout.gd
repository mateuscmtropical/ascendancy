class_name CapPuffLayout
extends RefCounted
## Onde fica cada novelo do chapéu do cogumelo (MushroomCloud), num MultiMesh só, medido em
## larguras do chapéu: um anel de novelos que rolam (cada um dá a volta num círculo em pé de raio
## TUBE_RADIUS em torno da linha do anel, a RING_RADIUS do eixo) e uma cúpula parada que fecha o
## alto. Quem põe cada um no lugar e o faz rolar é o shader
## (art/shaders/flipbook_smoke.gdshader, rolls_as_cap); aqui só nasce a tabela, sempre igual
## (sorteio de semente fixa; ângulo e fase saem de uma sequência que espalha por igual).
## Cada instância: COLOR = (raio da volta, lado do quad, distância da linha do anel ao eixo,
## ângulo em torno do eixo de 0 a 1); INSTANCE_CUSTOM = (giro do quad, 0, quadro de partida do
## flipbook, fase da volta). Raio negativo: novelo parado. As duas tabelas são dados puros
## (placements, custom_data): os testes não dependem do servidor de render.

const RING_PUFFS: int = 32
const DOME_PUFFS: int = 10
const PUFFS: int = RING_PUFFS + DOME_PUFFS
const RING_RADIUS: float = 0.31
const TUBE_RADIUS: float = 0.15
const DOME_RADIUS: float = 0.27
const DOME_HEIGHT: Vector2 = Vector2(0.05, 0.14)
const RING_SIDE: Vector2 = Vector2(0.4, 0.56)
const DOME_SIDE: Vector2 = Vector2(0.5, 0.64)
## O quad gira pouco: a luz assada vem de cima e não pode virar de lado.
const TILT: float = 0.5
## Passos da sequência R2: ângulo e fase cobrem a pele do anel por igual, sem alinhar.
const AROUND_STEP: float = 0.75487767
const PHASE_STEP: float = 0.56984029
const TOP_PHASE: float = 0.25
const LAYOUT_SEED: int = 20261129


## MultiMesh do chapéu, com um quad de lado 1 por novelo.
static func build(material: Material) -> MultiMesh:
	var puffs: MultiMesh = MultiMesh.new()
	var quad: QuadMesh = QuadMesh.new()
	var placement_table: PackedColorArray = placements()
	var custom_table: PackedColorArray = custom_data()

	quad.material = material
	puffs.transform_format = MultiMesh.TRANSFORM_3D
	puffs.use_colors = true
	puffs.use_custom_data = true
	puffs.mesh = quad
	puffs.instance_count = PUFFS

	for index in PUFFS:
		puffs.set_instance_transform(index, Transform3D.IDENTITY)
		puffs.set_instance_color(index, placement_table[index])
		puffs.set_instance_custom_data(index, custom_table[index])

	return puffs


## COLOR de cada novelo: (raio da volta, lado do quad, distância ao eixo, ângulo de 0 a 1).
static func placements() -> PackedColorArray:
	var table: PackedColorArray = PackedColorArray()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = LAYOUT_SEED

	for index in PUFFS:
		table.append(_placement_of(index, random))

	return table


## INSTANCE_CUSTOM de cada novelo: (giro do quad, 0, quadro de partida, fase da volta).
static func custom_data() -> PackedColorArray:
	var table: PackedColorArray = PackedColorArray()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = LAYOUT_SEED + 1

	for index in PUFFS:
		var phase: float = TOP_PHASE if index >= RING_PUFFS else fposmod(index * PHASE_STEP, 1.0)
		var tilt: float = random.randf_range(-TILT, TILT)

		table.append(Color(tilt, 0.0, random.randf(), phase))

	return table


## Centro de um novelo (em larguras do chapéu, sem o achatamento do shader) quando o chapéu já
## rolou roll voltas; placement e custom são as linhas dele nas duas tabelas.
static func center_of(placement: Color, custom: Color, roll: float) -> Vector3:
	var turns: float = 0.0 if placement.r < 0.0 else roll
	var phase: float = (custom.a - turns) * TAU
	var around: float = placement.a * TAU
	var reach: float = absf(placement.r)
	var outward: Vector3 = Vector3(cos(around), 0.0, sin(around))

	return outward * (placement.b + reach * cos(phase)) + Vector3.UP * reach * sin(phase)


static func _placement_of(index: int, random: RandomNumberGenerator) -> Color:
	var around: float = fposmod(index * AROUND_STEP, 1.0)
	var side: float = random.randf_range(RING_SIDE.x, RING_SIDE.y)

	if index >= RING_PUFFS:
		return _dome_placement(index - RING_PUFFS, around, random)

	return Color(TUBE_RADIUS, side, RING_RADIUS, around)


## Novelo parado da cúpula: os primeiros no meio e no alto, os últimos na beirada e mais baixos.
static func _dome_placement(dome_index: int, around: float, random: RandomNumberGenerator) -> Color:
	var share: float = sqrt((dome_index + 0.5) / DOME_PUFFS)
	var height: float = lerpf(DOME_HEIGHT.y, DOME_HEIGHT.x, share * share)
	var side: float = random.randf_range(DOME_SIDE.x, DOME_SIDE.y)

	return Color(-height, side, DOME_RADIUS * share, around)
