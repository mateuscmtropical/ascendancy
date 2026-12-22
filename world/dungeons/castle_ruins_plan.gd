class_name CastleRuinsPlan
extends RefCounted
## Planta do castelo em ruínas (chefe boss_2), no espaço do lugar: x leste, z sul, y para cima, zero
## no chão do campo; o portão olha para o norte. Só dados: cada peça é [nome, posição, giro em
## graus] e quem monta é Dungeon. Planta do Claude a partir de Castle Morne e Fort Haight (pátio
## apertado, muralha que se anda, baú na torre, atalho no eixo), o dono não escolheu:
## - pátio de baixo (y 0) com o acampamento dos bandidos; a grade fechada se vê já do portão;
## - caminho A, oeste: capela sem teto, escada estreita no fundo dela;
## - caminho B, leste: escadas até a muralha (y 6,4), ponte de tábuas na brecha, torre com o baú;
## - pátio de cima (y 3,2) com a alavanca que abre a grade (atalho) e a porta do salão;
## - salão sem teto, a arena.

const KIT: String = "res://art/dungeons/castle_kit.glb"
const UPPER: float = 3.2
const WALK: float = 6.4
const ARENA_CENTER: Vector3 = Vector3(0.0, UPPER, 30.0)
const ARENA_RADIUS: float = 13.0
## O vão da porta do salão, onde cabe a névoa do chefe: o pé dele e o tamanho (largura, altura).
const FOG_DOOR_SPOT: Vector3 = Vector3(0.0, UPPER, 14.0)
const FOG_DOOR_SIZE: Vector2 = Vector2(4.4, 6.6)
## Onde a grade fecha a escada, e o quanto ela sobe.
const GATE_SPOT: Vector3 = Vector3(0.0, UPPER, -1.2)
const GATE_RISE: float = 2.7
const LEVER_SPOT: Vector3 = Vector3(5.6, UPPER, 1.2)
const CHEST_SPOT: Vector3 = Vector3(26.0, WALK, 14.0)
const CHEST_TURN: float = 180.0
## O contorno das paredes, e nele os pisos e os muros: o resto do pátio é a relva do mundo.
const OUTLINE: Rect2 = Rect2(-30.0, -38.0, 61.0, 86.0)
const PAVED: Array[Rect2] = [
	Rect2(-1.0, -46.0, 2.0, 40.0),
	Rect2(-1.6, -60.0, 3.2, 16.0),
	Rect2(-3.4, -72.0, 3.4, 13.0),
	Rect2(-5.6, -82.0, 3.6, 11.0),
	Rect2(-29.0, -36.0, 58.0, 4.0),
	Rect2(-27.5, -36.0, 16.5, 34.0),
	Rect2(22.5, -36.0, 5.0, 34.0),
	Rect2(-28.0, -2.5, 58.0, 18.0),
	Rect2(-28.0, 14.0, 12.0, 11.0),
	Rect2(-17.0, 13.5, 34.0, 34.0),
]
## Terra pisada no mundo: a estrada que chega ao portão, o largo dele e o pé dos muros.
const TRODDEN: Array[Rect2] = [
	Rect2(-1.6, -60.0, 3.2, 16.0),
	Rect2(-3.4, -72.0, 3.4, 13.0),
	Rect2(-5.6, -82.0, 3.6, 11.0),
	Rect2(-5.0, -45.0, 10.0, 7.0),
	Rect2(-30.0, -39.0, 61.0, 2.5),
	Rect2(-30.0, -38.0, 2.5, 64.0),
	Rect2(28.0, -38.0, 2.5, 54.0),
	Rect2(-18.5, 26.0, 2.0, 22.0),
	Rect2(16.5, 16.0, 2.0, 32.0),
	Rect2(-18.0, 47.0, 36.0, 2.0),
]

## Fileiras: [peças que se revezam, primeira posição, passo, giro].
const ROWS: Array = [
	[["curtain_b", "curtain_c", "curtain_a"], Vector3(13, 0, -34), Vector3(4, 0, 0), 180, 3],
	[["curtain_a", "curtain_b", "curtain_c"], Vector3(-13, 0, -34), Vector3(-4, 0, 0), 180, 3],
	[
		["curtain_a", "curtain_b", "curtain_c", "curtain_a", "curtain_fallen", "curtain_b"],
		Vector3(-26, 0, -31),
		Vector3(0, 0, 4),
		-90,
		12,
	],
	[
		["curtain_c", "curtain_a", "curtain_b", "curtain_a", "curtain_c"],
		Vector3(26, 0, -30),
		Vector3(0, 0, 4),
		90,
		5
	],
	[
		["curtain_a", "curtain_b", "curtain_c", "curtain_a"],
		Vector3(26, 0, -6),
		Vector3(0, 0, 4),
		90,
		4
	],
	[["curtain_c", "curtain_a"], Vector3(17.6, 0, 14), Vector3(4, 0, 0), 0, 2],
	[
		["terrace_parapet", "terrace", "terrace_parapet", "terrace_parapet"],
		Vector3(-24, 0, -2),
		Vector3(4, 0, 0),
		180,
		4
	],
	[["terrace"], Vector3(-8, 0, -2), Vector3(4, 0, 0), 180, 5],
	[["terrace_parapet"], Vector3(12, 0, -2), Vector3(4, 0, 0), 180, 4],
	[
		["hall_wall_a", "hall_wall_b", "hall_wall_a", "hall_wall_c", "hall_wall_b", "hall_wall_a"],
		Vector3(-15.4, UPPER, 16),
		Vector3(0, 0, 4),
		-90,
		8,
	],
	[
		["hall_wall_b", "hall_wall_a", "hall_wall_a", "hall_wall_b", "hall_wall_c", "hall_wall_b"],
		Vector3(15.4, UPPER, 16),
		Vector3(0, 0, 4),
		90,
		8,
	],
	[["hall_wall_plain"], Vector3(9, UPPER, 14), Vector3(4, 0, 0), 180, 2],
	[["hall_wall_plain"], Vector3(-13, UPPER, 14), Vector3(4, 0, 0), 180, 2],
	[["hall_wall_a", "hall_wall_b"], Vector3(9, UPPER, 46), Vector3(4, 0, 0), 0, 2],
	[["hall_wall_a", "hall_wall_b"], Vector3(-9, UPPER, 46), Vector3(-4, 0, 0), 0, 2],
	[
		["hall_wall_b", "hall_wall_a", "hall_wall_b", "hall_wall_c", "hall_wall_b", "hall_wall_a"],
		Vector3(-12, 0, -24),
		Vector3(0, 0, 4),
		90,
		6,
	],
]

## Peças de obra soltas das fileiras.
const WALLS: Array = [
	["gatehouse", Vector3(0, 0, -34), 180],
	["tower_round", Vector3(-7.6, 0, -35.2), 0],
	["tower_round_broken", Vector3(7.6, 0, -35.2), 60],
	["tower_round_broken", Vector3(-26, 0, -34), 200],
	["tower_round", Vector3(26, 0, -34), 130],
	["curtain_stub", Vector3(26, 0, -10), 90],
	["tower_open", Vector3(26, 0, 12), 180],
	["keep", Vector3(-22.5, 0, 19), 180],
	["curtain_stub", Vector3(-16.4, UPPER, 15.2), 180],
	["inner_gate", Vector3(0, UPPER, -1.2), 180],
	["stairs_wide", Vector3(0, 0, -5.14), 180],
	["stairs_narrow", Vector3(-20, 0, -5.14), 180],
	["stairs_narrow", Vector3(23.6, 0, -25.36), 180],
	["stair_landing", Vector3(23.6, 0, -21.62), 0],
	["stair_base", Vector3(23.6, 0, -17.88), 0],
	["stairs_narrow", Vector3(23.6, UPPER, -17.88), 180],
	["stair_landing", Vector3(23.6, 0, -14.14), 0],
	["stair_landing", Vector3(23.6, UPPER, -14.14), 0],
	["stair_landing", Vector3(23.6, UPPER, -0.9), 0],
	["stairs_narrow", Vector3(23.6, UPPER, 2.84), 0],
	["plank_bridge", Vector3(26, WALK, -10), 90],
	["hall_front", Vector3(0, UPPER, 14), 180],
	["great_window", Vector3(0, UPPER, 46), 0],
	["rib_arch", Vector3(-18.4, 0, -20), 0],
	["rib_arch_broken", Vector3(-18.4, 0, -12), 0],
	["hall_wall_c", Vector3(-12, 0, -32), 90],
	["floor_rosette", Vector3(0, UPPER, 30), 0],
	["floor_carpet", Vector3(0, UPPER, 17.6), 0],
	["floor_carpet", Vector3(0, UPPER, 21.6), 180],
	["floor_carpet", Vector3(0, UPPER, 38.4), 180],
	["column", Vector3(-11.6, UPPER, 19), 0],
	["column_broken", Vector3(11.6, UPPER, 19), 40],
	["column_broken", Vector3(-12.6, UPPER, 30), 110],
	["column", Vector3(12.6, UPPER, 30), 180],
	["column", Vector3(-11.6, UPPER, 41), 0],
	["column", Vector3(11.6, UPPER, 41), 180],
	["column_fallen", Vector3(9.4, UPPER, 22.4), 62],
	["throne", Vector3(0, UPPER, 42.6), 180],
]

## O que enche os espaços: cada canto tem o seu assunto, e o meio de cada caminho fica livre.
const DRESSING: Array = [
	# estrada e portão
	["stakes", Vector3(-4.6, 0, -42.0), 170],
	["stakes", Vector3(5.2, 0, -43.4), 200],
	["gibbet", Vector3(4.4, 0, -40.2), 150],
	["banner", Vector3(-3.1, 7.0, -37.35), 180],
	["banner", Vector3(3.1, 7.0, -37.35), 180],
	["rubble_l", Vector3(12.6, 0, -38.2), 20],
	["rubble_m", Vector3(8.8, 0, -40.4), 80],
	["rubble_s", Vector3(-8.8, 0, -40.2), 10],
	["column_broken", Vector3(-4.8, -0.1, -46.6), 20],
	["column_broken", Vector3(5.0, -0.1, -47.4), 130],
	["rubble_s", Vector3(3.2, -0.1, -51.0), 70],
	# o que caiu para fora dos muros
	["rubble_l", Vector3(-30.4, 0, -14.6), 45],
	["rubble_m", Vector3(-30.2, 0, 9.0), 0],
	["rubble_s", Vector3(-29.8, 0, -26.0), 130],
	["rubble_m", Vector3(30.2, 0, -10.4), 200],
	["rubble_s", Vector3(29.8, 0, 3.4), 15],
	["rubble_l", Vector3(19.4, 0, 35.0), 80],
	["rubble_m", Vector3(-19.2, 0, 39.0), 250],
	["rubble_m", Vector3(-6.4, 0, 49.6), 310],
	["rubble_s", Vector3(9.0, 0, 49.0), 0],
	["campfire", Vector3(-9.2, 0, -42.8), 0],
	["torch", Vector3(-2.75, 2.7, -36.75), 180],
	["torch", Vector3(2.75, 2.7, -36.75), 180],
	["torch", Vector3(-2.75, 2.7, -31.25), 0],
	["torch", Vector3(2.75, 2.7, -31.25), 0],
	# pátio: acampamento a leste do eixo
	["campfire", Vector3(11.0, 0, -19.5), 30],
	["tent", Vector3(15.6, 0, -25.6), 215],
	["tent", Vector3(18.0, 0, -18.6), 265],
	["tent", Vector3(14.4, 0, -12.6), 320],
	["weapon_rack", Vector3(9.6, 0, -29.6), 0],
	["stakes", Vector3(5.6, 0, -25.8), 205],
	["brazier", Vector3(4.4, 0, -10.0), 0],
	["brazier", Vector3(-4.4, 0, -10.0), 0],
	["well", Vector3(-6.4, 0, -22.4), 0],
	["banner", Vector3(-5.6, 2.9, -2.62), 180],
	["banner", Vector3(5.6, 2.9, -2.62), 180],
	["banner", Vector3(13.8, 5.7, -32.6), 0],
	["rubble_m", Vector3(8.2, 0, -4.8), 40],
	["beams", Vector3(19.0, 0, -5.6), 12],
	["beams", Vector3(16.6, 0, -7.2), 100],
	["rubble_l", Vector3(23.0, 0, -8.6), 0],
	["rubble_s", Vector3(20.6, 0, -11.2), 0],
	["rubble_m", Vector3(-9.6, 0, -29.8), 200],
	["rubble_s", Vector3(-10.0, 0, -13.6), 0],
	["bones", Vector3(-8.4, 0.08, -17.2), 0],
	["torch", Vector3(-11.1, 2.6, -18.0), 90],
	["torch", Vector3(-11.1, 2.6, -10.0), 90],
	# capela
	["rubble_s", Vector3(-13.6, 0, -29.4), 30],
	["tomb", Vector3(-22.4, 0, -25.4), 90],
	["tomb_open", Vector3(-15.0, 0, -17.2), 90],
	["tomb", Vector3(-22.4, 0, -16.2), 84],
	["tomb", Vector3(-14.8, 0, -9.6), 96],
	["tomb", Vector3(-22.6, 0, -9.8), 90],
	["candles", Vector3(-22.4, 1.1, -16.2), 0],
	["candles", Vector3(-21.6, 0.07, -17.6), 70],
	["candles", Vector3(-17.6, 0.07, -3.2), 20],
	["candles", Vector3(-14.8, 1.1, -9.6), 120],
	["bones", Vector3(-16.4, 0.08, -15.8), 80],
	["rubble_m", Vector3(-14.6, 0, -4.4), 0],
	["rubble_s", Vector3(-23.2, 0, -21.0), 140],
	["torch", Vector3(-24.65, 2.4, -14.0), 90],
	["banner_short", Vector3(-16.0, 2.9, -2.62), 180],
	["banner_short", Vector3(-24.6, 5.4, -20.0), 90],
	# escadas e muralha
	["torch", Vector3(24.65, 5.2, -24.0), -90],
	["brazier", Vector3(26.5, WALK, -18.4), 0],
	["weapon_rack", Vector3(26.4, WALK, -24.4), 90],
	["rubble_s", Vector3(26.2, WALK, -30.2), 0],
	["stakes", Vector3(25.8, WALK, -27.4), 0],
	["banner", Vector3(24.6, 6.1, -8.2), -90],
	# torre do baú
	["candles", Vector3(27.4, WALK + 0.06, 14.4), 0],
	["rubble_s", Vector3(28.0, WALK, 10.4), 0],
	["banner_short", Vector3(26.0, 9.9, 14.95), 180],
	["bones", Vector3(24.2, WALK + 0.06, 13.4), 40],
	# pátio de cima
	["brazier", Vector3(-3.9, UPPER, 11.2), 0],
	["brazier", Vector3(3.9, UPPER, 11.2), 0],
	["tent", Vector3(-12.4, UPPER, 9.4), 150],
	["campfire", Vector3(-13.4, UPPER, 4.0), 60],
	["weapon_rack", Vector3(9.6, UPPER, 12.2), 0],
	["rubble_m", Vector3(12.8, UPPER, 11.4), 0],
	["rubble_l", Vector3(-16.6, UPPER, 11.6), 30],
	["rubble_s", Vector3(-8.2, UPPER, 0.6), 0],
	["beams", Vector3(17.4, UPPER, 4.2), 70],
	["gibbet", Vector3(20.2, UPPER, 11.2), 200],
	["banner", Vector3(-9.0, 10.9, 13.35), 180],
	["banner", Vector3(9.0, 10.9, 13.35), 180],
	["torch", Vector3(5.1, 5.8, -0.35), 0],
	["torch", Vector3(-5.1, 5.8, -0.35), 0],
	# salão
	["banner", Vector3(-14.75, 11.4, 20.0), 90],
	["banner", Vector3(14.75, 10.6, 24.0), -90],
	["banner", Vector3(-14.75, 10.6, 36.0), 90],
	["banner", Vector3(14.75, 10.6, 40.0), -90],
	["brazier", Vector3(-4.6, UPPER, 41.4), 0],
	["brazier", Vector3(4.6, UPPER, 41.4), 0],
	["brazier", Vector3(-13.6, UPPER, 24.6), 0],
	["brazier", Vector3(13.6, UPPER, 35.6), 0],
	["brazier", Vector3(-13.6, UPPER, 35.4), 0],
	["brazier", Vector3(13.6, UPPER, 24.8), 0],
	["rubble_l", Vector3(13.2, UPPER, 16.6), 100],
	["rubble_m", Vector3(-13.4, UPPER, 28.4), 60],
	["rubble_m", Vector3(13.4, UPPER, 32.6), 10],
	["rubble_s", Vector3(-12.8, UPPER, 44.4), 0],
	["rubble_m", Vector3(11.6, UPPER, 44.2), 0],
	["beams", Vector3(-12.8, UPPER, 16.8), 130],
	["candles", Vector3(-2.2, UPPER + 0.2, 41.0), 0],
	["candles", Vector3(2.4, UPPER + 0.2, 41.1), 90],
	["bones", Vector3(-6.8, UPPER + 0.08, 39.2), 0],
]

## Hera e mato rasteiro: [peça, posição, giro]; as moitas nascem no pé dos muros por sorteio fixo.
const IVY: Array = [
	["ivy_a", Vector3(16.0, 0, -35.65), 180],
	["ivy_b", Vector3(20.6, 0, -35.65), 180],
	["ivy_a", Vector3(-17.0, 0, -35.65), 180],
	["ivy_b", Vector3(-12.4, 0, -35.65), 180],
	["ivy_a", Vector3(-27.65, 0, -20.0), -90],
	["ivy_a", Vector3(-27.65, 0, -2.0), -90],
	["ivy_a", Vector3(27.65, 0, -24.0), 90],
	["ivy_a", Vector3(-24.68, 0, -28.0), 90],
	["ivy_b", Vector3(-24.68, 0, -7.4), 90],
	["ivy_a", Vector3(-11.35, 0, -22.0), 90],
	["ivy_b", Vector3(-11.35, 0, -6.4), 90],
	["ivy_a", Vector3(18.6, 0, -32.68), 0],
	["ivy_b", Vector3(16.0, 0, -2.6), 180],
	["ivy_b", Vector3(-9.6, 0, -2.6), 180],
	["ivy_a", Vector3(19.4, UPPER, 12.68), 180],
	["ivy_a", Vector3(-19.4, UPPER, 13.95), 180],
	["ivy_a", Vector3(-14.75, UPPER, 32.0), 90],
	["ivy_a", Vector3(14.75, UPPER, 28.0), -90],
	["ivy_b", Vector3(14.75, UPPER, 44.0), -90],
	["ivy_a", Vector3(-16.1, 0, 36.0), -90],
	["ivy_a", Vector3(16.1, 0, 30.0), 90],
]

## Chamas das tochas, braseiros e fogueiras: [posição na peça, tamanho, alcance da luz em m].
const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"torch": [Vector3(0.0, 0.5, 0.36), 0.34, 8.0],
	"brazier": [Vector3(0.0, 1.08, 0.0), 0.8, 15.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
}

## Guardas: cada posto é um cercado (CreaturePen) num chão livre. Quantidades do Claude, o dono não
## escolheu.
const GUARDS: Array = [
	{"area": Rect2(-3.5, -29, 11, 16), "floor": 0.1, "spots": [Vector2(7, -19), Vector2(-2, -15)]},
	{"area": Rect2(-21.0, -27, 5, 14), "floor": 0.1, "spots": [Vector2(-18.5, -22)]},
	{"area": Rect2(25.2, -7, 1.0, 13), "floor": WALK + 0.1, "spots": [Vector2(25.7, -3)]},
	{
		"area": Rect2(-8, 1.5, 22, 8),
		"floor": UPPER + 0.1,
		"spots": [Vector2(-4, 6), Vector2(9, 5)],
	},
]

## Ladrilhos de 4 m: [canto, colunas, linhas, altura, peças que se sorteiam]. O pátio de baixo é
## relva; calçados são a estrada, os dois desvios dela, a capela e tudo o que é de cima.
const FLOORS: Array = [
	[Vector2(0, -44), 1, 10, 0.0, ["floor_a"]],
	[Vector2(-8, -28), 2, 1, 0.0, ["floor_worn", "floor_b"]],
	[Vector2(4, -28), 5, 1, 0.0, ["floor_worn", "floor_b", "floor_worn"]],
	[Vector2(-22, -32), 3, 8, 0.0, ["floor_worn", "floor_b", "floor_wild", "floor_b"]],
	[Vector2(-24, 0), 13, 4, UPPER, ["floor_b", "floor_a", "floor_worn", "floor_b"]],
	[Vector2(-14, 16), 8, 8, UPPER, ["hall_floor_a", "hall_floor_a", "hall_floor_b"]],
]
const TILE: float = 4.0

## Mato dos muros: [peças, primeira posição, passo, quantas]; cada tufo sai do lugar por sorteio
## fixo da posição.
const WEEDS: Array = [
	[["tuft_a", "tuft_b"], Vector3(12, 7.5, -35.0), Vector3(2.1, 0, 0), 5],
	[["tuft_b", "tuft_a"], Vector3(-12, 7.5, -35.0), Vector3(-2.1, 0, 0), 5],
	[["tuft_a", "tuft_b"], Vector3(27.0, 7.5, -29), Vector3(0, 0, 3.1), 11],
	[["tuft_b", "tuft_a"], Vector3(-25.2, 6.45, -29), Vector3(0, 0, 3.3), 12],
	[["tuft_a", "tuft_b"], Vector3(-23.4, UPPER, -1.0), Vector3(3.7, 0, 0), 13],
	[["tuft_b", "tuft_a"], Vector3(-14.3, UPPER, 16), Vector3(0, 0, 2.6), 11],
	[["tuft_a", "tuft_b"], Vector3(14.3, UPPER, 17), Vector3(0, 0, 2.7), 11],
	[["tuft_a"], Vector3(-12.9, 0, -24), Vector3(0, 0, 2.3), 9],
	[["tuft_a", "tuft_b"], Vector3(-24.2, 0, -31), Vector3(0, 0, 2.6), 10],
	[["tuft_b", "tuft_a"], Vector3(-2.1, 0.03, -43), Vector3(0, 0, 2.9), 12],
	[["tuft_a", "tuft_b"], Vector3(2.1, 0.03, -42), Vector3(0, 0, 3.1), 11],
	[["tuft_c", "tuft_a", "tuft_c"], Vector3(-28.8, 0, -36), Vector3(0, 0, 1.7), 36],
	[["tuft_c", "tuft_c", "tuft_a"], Vector3(29.0, 0, -36), Vector3(0, 0, 1.7), 31],
	[["tuft_c", "tuft_a", "tuft_c"], Vector3(12.5, 0, -37.4), Vector3(1.6, 0, 0), 9],
	[["tuft_c", "tuft_a", "tuft_c"], Vector3(-12.5, 0, -37.4), Vector3(-1.6, 0, 0), 8],
	[["tuft_c", "tuft_a"], Vector3(-17.4, 0, 27), Vector3(0, 0, 1.7), 12],
	[["tuft_c", "tuft_a"], Vector3(17.4, 0, 17), Vector3(0, 0, 1.7), 18],
	[["tuft_c", "tuft_a"], Vector3(-16, 0, 47.8), Vector3(1.8, 0, 0), 18],
	[["tuft_a", "tuft_c"], Vector3(-2.6, -0.1, -47), Vector3(-0.1, 0, -2.3), 5],
	[["tuft_c", "tuft_a"], Vector3(2.7, -0.1, -46), Vector3(-0.1, 0, -2.4), 5],
]
const WEED_SPREAD: float = 0.5

## Árvores velhas: [cena, posição, giro, tamanho]. A maior toma o pátio; as de fora emolduram.
const TREES: Array = [
	["res://art/town/trees/old_tree_4.gltf", Vector3(-6.6, 0, -13.6), 40, 0.8],
	["res://art/town/trees/tree_bloom_1.gltf", Vector3(-14.6, 0, -42.6), 0, 1.0],
	["res://art/town/trees/old_tree_2.gltf", Vector3(21.5, 0, -43.0), 120, 0.9],
	["res://art/town/trees/old_tree_5.gltf", Vector3(-35.0, 0, 8.0), 200, 0.95],
	["res://art/town/trees/old_tree_1.gltf", Vector3(35.0, 0, 24.0), 70, 0.9],
	["res://art/town/trees/tree_bloom_1.gltf", Vector3(20.6, 0, 22.0), 160, 1.05],
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	var found: Array = []

	for row: Array in ROWS:
		found.append_array(range(row[4]).map(_in_row.bind(row)))

	for floor_plan: Array in FLOORS:
		found.append_array(range(floor_plan[1] * floor_plan[2]).map(_tile.bind(floor_plan)))

	for row: Array in WEEDS:
		found.append_array(range(row[3]).map(_weed.bind(row)))

	return found + WALLS + DRESSING + IVY


static func _in_row(index: int, row: Array) -> Array:
	var names: Array = row[0]

	return [names[index % names.size()], row[1] + row[2] * index, row[3]]


static func _weed(index: int, row: Array) -> Array:
	var names: Array = row[0]
	var spot: Vector3 = row[1] + row[2] * index
	var draw: int = absi(hash(Vector2i(int(spot.x * 10.0), int(spot.z * 10.0))))
	var aside: Vector3 = Vector3(draw % 100, 0.0, draw / 100.0 - floorf(draw / 10000.0) * 100.0)

	return [
		names[index % names.size()],
		spot + (aside * 0.01 - Vector3(0.5, 0.0, 0.5)) * 2.0 * WEED_SPREAD,
		float(draw % 360),
	]


## O ladrilho muda de peça e de giro por sorteio fixo da posição (o mesmo castelo sempre).
static func _tile(index: int, floor_plan: Array) -> Array:
	var corner: Vector2 = floor_plan[0]
	var columns: int = floor_plan[1]
	@warning_ignore("integer_division")
	var spot: Vector2 = corner + Vector2(index % columns, index / columns) * TILE
	var names: Array = floor_plan[4]
	var draw: int = absi(hash(Vector2i(spot)))
	@warning_ignore("integer_division")
	var quarter_turns: int = (draw / 7) % 4

	return [
		names[draw % names.size()],
		Vector3(spot.x, floor_plan[3], spot.y),
		90.0 * quarter_turns,
	]
