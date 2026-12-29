class_name TowerPlan
extends RefCounted
## A torre dos contrabandistas (mini_east, o capitão Varric), nos eixos da planta: x leste, z sul,
## zero no chão da porta, que olha para o norte. Uma torre de vigia que um desmoronamento engoliu:
## de fora, só um toco com a bandeira dele; por dentro sobe-se o fosso inteiro, em volta do elevador
## de carga, até o salão 16 m acima da porta. É o único lugar de chefe que sobe. O cofre fica no
## meio da subida; a galeria do oeste desce de volta ao depósito e só abre por cima. As cargas
## suspensas do salão (FallingLoad) caem em quem estiver embaixo. A rocha é de
## tools_src/boss_caves.py ("tower"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
const MORE_KITS: Array[String] = [
	"res://art/dungeons/tower_kit.glb",
	"res://art/dungeons/mine_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/tower_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(-14.0, 16.0, 92.0)
const ARENA_RADIUS: float = 15.4
const FOG_DOOR_SPOT: Vector3 = Vector3(-14.0, 16.1, 75.4)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.4, 6.4)
## O vão da sala do chefe, por onde a névoa fecha (BossRoom): de uma rocha à outra, no estreito
## onde o túnel encontra a sala.
const ROOM_DOORS: Array = [[Vector2(-20.0, 74.4), Vector2(-8.0, 74.4)]]
const GATE_SPOT: Vector3 = Vector3(-12.6, 0.9, 27.8)
const GATE_TURN: float = 110.0
const GATE_RISE: float = 3.3
const LEVER_SPOT: Vector3 = Vector3(-17.2, 2.2, 30.4)
const CHEST_SPOT: Vector3 = Vector3(26.6, 9.2, 84.0)
const CHEST_TURN: float = 225.0

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

const GROUND: Dictionary = {
	"origin": Vector2(4234.0, -352.0),
	"level": 94.0,
	"reach": 60.0,
	"pits": [[Rect2(-22.0, -34.0, 42.0, 34.0), 0.0, 1.35]],
	"pads": [[Rect2(-20.0, -31.0, 38.0, 31.0), 0.0, 8.0]],
	"yards": [Rect2(-14.0, -29.0, 28.0, 30.0)],
	"holes": [Rect2(-4.0, -2.0, 8.0, 8.0)],
}

const LAMP: Color = Color(1.0, 0.72, 0.4)
const DAY: Color = Color(0.74, 0.85, 1.0)
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/tower.glb",
	"floor": "res://art/dungeons/caves/tower_floor.tres",
	"look":
	{
		"damp": 0.15,
		"wall_tint": Color(0.78, 0.74, 0.7),
		"floor_dark_color": Color(0.15, 0.125, 0.1),
		"floor_light_color": Color(0.4, 0.34, 0.27),
	},
	"air": [AABB(Vector3(-36.0, -4.0, 4.0), Vector3(74.0, 44.0, 108.0))],
	"dark": [Color(0.46, 0.44, 0.48), 0.58],
	"shafts":
	[
		[Vector3(14.0, 33.0, 54.0), 4.4, 33.0, DAY, 10.0],
		[Vector3(-14.0, 29.0, 92.0), 4.0, 14.0, DAY, 8.0],
	],
	"glows":
	[
		[Vector3(3.0, 4.6, 27.0), LAMP, 14.0, 2.4],
		[Vector3(14.0, 5.0, 54.0), LAMP, 17.0, 1.8],
		[Vector3(14.0, 17.0, 54.0), LAMP, 17.0, 1.6],
		[Vector3(23.0, 9.4, 60.0), LAMP, 11.0, 1.6],
		[Vector3(5.0, 16.0, 60.6), LAMP, 11.0, 1.6],
		[Vector3(-1.8, 17.6, 56.4), LAMP, 9.0, 2.2],
		[Vector3(-14.0, 22.0, 88.0), LAMP, 18.0, 2.6],
		[Vector3(-14.0, 21.0, 99.0), LAMP, 16.0, 2.0],
		[Vector3(24.0, 12.0, 82.0), LAMP, 9.0, 1.6],
	],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"brazier": [Vector3(0.0, 1.08, 0.0), 0.8, 13.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
	"patched_tent": [Vector3(0.0, 2.0, 1.7), 0.0, 6.0],
	"tower_door": [Vector3(2.4, 4.0, 1.5), 0.0, 10.0],
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
	"lantern_hook": [Vector3(0.0, -0.4, 0.5), 0.0, 9.5],
}

## Peças no terreiro: [peça, onde, giro].
const YARD: Array = [
	["tower_door", Vector3(0.0, 0.0, -3.4), 180.0],
	["tower_stump", Vector3(12.0, 0.0, -9.0), 200.0],
	["patched_tent", Vector3(-12.6, 0.0, -9.0), 60.0],
	["patched_tent", Vector3(-14.0, 0.0, -19.0), 110.0],
	["patched_tent", Vector3(8.6, 0.0, -25.0), 250.0],
	["campfire", Vector3(-6.6, 0.0, -14.6), 0.0],
	["crate_stack", Vector3(-6.0, 0.0, -3.6), 170.0],
	["crate_stack", Vector3(5.6, 0.0, -18.0), 40.0],
	["barrel_row", Vector3(-7.6, 0.0, -24.0), 20.0],
	["sacks", Vector3(-3.6, 0.0, -20.0), 80.0],
	["sacks", Vector3(6.4, 0.0, -3.4), 10.0],
	["lantern_pole", Vector3(3.4, 0.0, -26.0), 180.0],
	["lantern_pole", Vector3(-5.0, 0.0, -9.6), 60.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["crate_stack", -4.6, 22.8, 30.0, 0.0],
	["crate_stack", 11.4, 23.6, -40.0, 0.0],
	["barrel_row", 0.6, 34.2, 0.0, 0.0],
	["barrel_row", -6.0, 31.6, 50.0, 0.0],
	["sacks", 5.8, 33.0, 0.0, 0.0],
	["map_table", -2.4, 27.6, 80.0, 0.0],
	["bunk", 12.8, 28.0, 90.0, 0.0],
	["bunk", 8.0, 20.6, 0.0, 0.0],
	["loot_shelf", -1.6, 19.6, 180.0, 0.0],
	["scaffold", 8.6, 47.4, 40.0, 0.0],
	["crate_stack", 19.6, 57.0, 100.0, 0.0],
	["barrel_row", 9.0, 59.6, 130.0, 0.0],
	["sacks", 16.0, 47.6, 20.0, 0.0],
	["bones", 14.6, 60.0, 0.0, 0.0],
	["barrel_row", -1.3, 53.8, 0.0, 0.0],
	["lantern_pole", -4.6, 58.2, 150.0, 0.0],
	["loot_shelf", 21.6, 86.6, 0.0, 0.0],
	["crate_stack", 28.4, 79.4, 70.0, 0.0],
	["captains_desk", -14.0, 105.4, 180.0, 0.0],
	["loot_shelf", -20.6, 106.4, 160.0, 0.0],
	["loot_shelf", -7.4, 106.4, 200.0, 0.0],
	["crate_stack", -28.4, 99.0, 70.0, 0.0],
	["barrel_row", 0.4, 99.6, 120.0, 0.0],
	["sacks", -27.6, 86.0, 0.0, 0.0],
	["crate_stack", -1.4, 84.2, -50.0, 0.0],
	["brazier", -22.4, 80.4, 0.0, 0.0],
	["brazier", -5.6, 80.4, 0.0, 0.0],
]
## As cargas suspensas do salão (FallingLoad): [x, z, giro].
const LOADS: Array = [
	[-21.4, 86.8, 20.0], [-6.8, 87.4, 60.0], [-20.8, 98.4, 100.0], [-7.2, 97.8, 140.0]
]

## A subida em volta do fosso, com um bandido no alto que rola barris nela (BarrelChute): onde ele
## fica, de onde os barris saem e o meio da rampa, de cima para baixo.
const CHUTES: Array = [
	{
		"stand": Vector2(-2.1, 56.0),
		"area": Rect2(-5.0, 54.6, 4.4, 3.4),
		"pile": Vector2(-0.6, 54.6),
		"line":
		[
			Vector2(-0.9, 55.7),
			Vector2(2.9, 55.0),
			Vector2(5.0, 59.4),
			Vector2(8.6, 63.4),
			Vector2(14.0, 65.2),
			Vector2(19.4, 63.6),
			Vector2(23.4, 60.0),
			Vector2(25.3, 55.0),
			Vector2(24.0, 49.4),
			Vector2(20.4, 45.0),
			Vector2(15.6, 42.8),
			Vector2(12.8, 39.6),
		],
	},
]

const GUARDS: Array = [
	{
		"species": Creature.Species.BANDIT,
		"area": Rect2(-16.0, -28.0, 26.0, 24.0),
		"floor": 0.0,
		"spots": [Vector2(-5.0, -16.6), Vector2(-8.6, -16.0), Vector2(3.0, -9.6)],
		"facings": [240.0, 100.0, 180.0],
	},
	{
		"species": Creature.Species.BANDIT,
		"area": Rect2(-6.0, 20.0, 18.0, 13.0),
		"floor": 0.0,
		"spots": [Vector2(3.6, 24.4), Vector2(7.0, 29.0)],
		"facings": [160.0, 200.0],
	},
	{
		"species": Creature.Species.BANDIT,
		"area": Rect2(5.0, 45.0, 16.0, 16.0),
		"floor": 0.0,
		"spots": [Vector2(12.0, 50.0), Vector2(17.0, 53.0)],
		"facings": [180.0, 180.0],
	},
	{
		"species": Creature.Species.BANDIT,
		"area": Rect2(18.0, 77.0, 11.0, 10.0),
		"floor": 9.2,
		"spots": [Vector2(23.6, 81.0)],
		"facings": [225.0],
	},
	{
		"species": Creature.Species.BANDIT,
		"area": Rect2(-5.0, 54.6, 4.4, 3.4),
		"floor": 14.4,
		"spots": [Vector2(-2.4, 56.4), Vector2(-4.2, 57.0)],
		"facings": [100.0, 120.0],
	},
	# Na sala do tesouro, em frente ao baú de verdade.
	{
		"species": Creature.Species.LOCKJAW,
		"area": Rect2(18.0, 77.0, 11.0, 10.0),
		"floor": 9.2,
		"spots": [Vector2(20.8, 82.6)],
		"facings": [80.0],
		"roles": [LockjawTactics.ROLE],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + FLOOR.mounts


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]
