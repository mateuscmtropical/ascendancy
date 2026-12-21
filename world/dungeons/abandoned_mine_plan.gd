class_name AbandonedMinePlan
extends RefCounted
## Planta da mina abandonada (mini chefe mini_south), no espaço do lugar: x leste, z sul, y para
## cima, zero no chão do pátio; a boca olha para o norte, morro abaixo. A rocha é a casca esculpida
## (art/dungeons/mine_shell.glb, de tools_src/cave_shells.py); aqui ficam as peças soltas. Planta do
## Claude a partir das minas de ouro coloniais (xisto escuro e molhado, trilhos, lampiões, o
## castelete do poço no pátio) e do Blighttown/Sen's Fortress (dois caminhos que sobem, o elevador
## que só se solta de cima), o dono não escolheu:
## - pátio (y 0): o castelete de 13 m sobre o poço velho (o marco de longe), a casa do guincho, o
##   acampamento dos goblins e o trilho que entra no túnel;
## - oficina (y 0) com a forja; ao sul, o poço do elevador, com a gaiola presa lá em cima;
## - caminho A, oeste: o trilho que sobe em rampa; no meio, o beco do minério com o baú;
## - caminho B, leste: a galeria velha, escoras quebradas e cristais;
## - patamar de cima (y 8): o freio do elevador (atalho) e a porta da arena;
## - arena (y 8): o salão de extração, com o lago escuro ao fundo.

const KITS: Array[String] = [
	"res://art/dungeons/castle_kit.glb",
	"res://art/dungeons/cave_kit.glb",
	"res://art/dungeons/mine_shell.glb",
]
const TOP: float = 8.0
const ARENA_CENTER: Vector3 = Vector3(0.0, TOP, 19.0)
## O chão da sala tem 13 m de raio; a luta fica 1 m para dentro da parede. Número do Claude.
const ARENA_RADIUS: float = 12.0
## O vão da porta da arena e o tamanho dele (largura, altura).
const FOG_DOOR_SPOT: Vector3 = Vector3(0.0, TOP, 7.0)
const FOG_DOOR_SIZE: Vector2 = Vector2(4.6, 4.2)
## O elevador: [pé do poço, altura do patamar de cima]; o freio fica no patamar de cima.
const LIFT: Array = [Vector3(0.0, 0.0, -0.4), TOP]
const LEVER_SPOT: Vector3 = Vector3(2.7, TOP, 1.2)
const CHEST_SPOT: Vector3 = Vector3(-28.0, 3.0, -2.0)
const CHEST_TURN: float = 90.0

## A rocha cobre o miolo e o anel (o corte do morro); o pátio e a estrada são terra pisada.
const OUTLINE: Rect2 = Rect2(-62.0, -64.5, 118.0, 118.0)
const PAVED: Array[Rect2] = [OUTLINE]
const TRODDEN: Array[Rect2] = [Rect2(-16.0, -52.0, 32.0, 26.0), Rect2(-2.5, -64.0, 5.0, 13.0)]

## Fileiras: [peças, primeira posição, passo, giro, quantas].
const ROWS: Array = [
	# o trilho do pátio até a oficina, e dela para o caminho A
	[["rails"], Vector3(0, 0.02, -48), Vector3(0, 0, 6), 0, 6],
	[["rails"], Vector3(-9, 0.02, -9), Vector3(-6, 0, 0), 90, 2],
	# escoras do túnel de entrada, uma lanterna a cada duas
	[["mine_frame"], Vector3(0, 0, -34.5), Vector3(0, 0, 3.8), 0, 6],
	[["lantern"], Vector3(1.55, 0, -30.7), Vector3(0, 0, 7.6), -90, 3],
	# caminho A: no plano e na rampa
	[["mine_frame"], Vector3(-10.5, 0, -9), Vector3(-4, 0, 0), 90, 2],
	[["mine_frame"], Vector3(-17, 1.5, -5), Vector3(0, 2.25, 6), 0, 2],
	# caminho B: a galeria velha
	[["mine_frame_broken", "mine_frame"], Vector3(9.5, 0, -8.8), Vector3(4, 0, 0.3), 95, 2],
]

## Peças soltas: [nome, posição, giro]. Cada canto tem o seu assunto; o meio do caminho, livre.
const DRESSING: Array = [
	# pátio: o castelete (marco de longe), o guincho, o acampamento dos goblins
	["headframe", Vector3(-11, 0, -42), -90],
	["winch_house", Vector3(9, 0, -42), 0],
	["ore_heap", Vector3(12.5, 0, -32.5), 30],
	["ore_heap", Vector3(-13.5, 0, -31), 200],
	["tent", Vector3(-12.5, 0, -49.5), 60],
	["campfire", Vector3(-6.5, 0, -47.5), 0],
	["weapon_rack", Vector3(5, 0, -50.5), 180],
	["stakes", Vector3(-4.5, 0, -55), 170],
	["stakes", Vector3(4.8, 0, -56), 190],
	["cart", Vector3(4.6, 0, -46.5), 30],
	["beams", Vector3(6, 0, -35), 20],
	["rubble_s", Vector3(-4, 0, -36), 0],
	["mine_frame", Vector3(0, 0, -36.2), 0],
	["lantern", Vector3(-1.55, 0, -36.2), 90],
	# oficina: a forja, o carrinho no trilho, a boca do poço do elevador
	["brazier", Vector3(-4.5, 0, -5.5), 0],
	["weapon_rack", Vector3(5.5, 0, -11.5), -60],
	["cart", Vector3(-5.2, 0, -12.6), 70],
	["beams", Vector3(5, 0, -4.5), 70],
	["mine_frame", Vector3(0, 0, -2.6), 0],
	# caminho A e o beco do minério
	["lantern", Vector3(-10.5, 0, -10.55), 0],
	["lantern", Vector3(-18.55, 3.75, 1), 90],
	["crystals_a", Vector3(-27.5, 3, -4.4), 0],
	["crystals_b", Vector3(-25.5, 3, 0.6), 40],
	["crystals_b", Vector3(-22, 3, -3.4), 200],
	# caminho B: a galeria velha
	["rubble_m", Vector3(12, 0, -6.8), 40],
	["crystals_b", Vector3(17.8, 0, -9.8), 0],
	["crystals_a", Vector3(20.3, 5, 4.6), 120],
	["mine_frame_broken", Vector3(14.5, 6.5, 4), 90],
	# patamar de cima e porta da arena
	["brazier", Vector3(-3.2, TOP, 5), 0],
	["mine_frame", Vector3(0, TOP, 7.0), 0],
	["mine_frame", Vector3(0, TOP, 9.2), 0],
	["lantern", Vector3(-1.55, TOP, 9.2), 90],
	["lantern", Vector3(1.55, TOP, 9.2), -90],
	# arena: o salão de extração, a cadeira do capataz de costas para o lago
	["brazier", Vector3(-10, TOP, 14), 0],
	["brazier", Vector3(10, TOP, 14), 0],
	["brazier", Vector3(-10, TOP, 24), 0],
	["brazier", Vector3(10, TOP, 24), 0],
	["throne", Vector3(0, TOP, 30.6), 180],
	["ore_heap", Vector3(-8.5, TOP, 28.5), 0],
	["cart", Vector3(8, TOP + 0.02, 28.5), 60],
	["crystals_b", Vector3(-11.5, TOP, 19), 90],
	["crystals_a", Vector3(11.6, TOP, 19), 270],
	["weapon_rack", Vector3(6, TOP, 9.5), 180],
	["beams", Vector3(-6.5, TOP, 9.6), 10],
]

## Luzes: [posição na peça, labareda (0: sem), alcance em m, cor]. Lampião quente, cristal azul.
const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"torch": [Vector3(0.0, 0.5, 0.36), 0.34, 8.0],
	"brazier": [Vector3(0.0, 1.08, 0.0), 0.8, 15.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
	"lantern": [Vector3(0.0, 1.69, 0.42), 0.0, 7.5, Color(1.0, 0.68, 0.36)],
	"crystals_a": [Vector3(0.0, 0.6, 0.0), 0.0, 5.0, Color(0.42, 0.66, 1.0)],
	"crystals_b": [Vector3(0.0, 0.6, 0.0), 0.0, 5.0, Color(0.42, 0.66, 1.0)],
}

## O escuro de dentro: [caixa, cor do ambiente, força]. Números do Claude, o dono não escolheu.
const DARK: Array = [
	[AABB(Vector3(-9, -0.5, -34), Vector3(18, 8, 35)), Color(0.07, 0.07, 0.08), 1.0],
	[AABB(Vector3(-31, -0.5, -12), Vector3(23, 13, 21)), Color(0.06, 0.065, 0.08), 1.0],
	[AABB(Vector3(4, -0.5, -12), Vector3(19, 13, 19)), Color(0.06, 0.065, 0.08), 1.0],
	[AABB(Vector3(-14, 7, -3), Vector3(28, 12, 48)), Color(0.07, 0.07, 0.08), 1.0],
]
## O lago de baixo: [meio da superfície, tamanho].
const WATER: Array = [[Vector3(2.0, 7.3, 37.5), Vector2(17, 12)]]

## Guardas: cada posto é um cercado num chão livre. Quantidades do Claude, o dono não escolheu.
const GUARDS: Array = [
	{
		"area": Rect2(-9, -53, 8, 7),
		"floor": 0.1,
		"spots": [Vector2(-8, -46.5), Vector2(-3.5, -51)],
		"species": Creature.Species.GOBLIN_RAGGED,
	},
	{
		"area": Rect2(-5, -13, 10, 7),
		"floor": 0.1,
		"spots": [Vector2(-3, -11), Vector2(3.5, -7)],
		"species": Creature.Species.GOBLIN,
	},
	{
		"area": Rect2(-15, 3, 5, 3.5),
		"floor": TOP + 0.1,
		"spots": [Vector2(-12.5, 4.8)],
		"species": Creature.Species.GOBLIN,
	},
	{
		"area": Rect2(13.5, -9.5, 4, 3),
		"floor": 0.1,
		"spots": [Vector2(15.5, -8)],
		"species": Creature.Species.GOBLIN_RAGGED,
	},
]

## Árvores do morro: [cena, posição, giro, tamanho], sorteadas no alto dele (fora das bocas).
const TREES: Array = [
	["res://art/nature/Pine_2.gltf", Vector3(35.7, 45.9, -21.1), 196, 0.93],
	["res://art/town/trees/old_tree_2.gltf", Vector3(-40.3, 6.1, 9.1), 171, 1.00],
	["res://art/nature/Pine_1.gltf", Vector3(-33.1, 11.2, 19.6), 175, 1.19],
	["res://art/town/trees/old_tree_5.gltf", Vector3(34.1, 44.9, -33.0), 308, 1.10],
	["res://art/town/trees/old_tree_5.gltf", Vector3(-32.2, 4.7, 2.9), 162, 0.95],
	["res://art/nature/Pine_2.gltf", Vector3(34.2, 46.2, -11.3), 102, 1.16],
	["res://art/nature/Pine_1.gltf", Vector3(-22.8, 45.0, 48.3), 344, 1.12],
	["res://art/town/trees/old_tree_2.gltf", Vector3(16.3, 4.4, 42.0), 357, 0.95],
	["res://art/nature/Pine_1.gltf", Vector3(23.0, -2.0, 48.0), 236, 0.90],
	["res://art/town/trees/old_tree_2.gltf", Vector3(32.7, 1.4, 22.1), 74, 1.01],
	["res://art/town/trees/old_tree_2.gltf", Vector3(-9.4, 2.4, -16.6), 53, 0.87],
	["res://art/nature/Pine_3.gltf", Vector3(18.5, 7.7, 34.2), 260, 0.86],
	["res://art/nature/Pine_2.gltf", Vector3(-33.6, 3.2, -8.0), 156, 1.01],
	["res://art/nature/Pine_2.gltf", Vector3(-21.8, 1.2, -15.7), 18, 0.98],
	["res://art/town/trees/old_tree_2.gltf", Vector3(-17.4, 44.8, 38.6), 13, 1.22],
	["res://art/nature/Pine_2.gltf", Vector3(-40.8, 8.5, 19.0), 126, 1.18],
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	var found: Array = []

	for row: Array in ROWS:
		found.append_array(range(row[4]).map(_in_row.bind(row)))

	return found + DRESSING


static func _in_row(index: int, row: Array) -> Array:
	var names: Array = row[0]

	return [names[index % names.size()], row[1] + row[2] * index, row[3]]
