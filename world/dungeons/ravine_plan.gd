class_name RavinePlan
extends RefCounted
## O aqueduto quebrado (mini_southwest, o javali velho), nos eixos da planta: x leste, z sul, zero
## no chão da boca, que olha para o norte. É o lugar claro entre os dos chefes: a água da cidade
## antiga passava por dentro do morro, o teto cedeu, e um pomar ficou bravo lá dentro. Do terreiro
## com o que resta dos arcos entra-se no pomar; a leste, a sala das comportas; ao sul, o tanque
## grande, seco, onde ele dorme na lama. Os pilares do tanque (FallingLoad) caem com a corrida
## dele. O ladrão do oeste volta ao pomar, e a despensa do último guarda das águas tem o baú. A
## rocha é de tools_src/boss_caves.py ("ravine"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
const MORE_KITS: Array[String] = [
	"res://art/dungeons/ravine_kit.glb",
	"res://art/dungeons/mine_kit.glb",
	"res://art/dungeons/burrow_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/ravine_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(10.0, -5.0, 66.0)
const ARENA_RADIUS: float = 14.8
const FOG_DOOR_SPOT: Vector3 = Vector3(10.0, -4.9, 50.2)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.6, 6.6)
## Os vãos da sala do chefe, por onde a névoa fecha (BossRoom): de uma rocha à outra, no
## estreito onde o túnel encontra a sala. O do oeste é o ladrão, que volta ao pomar.
const ROOM_DOORS: Array = [
	[Vector2(1.5, 50.4), Vector2(18.0, 50.4)],
	[Vector2(-10.6, 64.7), Vector2(-6.6, 56.7)],
]
const GATE_SPOT: Vector3 = Vector3(-10.4, -2.3, 43.4)
const GATE_TURN: float = -27.0
const GATE_RISE: float = 3.3
const LEVER_SPOT: Vector3 = Vector3(-14.8, -3.0, 47.4)
const CHEST_SPOT: Vector3 = Vector3(-23.4, -2.0, 40.4)
const CHEST_TURN: float = 140.0

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

## O morro do lado da garganta: a caverna fica toda a leste dela, e a trilha vem do vale do oeste
## por um corte no espigão e passa por cima da cabeceira da garganta.
const GROUND: Dictionary = {
	"origin": Vector2(-1060.0, 2754.0),
	"level": 103.0,
	"reach": 92.0,
	"pits": [[Rect2(-17.0, -27.0, 36.0, 27.0), 0.0, 1.9]],
	"pads": [[Rect2(-15.0, -24.0, 32.0, 24.0), 0.0, 8.0]],
	"road":
	[
		Vector3(-88.0, -14.0, -9.0),
		Vector3(-58.0, -7.0, -4.0),
		Vector3(-40.0, -5.0, 1.6),
		Vector3(-24.0, -9.0, 1.0),
		Vector3(-13.0, -10.0, 0.0),
	],
	"yards": [Rect2(-6.0, -23.0, 13.0, 24.0)],
	"holes": [Rect2(-4.0, -2.0, 8.0, 8.0)],
}

const SUN: Color = Color(1.0, 0.93, 0.74)
const GREEN: Color = Color(0.72, 0.9, 0.52)
const LAMP: Color = Color(1.0, 0.74, 0.42)
## A lama do tanque: a água parada é barro.
const MUD: Dictionary = {"scum_amount": 0.25}
const SPRING: Dictionary = {"scum_amount": 0.08, "deep_color": Color(0.03, 0.1, 0.09)}
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/ravine.glb",
	"floor": "res://art/dungeons/caves/ravine_floor.tres",
	"look":
	{
		"damp": 0.35,
		"moss_tint": Color(0.3, 0.42, 0.12),
		"wall_tint": Color(0.92, 0.84, 0.7),
		"floor_dark_color": Color(0.13, 0.11, 0.05),
		"floor_light_color": Color(0.34, 0.33, 0.16),
	},
	"air": [AABB(Vector3(-32.0, -12.0, 4.0), Vector3(76.0, 34.0, 84.0))],
	"dark": [Color(0.62, 0.62, 0.5), 0.75],
	"shafts":
	[
		[Vector3(-3.0, 10.4, 25.0), 5.6, 13.0, SUN, 12.0],
		[Vector3(4.0, 10.0, 30.0), 3.4, 13.0, SUN, 8.0],
		[Vector3(8.0, 8.6, 63.0), 5.4, 14.0, SUN, 12.0],
		[Vector3(17.0, 7.6, 72.0), 3.4, 13.0, SUN, 8.0],
		[Vector3(32.0, 5.0, 31.0), 2.4, 8.0, SUN, 6.0],
	],
	"glows":
	[
		[Vector3(-3.0, 1.4, 26.0), GREEN, 15.0, 2.2],
		[Vector3(10.0, 0.0, 66.0), GREEN, 19.0, 2.4],
		[Vector3(32.0, 0.4, 31.0), SUN, 10.0, 1.4],
	],
	"pools":
	[
		[Vector3(12.4, -4.86, 70.0), 4.2, 0.3, MUD],
		[Vector3(-8.6, -1.5, 25.0), 2.4, 0.3, SPRING],
	],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
	"lantern_hook": [Vector3(0.0, -0.4, 0.5), 0.0, 9.5],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
}

## Peças no terreiro: [peça, onde, giro].
const YARD: Array = [
	["water_gate", Vector3(0.0, 0.0, -3.6), 180.0],
	["aqueduct", Vector3(-3.0, 0.0, -13.0), 104.0],
	["aqueduct_end", Vector3(-1.0, 0.0, -23.4), 100.0],
	["apple_tree", Vector3(9.4, 0.0, -7.0), 30.0],
	["apple_tree", Vector3(-10.6, 0.0, -5.0), 200.0],
	["apple_tree", Vector3(12.4, 0.0, -18.0), 120.0],
	["apple_heap", Vector3(8.2, 0.0, -8.6), 0.0],
	["apple_heap", Vector3(-9.4, 0.0, -6.8), 90.0],
	["ferns", Vector3(5.6, 0.0, -1.8), 0.0],
	["ferns", Vector3(-5.8, 0.0, -2.0), 60.0],
	["ferns", Vector3(-7.6, 0.0, -15.0), 120.0],
	["ferns", Vector3(3.4, 0.0, -18.4), 200.0],
	["hunters_end", Vector3(6.6, 0.0, -14.6), 40.0],
	["lantern_pole", Vector3(4.6, 0.0, -21.6), 200.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["apple_heap", -2.4, 25.0, 0.0, 0.0],
	["apple_heap", 3.4, 30.6, 100.0, 0.0],
	["aqueduct_end", -11.0, 21.4, 60.0, 0.0],
	["ferns", 0.0, 34.4, 0.0, 0.0],
	["ferns", 7.4, 24.4, 40.0, 0.0],
	["ferns", -6.6, 28.0, 90.0, 0.0],
	["ferns", -11.4, 27.8, 150.0, 0.0],
	["ferns", 2.0, 20.0, 220.0, 0.0],
	["ferns", 8.0, 31.0, 300.0, 0.0],
	["sluice", 35.0, 27.6, -50.0, 0.0],
	["sluice", 36.6, 33.2, -100.0, 0.0],
	["hunters_end", 28.4, 33.6, 200.0, 0.0],
	["ferns", 33.0, 35.4, 0.0, 0.0],
	["nest", 13.0, 77.0, 0.0, 0.0],
	["bones", 7.0, 77.4, 30.0, 0.0],
	["hunters_end", -2.4, 74.0, 130.0, 0.0],
	["apple_tree", 22.4, 74.4, 210.0, 0.0],
	["apple_heap", 20.4, 73.0, 0.0, 0.0],
	["ferns", -4.6, 58.6, 0.0, 0.0],
	["ferns", 24.0, 59.0, 100.0, 0.0],
	["ferns", 25.6, 67.4, 40.0, 0.0],
	["ferns", 3.0, 79.0, 190.0, 0.0],
	["ferns", -6.4, 68.0, 240.0, 0.0],
	["ferns", 17.4, 79.0, 300.0, 0.0],
	["bones", -20.0, 36.4, 0.0, 0.0],
	["picks", -24.4, 37.0, 80.0, 0.0],
]
## Os pilares do tanque (FallingLoad): [x, z, giro].
const LOADS: Array = [
	[2.6, 59.6, 20.0], [18.4, 60.6, -30.0], [1.6, 71.4, 80.0], [20.0, 69.0, 130.0]
]

## As macieiras do pomar, que um golpe sacode (AppleTree): [x, z, giro].
const APPLE_TREES: Array = [[-4.0, 23.6, 40.0], [4.6, 32.0, 160.0], [-8.6, 31.6, 260.0]]

const GUARDS: Array = [
	{
		"species": Creature.Species.BOAR,
		"area": Rect2(-13.0, -22.0, 28.0, 18.0),
		"floor": 0.0,
		"spots": [Vector2(7.0, -6.4), Vector2(-7.6, -8.4), Vector2(9.4, -19.0)],
		"facings": [90.0, 200.0, 0.0],
	},
	{
		"species": Creature.Species.BOAR,
		"area": Rect2(-11.0, 19.0, 19.0, 16.0),
		"floor": -1.6,
		"spots": [Vector2(-1.4, 26.6), Vector2(2.0, 29.0)],
		"facings": [180.0, 90.0],
	},
	{
		"species": Creature.Species.DELVEMAW,
		"area": Rect2(26.0, 26.0, 12.0, 10.0),
		"floor": -2.6,
		"spots": [Vector2(31.6, 32.6)],
		"facings": [270.0],
		"roles": [DelveTactics.ROLE],
	},
	# Outra cava entre as macieiras, com os javalis.
	{
		"species": Creature.Species.DELVEMAW,
		"area": Rect2(-11.0, 19.0, 19.0, 16.0),
		"floor": -1.6,
		"spots": [Vector2(-5.4, 29.6)],
		"facings": [180.0],
		"roles": [DelveTactics.ROLE],
	},
	{
		"species": Creature.Species.SHELLTICK,
		"area": Rect2(-26.0, 28.0, 17.0, 16.0),
		"floor": -1.8,
		"spots": [Vector2(-13.6, 31.4), Vector2(-17.4, 34.6)],
		"facings": [0.0, 0.0],
		"roles": [ShelltickTactics.ROLE, ShelltickTactics.ROLE],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + FLOOR.mounts


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]
