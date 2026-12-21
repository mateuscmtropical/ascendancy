class_name WolfDenPlan
extends RefCounted
## Planta do covil dos lobos (mini chefe mini_north), no espaço do lugar: x leste, z sul, y para
## cima, zero no chão da fenda; a boca olha para o oeste, para o vale. A rocha é a casca esculpida
## (art/dungeons/den_shell.glb, de tools_src/cave_shells.py); aqui ficam as peças soltas. Planta do
## Claude a partir das furnas de arenito (fenda estreita aberta para o céu, poço redondo com a queda
## d'água, taças de pedra no alto do morro) e da Darkroot/Sif (os lobos guardam o fundo), o dono
## não escolheu:
## - a fenda (y 0), funda e aberta para o céu, das taças de pedra (o marco de longe) até a
##   forquilha;
## - caminho A, norte: o ossário, com a luz de uma fresta;
## - caminho B, sul: a saliência do riacho gelado (y 3) e, fora dele, o nicho do baú;
## - atalho: a saliência que volta à forquilha 1,8 m acima dela, com as toras em pé que só se
##   empurram de dentro e caem de rampa;
## - arena (y 0,8): a furna, o poço aberto onde a queda d'água enche a lagoa.

const KITS: Array[String] = [
	"res://art/dungeons/castle_kit.glb",
	"res://art/dungeons/cave_kit.glb",
	"res://art/dungeons/den_shell.glb",
]
const FLOOR: float = 0.8
const ARENA_CENTER: Vector3 = Vector3(20.0, FLOOR, 0.0)
## O chão da furna tem 12,5 m de raio; a luta fica 1 m para dentro da parede. Número do Claude.
const ARENA_RADIUS: float = 11.5
const FOG_DOOR_SPOT: Vector3 = Vector3(9.5, FLOOR, -8.0)
const FOG_DOOR_SIZE: Vector2 = Vector2(4.8, 4.0)
## As toras do atalho: a dobradiça na beira da saliência, o ponto de empurrar atrás delas e o ângulo
## em que deitam (a rampa de 3,4 m que desce os 1,8 m).
const GATE_SPOT: Vector3 = Vector3(-3.5, 1.8, 1.65)
const LEVER_SPOT: Vector3 = Vector3(-1.6, 1.8, 1.65)
const GATE_RISE: float = 32.0
const GATE_STYLE: Dictionary = {
	"piece": "log_ramp",
	"motion": &"topple",
	"turn": -90.0,
	"prompt": "Push the logs down",
	"lever": false,
}
const CHEST_SPOT: Vector3 = Vector3(0.5, 3.2, 22.2)
const CHEST_TURN: float = 180.0

## A rocha cobre o miolo e o anel; a boca da fenda é terra pisada.
const OUTLINE: Rect2 = Rect2(-64.0, -56.0, 112.0, 112.0)
const PAVED: Array[Rect2] = [OUTLINE]
const TRODDEN: Array[Rect2] = [Rect2(-62.0, 2.0, 14.0, 12.0)]

## Peças soltas: [nome, posição, giro]. Samambaia no pé das paredes, osso onde os lobos comem.
const DRESSING: Array = [
	# a fenda
	["tuft_a", Vector3(-62, 0, 7), 0],
	["tuft_b", Vector3(-60, 0, 11), 80],
	["tuft_c", Vector3(-52, 0, 6.5), 160],
	["bones", Vector3(-55, 0, 8.4), 30],
	["bones", Vector3(-28, 0, 7.6), 140],
	["fern", Vector3(-57, 0, 10.8), 0],
	["fern", Vector3(-47, 0, 5.6), 50],
	["fern", Vector3(-43, 0, 8.0), 100],
	["fern", Vector3(-36, 0, 5.1), 150],
	["fern", Vector3(-33, 0, 10.6), 200],
	["fern", Vector3(-26, 0, 5.3), 250],
	["fern", Vector3(-19, 0, 6.9), 300],
	["fern", Vector3(-17, 0, 2.0), 350],
	["glowcaps", Vector3(-20, 0, 4.2), 0],
	# a forquilha, com a luz da fresta
	["nest", Vector3(-13, 0, 4.2), 0],
	["bones", Vector3(-11.5, 0, -2.5), 70],
	["glowcaps", Vector3(-14.5, 0, -1), 0],
	["tuft_b", Vector3(-9, 0, -1.5), 0],
	["fern", Vector3(-8.4, 0, -2.2), 40],
	# caminho A: o ossário
	["bones", Vector3(-6, 0.6, -19), 0],
	["bones", Vector3(-2, 0.6, -14.5), 120],
	["bones", Vector3(-1.5, 0.6, -19.5), 200],
	["nest", Vector3(-6.5, 0.6, -15), 0],
	["glowcaps", Vector3(-1, 0.6, -21), 0],
	["fern", Vector3(-3, 0.6, -19), 0],
	["glowcaps", Vector3(5, 0.6, -12.5), 0],
	["fern", Vector3(3.5, 0.6, -13), 90],
	# caminho B: o gelo, e o nicho do baú
	["icicles", Vector3(0, 6.4, 14.6), 0],
	["icicles", Vector3(8.5, 6.4, 13.4), 90],
	["fern", Vector3(5, 3.0, 16.3), 0],
	["glowcaps", Vector3(-1.3, 3.2, 21.5), 0],
	["glowcaps", Vector3(2.2, 3.2, 22), 0],
	["bones", Vector3(1.5, 3.2, 20), 60],
	# a furna: a cama do alfa, ossos e mato na borda, longe do chão da luta
	["nest", Vector3(29, FLOOR, -7.5), 0],
	["bones", Vector3(12, FLOOR, -8.5), 0],
	["bones", Vector3(28, FLOOR, 8.5), 90],
	["fern", Vector3(30, FLOOR, 9), 0],
	["fern", Vector3(14, FLOOR, 11), 120],
	["tuft_a", Vector3(25, FLOOR, -10.5), 0],
	["tuft_c", Vector3(16, FLOOR, -11), 70],
	["tuft_b", Vector3(31, FLOOR, -4), 140],
	["tuft_c", Vector3(22, FLOOR, 11.2), 210],
]

## Luzes: [posição na peça, labareda (0: sem), alcance em m, cor]. O covil tem só as frestas e os
## cogumelos que brilham.
const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"glowcaps": [Vector3(0.0, 0.3, 0.0), 0.0, 3.5, Color(0.45, 0.95, 0.8)],
}

## O escuro de dentro: [caixa, cor do ambiente, força]. A fenda e a furna são céu aberto.
const DARK: Array = [
	[AABB(Vector3(-17, -0.5, -6), Vector3(14, 8, 14)), Color(0.1, 0.085, 0.075), 1.0],
	[AABB(Vector3(-12, -0.5, -23), Vector3(24, 8, 17)), Color(0.09, 0.08, 0.075), 1.0],
	[AABB(Vector3(-11, -0.5, 6), Vector3(22, 9, 19)), Color(0.09, 0.08, 0.08), 1.0],
	[AABB(Vector3(-3.5, 0.5, 0), Vector3(11, 5, 4)), Color(0.09, 0.08, 0.075), 1.0],
]
## A lagoa e a queda d'água: [meio da superfície, tamanho]; [alto da queda, altura, largura, giro].
const WATER: Array = [[Vector3(31.5, 0.6, 0.0), Vector2(8.5, 8.5)]]
const FALLS: Array = [[Vector3(35.0, 22.0, 0.0), 21.5, 3.0, -90.0]]

## Guardas: cada posto é um cercado num chão livre. Quantidades do Claude, o dono não escolheu.
const GUARDS: Array = [
	{
		"area": Rect2(-40, 4.5, 8, 4),
		"floor": 0.1,
		"spots": [Vector2(-36, 6.8)],
		"species": Creature.Species.WOLF,
	},
	{
		"area": Rect2(-14, -3, 6, 7),
		"floor": 0.1,
		"spots": [Vector2(-12, -1), Vector2(-11, 3.5)],
		"species": Creature.Species.WOLF,
	},
	{
		"area": Rect2(-7, -20, 6, 6),
		"floor": 0.7,
		"spots": [Vector2(-5.5, -16), Vector2(-2.5, -18.5)],
		"species": Creature.Species.WOLF,
	},
	{
		"area": Rect2(3.5, 13, 5.5, 2.5),
		"floor": 3.1,
		"spots": [Vector2(6.5, 14.2)],
		"species": Creature.Species.WOLF,
	},
]

## Árvores do morro: [cena, posição, giro, tamanho], sorteadas no alto dele (fora das bocas).
const TREES: Array = [
	["res://art/nature/Pine_1.gltf", Vector3(-61.3, 37.8, -34.6), 188, 0.93],
	["res://art/nature/Pine_2.gltf", Vector3(0.8, 11.9, 35.7), 277, 1.15],
	["res://art/town/trees/old_tree_3.gltf", Vector3(-49.4, 7.7, -4.4), 127, 1.07],
	["res://art/nature/Pine_2.gltf", Vector3(-38.3, 3.5, -24.0), 214, 1.09],
	["res://art/nature/Pine_3.gltf", Vector3(8.5, 13.7, 30.5), 165, 0.91],
	["res://art/nature/Pine_3.gltf", Vector3(-9.6, 15.9, -25.0), 334, 1.13],
	["res://art/town/trees/old_tree_3.gltf", Vector3(1.6, 17.3, -30.7), 184, 1.16],
	["res://art/town/trees/old_tree_3.gltf", Vector3(-33.6, 5.3, -29.6), 321, 0.97],
	["res://art/nature/Pine_2.gltf", Vector3(-75.6, 10.5, 13.4), 224, 0.88],
	["res://art/nature/Pine_1.gltf", Vector3(-28.4, 5.3, -37.9), 299, 0.90],
	["res://art/nature/Pine_3.gltf", Vector3(-11.0, 9.8, 34.0), 103, 1.04],
	["res://art/town/trees/old_tree_3.gltf", Vector3(-21.5, 5.8, -13.6), 14, 0.86],
	["res://art/town/trees/old_tree_3.gltf", Vector3(18.5, 9.8, 17.8), 27, 0.97],
	["res://art/town/trees/old_tree_3.gltf", Vector3(-12.1, 12.6, 13.2), 182, 0.96],
	["res://art/nature/Pine_1.gltf", Vector3(-21.5, 6.7, 18.3), 260, 0.99],
	["res://art/town/trees/old_tree_3.gltf", Vector3(8.9, 17.0, -32.3), 144, 0.98],
	["res://art/nature/Pine_2.gltf", Vector3(-71.7, 10.9, 5.9), 168, 1.24],
	["res://art/nature/Pine_2.gltf", Vector3(18.0, 7.2, -20.5), 277, 1.22],
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return DRESSING
