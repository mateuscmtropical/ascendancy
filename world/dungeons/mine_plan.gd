class_name MinePlan
extends RefCounted
## A mina dos goblins (mini_south, a primeira e mais fácil), nos eixos da planta: x leste, z sul,
## zero no chão da boca. Um caminho só para baixo, com vista e atalho: o terreiro com a torre do
## guincho; a sala da balança, de onde uma sacada mostra a cava inteira; a rampa em volta da cava
## (com um salto por dois tocos de rocha até um baú); a escavação lateral; o salão da lasca, 14 m
## abaixo da boca, onde o capataz cava o elo. A galeria do oeste volta da cava à sala da balança: a
## grade só abre por dentro. A rocha é de tools_src/boss_caves.py ("mine"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
const MORE_KITS: Array[String] = [
	"res://art/dungeons/cave_kit.glb",
	"res://art/dungeons/armory_kit.glb",
	"res://art/dungeons/mine_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/mine_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(0.0, -14.0, 124.0)
const ARENA_RADIUS: float = 15.5
const FOG_DOOR_SPOT: Vector3 = Vector3(0.0, -13.9, 107.0)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.0, 6.4)
## O vão da sala do chefe, por onde a névoa fecha (BossRoom): de uma rocha à outra, no estreito
## onde o túnel encontra a sala.
const ROOM_DOORS: Array = [[Vector2(-7.5, 106.4), Vector2(7.5, 106.4)]]
const GATE_SPOT: Vector3 = Vector3(-16.0, -1.2, 37.0)
const GATE_TURN: float = 90.0
const GATE_RISE: float = 3.4
const LEVER_SPOT: Vector3 = Vector3(-19.6, -1.6, 39.2)
const CHEST_SPOT: Vector3 = Vector3(4.4, -7.4, 73.2)
const CHEST_TURN: float = 200.0
const EXTRA_CHESTS: Array = [[Vector3(41.0, -8.0, 86.2), 215.0]]

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

const GROUND: Dictionary = {
	"origin": Vector2(110.0, 1262.0),
	"level": 48.5,
	"reach": 60.0,
	"pits": [[Rect2(-15.0, -26.0, 29.0, 26.0), 0.0, 1.35]],
	"pads": [[Rect2(-13.0, -21.0, 25.0, 21.0), 0.0, 6.0]],
	"yards": [Rect2(-8.0, -20.0, 17.0, 21.0)],
	"holes": [Rect2(-4.0, -2.0, 8.0, 8.0)],
}

const SEEP: Dictionary = {"scum_amount": 0.0, "deep_color": Color(0.03, 0.06, 0.08)}
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/mine.glb",
	"floor": "res://art/dungeons/caves/mine_floor.tres",
	"air": [AABB(Vector3(-46.0, -22.0, 4.0), Vector3(98.0, 36.0, 144.0))],
	"dark": [Color(0.36, 0.42, 0.56), 0.55],
	"shafts":
	[
		[Vector3(3.0, 10.0, 73.0), 4.2, 23.0, Color(0.72, 0.85, 1.0), 9.0],
		[Vector3(-3.0, 0.6, 121.0), 3.4, 15.0, Color(0.72, 0.85, 1.0), 6.0],
	],
	"glows":
	[
		[Vector3(0.0, -9.0, 133.0), Color(0.2, 0.75, 1.0), 19.0, 6.0],
		[Vector3(-19.0, -11.0, 74.0), Color(0.2, 0.75, 1.0), 9.0, 1.6],
		[Vector3(42.0, -6.0, 84.0), Color(0.2, 0.75, 1.0), 8.0, 1.6],
	],
	"pools": [[Vector3(-9.0, -12.9, 70.0), 3.0, 0.25, SEEP]],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"torch": [Vector3(0.0, 0.5, 0.36), 0.34, 8.0],
	"brazier": [Vector3(0.0, 1.08, 0.0), 0.8, 13.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
	"lantern_hook": [Vector3(0.0, -0.4, 0.5), 0.0, 9.5],
	"crane": [Vector3(0.0, 3.4, 2.0), 0.0, 9.0],
	"shack": [Vector3(1.05, 2.0, 1.8), 0.0, 6.0],
}

## Peças no terreiro, onde o chão é plano: [peça, onde, giro].
const YARD: Array = [
	["portal", Vector3(0.0, 0.0, -0.2), 180.0],
	["headframe", Vector3(-9.4, 0.0, -9.5), 125.0],
	["shack", Vector3(8.6, 0.0, -7.6), -118.0],
	["rails", Vector3(0.0, 0.0, -2.6), 0.0],
	["rails", Vector3(0.0, 0.0, -8.6), 0.0],
	["cart", Vector3(0.0, 0.12, -8.4), 0.0],
	["campfire", Vector3(4.6, 0.0, -14.2), 40.0],
	["ore_pile", Vector3(-3.4, 0.0, -4.6), 20.0],
	["rubble_m", Vector3(-6.0, 0.0, -2.4), 0.0],
	["rubble_l", Vector3(9.6, -0.3, -1.4), 60.0],
	["picks", Vector3(3.6, 0.0, -4.4), -60.0],
	["stakes", Vector3(-5.4, 0.0, -20.0), 170.0],
	["stakes", Vector3(5.4, 0.0, -20.2), 190.0],
	["lantern_pole", Vector3(-3.4, 0.0, -19.4), 150.0],
	["bones", Vector3(6.6, 0.0, -13.0), 70.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["rails", 0.0, 3.4, 0.0, 0.0],
	["rails", 0.0, 9.0, 0.0, 0.0],
	["gallery_frame", 0.0, 4.5, 0.0, 0.0],
	["gallery_frame", -0.4, 11.5, -6.0, 0.0],
	["gallery_frame", -1.9, 19.0, -8.0, 0.0],
	["gallery_frame", -2.8, 26.0, -4.0, 0.0],
	["sorting_table", -8.4, 31.6, 30.0, 0.0],
	["cart", -0.8, 39.4, 60.0, 0.0],
	["ore_pile", -11.0, 40.6, 100.0, 0.0],
	["picks", 3.6, 32.6, -50.0, 0.0],
	["lantern_pole", -5.6, 40.4, 20.0, 0.0],
	["crane", -9.0, 61.2, 0.0, 0.0],
	["gallery_frame", -8.9, 52.5, 0.0, 0.0],
	["gallery_frame", 16.9, 52.0, 0.0, 0.0],
	["rails", -6.0, 76.0, 90.0, 0.0],
	["rails", -12.0, 76.0, 90.0, 0.0],
	["cart", -9.0, 76.0, 90.0, 0.1],
	["campfire", -2.0, 84.0, 0.0, 0.0],
	["bones", -4.4, 85.6, 130.0, 0.0],
	["rubble_l", 12.0, 78.5, 140.0, -0.2],
	["ore_pile", -15.0, 83.0, 60.0, 0.0],
	["picks", 2.6, 81.0, 140.0, 0.0],
	["beams", 8.0, 82.6, 30.0, 0.0],
	["lantern_pole", -14.0, 79.6, -40.0, 0.0],
	["lantern_pole", 4.4, 86.6, 200.0, 0.0],
	["stalagmites_a", 9.0, 64.0, 20.0, 0.0],
	["crystals_a", -17.0, 67.0, 70.0, 0.0],
	["gallery_frame", -26.8, 75.4, 55.0, 0.0],
	["gallery_frame", -32.6, 66.0, 25.0, 0.0],
	["gallery_frame", -29.0, 45.4, -40.0, 0.0],
	["gallery_frame", 30.2, 80.2, 72.0, -0.3],
	["bones", 35.0, 86.4, 20.0, 0.0],
	["crystals_b", 42.4, 80.4, -60.0, 0.0],
	["chain_sliver", 0.0, 138.6, 180.0, -1.4],
	["cart", -12.6, 113.6, 50.0, 0.0],
	["rubble_m", 13.6, 134.4, 0.0, -0.1],
	["picks", -13.0, 134.6, 120.0, 0.0],
]
## Barris de pólvora (PowderKeg): [x, z, giro].
const KEGS: Array = [
	[5.8, -4.0, 10.0],
	[6.5, -4.4, 80.0],
	[4.4, 35.2, 0.0],
	[4.9, 34.5, 50.0],
	[-3.6, 71.0, 0.0],
	[-4.4, 71.6, 40.0],
	[-3.7, 72.0, 90.0],
	[4.0, 85.0, 20.0],
	[36.4, 80.0, 0.0],
]
## As pilhas de pedra escoradas do salão da lasca (FallingLoad): [x, z, giro].
const LOADS: Array = [
	[-8.6, 117.0, 20.0], [8.8, 118.4, -30.0], [-7.4, 131.4, 70.0], [8.0, 130.6, 110.0]
]
## A viga da entrada do salão da lasca.
const THRESHOLD: Array = [["gallery_frame", Vector3(0.0, -13.9, 107.0), 0.0]]

const GUARDS: Array = [
	{
		"species": Creature.Species.GOBLIN_RAGGED,
		"area": Rect2(-8.0, -20.0, 17.0, 17.0),
		"floor": 0.0,
		"spots": [Vector2(5.8, -11.6), Vector2(2.8, -15.6)],
		"facings": [200.0, 60.0],
	},
	{
		"species": Creature.Species.GOBLIN_RAGGED,
		"area": Rect2(-13.0, 29.0, 18.5, 14.0),
		"floor": -1.0,
		"spots": [Vector2(-8.0, 33.4), Vector2(1.0, 38.0)],
		"facings": [210.0, -60.0],
	},
	{
		"species": Creature.Species.GOBLIN_RAGGED,
		"area": Rect2(-22.0, 56.0, 45.0, 37.0),
		"floor": -13.0,
		"spots": [Vector2(-16.0, 76.0), Vector2(-3.6, 81.6), Vector2(0.4, 82.6)],
		"facings": [-110.0, 20.0, -50.0],
	},
	{
		"species": Creature.Species.GOBLIN,
		"area": Rect2(-22.0, 56.0, 45.0, 37.0),
		"floor": -13.0,
		"spots": [Vector2(1.0, 88.6)],
		"facings": [180.0],
		"roles": ["blade"],
	},
	{
		"species": Creature.Species.GOBLIN_RAGGED,
		"area": Rect2(32.5, 78.0, 11.0, 10.5),
		"floor": -8.0,
		"spots": [Vector2(36.0, 87.0), Vector2(41.0, 80.6)],
		"facings": [0.0, 60.0],
	},
	# No escuro da galeria funda, longe dos goblins. Duas: a mina é a primeira caverna, e com três
	# o piloto gastava mais vida nela do que na cidadela (tests/shots/cave_run.gd).
	{
		"species": Creature.Species.GLOAMWING,
		"area": Rect2(-22.0, 56.0, 45.0, 37.0),
		"floor": -13.0,
		"spots": [Vector2(10.0, 66.0), Vector2(13.6, 69.0)],
		"facings": [200.0, 230.0],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + THRESHOLD + FLOOR.mounts


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]
