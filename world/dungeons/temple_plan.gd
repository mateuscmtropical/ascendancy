class_name TemplePlan
extends RefCounted
## O templo afogado (mini_island, o guardião), nos eixos da planta: x leste, z sul, zero no chão da
## boca, que olha para o norte, de onde a barca chega. A ilha é o casco da companheira da Old
## Barrow, e o povo do lago cavou o templo debaixo de uma das placas dele. A escada desce à sala
## das colunas, com água pelos joelhos; a leste, a câmara do sino; ao fundo, 22 m abaixo da relva,
## o santuário, onde o guardião espera de pé. Quem acende tudo são os bichos que moram ali. As
## oferendas (baú) ficam a oeste, e a galeria volta do fundo às colunas. A rocha é de
## tools_src/boss_caves.py ("temple"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
const MORE_KITS: Array[String] = [
	"res://art/dungeons/temple_kit.glb",
	"res://art/dungeons/mine_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/temple_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(0.0, -22.0, 111.0)
const ARENA_RADIUS: float = 15.8
const FOG_DOOR_SPOT: Vector3 = Vector3(0.0, -21.9, 94.4)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.6, 6.4)
## O vão da sala do chefe, por onde a névoa fecha (BossRoom): de uma rocha à outra, no estreito
## onde o túnel encontra a sala.
const ROOM_DOORS: Array = [[Vector2(-6.5, 93.4), Vector2(6.5, 93.4)]]
const GATE_SPOT: Vector3 = Vector3(-13.4, -10.8, 51.2)
const GATE_TURN: float = 127.0
const GATE_RISE: float = 3.3
const LEVER_SPOT: Vector3 = Vector3(-18.6, -11.8, 54.8)
const CHEST_SPOT: Vector3 = Vector3(-30.0, -10.0, 45.4)
const CHEST_TURN: float = 90.0

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

const GROUND: Dictionary = {
	"origin": Vector2(170.0, 4074.0),
	"level": -1.0,
	"reach": 60.0,
	"pads": [[Rect2(-13.0, -20.0, 26.0, 20.0), 0.0, 6.0]],
	"hills": [[Rect2(-8.0, 9.0, 16.0, 17.0), 9.0, 1.7]],
	"yards": [Rect2(-5.0, -22.0, 10.0, 23.0)],
	"holes": [Rect2(-4.0, -2.0, 8.0, 8.0)],
	"dry": [Rect2(-7.0, 9.0, 14.0, 23.0)],
}

const TIDE: Color = Color(0.3, 0.82, 0.95)
const PALE: Color = Color(0.7, 0.9, 0.95)
## A água das poças: funda e limpa, sem lodo.
const CLEAR: Dictionary = {"scum_amount": 0.0, "deep_color": Color(0.03, 0.27, 0.31)}
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/temple.glb",
	"floor": "res://art/dungeons/caves/temple_floor.tres",
	"look":
	{
		"damp": 0.8,
		"moss_tint": Color(0.12, 0.34, 0.26),
		"wall_tint": Color(0.62, 0.76, 0.78),
		"floor_dark_color": Color(0.07, 0.1, 0.1),
		"floor_light_color": Color(0.36, 0.38, 0.3),
	},
	"air": [AABB(Vector3(-36.0, -26.0, 4.0), Vector3(64.0, 32.0, 128.0))],
	"dark": [Color(0.28, 0.44, 0.52), 0.6],
	"shafts":
	[
		[Vector3(1.0, -3.2, 41.0), 3.0, 7.0, PALE, 7.0],
		[Vector3(0.0, -9.4, 111.0), 4.6, 13.0, PALE, 9.0],
	],
	"glows":
	[
		[Vector3(0.0, -3.2, 15.0), TIDE, 10.0, 1.4],
		[Vector3(0.0, -6.0, 41.0), TIDE, 16.0, 3.0],
		[Vector3(23.4, -11.6, 56.0), TIDE, 12.0, 1.8],
		[Vector3(-21.4, -12.2, 65.0), TIDE, 12.0, 1.8],
		[Vector3(-11.0, -16.4, 82.0), TIDE, 11.0, 1.8],
		[Vector3(17.0, -13.4, 74.0), TIDE, 13.0, 2.9],
		[Vector3(-27.0, -7.0, 45.0), TIDE, 10.0, 1.8],
		[Vector3(0.0, -17.0, 105.0), TIDE, 18.0, 3.4],
		[Vector3(0.0, -16.6, 121.0), TIDE, 18.0, 3.4],
	],
	"pools":
	[
		[Vector3(-5.6, -9.84, 40.0), 5.0, 0.35, CLEAR],
		[Vector3(6.0, -9.84, 42.4), 5.4, 0.35, CLEAR],
		[Vector3(17.6, -17.84, 72.6), 4.6, 0.35, CLEAR],
		[Vector3(-8.6, -21.86, 106.0), 4.6, 0.3, CLEAR],
		[Vector3(8.8, -21.86, 109.0), 4.6, 0.3, CLEAR],
		[Vector3(-3.4, -21.86, 120.6), 4.4, 0.3, CLEAR],
	],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
}

## Peças no terreiro: [peça, onde, giro].
const YARD: Array = [
	["temple_front", Vector3(0.0, 0.0, -6.4), 180.0],
	["temple_statue", Vector3(-6.0, 0.0, -14.4), 140.0],
	["temple_statue", Vector3(6.0, 0.0, -14.4), 220.0],
	["temple_stump", Vector3(-9.6, 0.0, -19.0), 40.0],
	["temple_stump", Vector3(9.6, 0.0, -21.0), 200.0],
	["mosaic", Vector3(0.0, 0.0, -16.6), 0.0],
	["coral", Vector3(-8.4, 0.0, -9.4), 0.0],
	["coral", Vector3(9.6, 0.0, -10.6), 120.0],
	["offering_urns", Vector3(3.6, 0.0, -10.4), 200.0],
	["giant_shell", Vector3(-3.4, 0.0, -11.2), 170.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["temple_column", -4.4, 35.6, 0.0, -0.9],
	["temple_column", 4.4, 35.6, 40.0, -0.9],
	["temple_column", -9.6, 44.6, 90.0, -0.9],
	["temple_column", 9.8, 37.4, 130.0, -0.9],
	["temple_stump", -2.6, 46.6, 170.0, 0.0],
	["temple_statue", 2.4, 50.2, 180.0, 0.0],
	["coral", -11.0, 38.0, 0.0, 0.0],
	["coral", 8.4, 47.6, 80.0, 0.0],
	["giant_shell", -6.6, 48.0, 200.0, 0.0],
	["urchins", 1.0, 38.0, 0.0, 0.0],
	["urchins", 11.6, 41.6, 60.0, 0.0],
	["temple_stump", 11.4, 70.4, 60.0, 0.0],
	["coral", 24.0, 76.0, 0.0, 0.0],
	["coral", 13.6, 80.4, 100.0, 0.0],
	["offering_urns", 22.6, 80.0, 150.0, 0.0],
	["offering_urns", -26.6, 49.4, 180.0, 0.0],
	["offering_urns", -25.0, 41.0, 0.0, 0.0],
	["temple_statue", -31.6, 41.6, 130.0, 0.0],
	["giant_shell", -29.4, 49.0, 230.0, 0.0],
	["altar", 0.0, 125.0, 180.0, 0.0],
	["temple_statue", -6.4, 125.4, 160.0, 0.0],
	["temple_statue", 6.4, 125.4, 200.0, 0.0],
	["temple_column", -15.6, 104.0, 0.0, 0.0],
	["temple_column", 15.6, 104.0, 0.0, 0.0],
	["temple_column", -14.6, 118.6, 0.0, 0.0],
	["temple_column", 14.6, 118.6, 0.0, 0.0],
	["mosaic", 0.0, 111.0, 0.0, 0.0],
	["coral", -12.6, 122.0, 0.0, 0.0],
	["coral", 12.0, 122.6, 60.0, 0.0],
	["coral", 16.4, 111.0, 120.0, 0.0],
	["giant_shell", -16.6, 111.6, 90.0, 0.0],
	["urchins", 5.6, 97.6, 0.0, 0.0],
	["urchins", -11.0, 98.6, 40.0, 0.0],
]
## As colunas rachadas do santuário (FallingLoad): [x, z, giro].
const LOADS: Array = [
	[-7.6, 100.8, 180.0], [7.6, 100.8, 180.0], [-8.4, 115.0, 120.0], [8.4, 116.0, 240.0]
]

## O sino da câmara, que um golpe toca (GreatBell): [x, z, giro].
const BELLS: Array = [[17.4, 75.4, 20.0]]

const GUARDS: Array = [
	{
		"species": Creature.Species.SLIME,
		"area": Rect2(-11.0, 33.0, 22.0, 16.0),
		"floor": -10.0,
		"spots": [Vector2(-7.0, 40.6), Vector2(6.6, 41.0)],
		"facings": [180.0, 180.0],
	},
	# Uma boia no meio das poças do salão; a outra espera sozinha no fim da descida de trás.
	{
		"species": Creature.Species.BRINEBELL,
		"area": Rect2(-11.0, 33.0, 22.0, 16.0),
		"floor": -10.0,
		"spots": [Vector2(0.6, 43.6)],
		"facings": [180.0],
	},
	{
		"species": Creature.Species.BRINEBELL,
		"area": Rect2(-17.0, 75.0, 13.0, 13.0),
		"floor": -18.0,
		"spots": [Vector2(-11.0, 82.0)],
		"facings": [-60.0],
	},
	{
		"species": Creature.Species.LIVING_ARMOR,
		"area": Rect2(9.0, 67.0, 15.0, 14.0),
		"floor": -18.0,
		"spots": [Vector2(13.4, 76.6)],
		"facings": [120.0],
	},
	{
		"species": Creature.Species.SLIME,
		"area": Rect2(-32.0, 40.0, 11.0, 10.0),
		"floor": -10.0,
		"spots": [Vector2(-24.4, 45.4)],
		"facings": [90.0],
	},
	{
		"species": Creature.Species.SHELLTICK,
		"area": Rect2(17.0, 45.0, 12.0, 26.0),
		"floor": -14.0,
		"spots": [Vector2(23.6, 55.0), Vector2(22.8, 64.0)],
		"facings": [0.0, 0.0],
		"roles": [ShelltickTactics.ROLE, ShelltickTactics.ROLE],
	},
	{
		"species": Creature.Species.SHELLTICK,
		"area": Rect2(-26.0, 50.0, 14.0, 32.0),
		"floor": -14.0,
		"spots": [Vector2(-21.4, 66.0)],
		"facings": [0.0],
		"roles": [ShelltickTactics.ROLE],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + FLOOR.mounts


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]
