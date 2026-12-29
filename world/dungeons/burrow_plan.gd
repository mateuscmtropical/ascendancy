class_name BurrowPlan
extends RefCounted
## A toca da Frostmane (mini_north), nos eixos da planta: x leste, z sul, zero no chão da boca,
## que olha para o sul, no fim da garganta. Uma árvore gigante morta em cima, e a toca cavada nas
## raízes dela: o túnel onde os caçadores entraram; a sala das raízes, com a lua descendo pela
## fenda; dali, a leste, a queda d'água que congelou caindo, com o baú atrás dela e um salto de
## volta para o fosso dos ossos; o fosso; e o covil, com quatro pilares de gelo que um salto pesado
## derruba. A galeria do oeste volta do fosso à boca: as barras são dos caçadores e só abrem por
## dentro. A rocha é de tools_src/boss_caves.py ("burrow"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
## A primeira caixa que tem a peça ganha: os pilares de gelo têm o nome das pilhas da mina.
const MORE_KITS: Array[String] = [
	"res://art/dungeons/burrow_kit.glb",
	"res://art/dungeons/mine_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/burrow_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(0.0, -9.0, -122.0)
const ARENA_RADIUS: float = 15.5
const FOG_DOOR_SPOT: Vector3 = Vector3(0.0, -8.9, -105.4)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.4, 6.4)
## O vão da sala do chefe, por onde a névoa fecha (BossRoom): de uma rocha à outra, no estreito
## onde o túnel encontra a sala.
const ROOM_DOORS: Array = [[Vector2(-6.0, -103.4), Vector2(6.0, -103.4)]]
const GATE_SPOT: Vector3 = Vector3(-6.4, -0.2, -13.7)
const GATE_TURN: float = 90.0
const GATE_RISE: float = 3.2
const LEVER_SPOT: Vector3 = Vector3(-10.4, -0.2, -16.0)
const CHEST_SPOT: Vector3 = Vector3(35.6, -0.6, -56.0)
const CHEST_TURN: float = -90.0

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

const GROUND: Dictionary = {
	"origin": Vector2(-1700.0, -4022.0),
	"level": 66.0,
	"reach": 60.0,
	"pits": [[Rect2(-13.0, 0.0, 27.0, 24.0), 0.0, 1.35]],
	"pads": [[Rect2(-11.0, 0.0, 23.0, 19.0), 0.0, 7.0]],
	"yards": [Rect2(-8.0, -1.0, 17.0, 20.0)],
	"holes": [Rect2(-4.0, -6.0, 8.0, 8.0)],
}

const MOON: Color = Color(0.66, 0.8, 1.0)
const ICE: Color = Color(0.4, 0.72, 1.0)
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/burrow.glb",
	"floor": "res://art/dungeons/caves/burrow_floor.tres",
	"look":
	{
		"frost": 0.55,
		"damp": 0.55,
		"moss_tint": Color(0.3, 0.34, 0.34),
		"wall_tint": Color(0.68, 0.72, 0.8),
		"floor_dark_color": Color(0.13, 0.12, 0.12),
		"floor_light_color": Color(0.34, 0.31, 0.29),
	},
	"air": [AABB(Vector3(-36.0, -16.0, -146.0), Vector3(80.0, 30.0, 142.0))],
	"dark": [Color(0.34, 0.45, 0.62), 0.6],
	"shafts":
	[
		[Vector3(-1.0, 8.6, -42.0), 3.8, 12.0, MOON, 4.0],
		[Vector3(1.0, 5.6, -121.0), 5.0, 15.0, MOON, 4.0],
	],
	"glows":
	[
		[Vector3(33.0, 3.0, -56.0), ICE, 13.0, 2.4],
		[Vector3(-7.0, -4.6, -84.0), ICE, 13.0, 1.4],
		[Vector3(0.0, -4.0, -134.0), ICE, 16.0, 2.0],
		[Vector3(-26.0, -2.0, -58.0), ICE, 9.0, 1.0],
	],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
}

## Peças no terreiro e em cima da boca: [peça, onde, giro].
const YARD: Array = [
	["dead_tree", Vector3(0.4, 9.4, -6.4), 0.0],
	["root_arch", Vector3(0.0, 0.0, 0.0), 0.0],
	["hunter_sled", Vector3(6.4, 0.0, 9.6), 40.0],
	["lantern_pole", Vector3(-3.8, 0.0, 6.0), 30.0],
	["campfire", Vector3(5.0, 0.0, 13.4), 0.0],
	["bone_heap", Vector3(-6.6, 0.0, 6.8), 0.0],
	["snow_bank", Vector3(-9.0, 0.0, 12.4), 20.0],
	["snow_bank", Vector3(10.4, 0.0, 4.4), 140.0],
	["snow_bank", Vector3(9.6, 0.0, 17.0), 80.0],
	["stakes", Vector3(-6.0, 0.0, 17.6), 10.0],
	["bones", Vector3(2.4, 0.0, 10.4), 70.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["lantern_pole", 2.0, -12.0, -80.0, 0.0],
	["bones", -1.4, -7.0, 40.0, 0.0],
	["bone_heap", 4.4, -22.0, 60.0, -0.1],
	["root_column", -6.0, -38.0, 0.0, 0.0],
	["root_column", 4.6, -47.6, 130.0, 0.0],
	["root_column", -7.0, -47.0, 220.0, 0.0],
	["snow_bank", -1.0, -42.0, 0.0, -0.1],
	["bones", 6.4, -39.0, 120.0, 0.0],
	["ice_fall", 33.4, -56.0, -90.0, 0.0],
	["lantern_pole", -9.4, -78.6, 120.0, 0.0],
	["ribs", 1.4, -83.0, 62.0, 0.0],
	["beast_skull", 7.4, -86.0, 40.0, 0.0],
	["bone_heap", -7.6, -86.6, 0.0, 0.0],
	["bone_heap", -5.8, -76.4, 100.0, 0.0],
	["bone_heap", 6.0, -74.6, 200.0, 0.0],
	["bones", -27.6, -56.0, 0.0, 0.0],
	["nest", 0.0, -130.6, 0.0, 0.0],
	["bone_heap", -5.4, -134.6, 40.0, 0.0],
	["beast_skull", 5.6, -134.2, -30.0, 0.0],
	["snow_bank", 1.0, -121.0, 60.0, -0.25],
]
## Os pilares de gelo do covil (FallingLoad): [x, z, giro].
const LOADS: Array = [
	[-9.0, -115.4, 0.0], [9.2, -116.6, 90.0], [-8.4, -129.0, 200.0], [8.8, -128.4, 300.0]
]

## Do teto ao chão, o menor tombo que vale: mais baixo que isto, o herói bate neles de pé.
const LEAST_DROP: float = 5.0

const GUARDS: Array = [
	{
		"species": Creature.Species.WOLF,
		"area": Rect2(-9.0, 2.0, 19.0, 18.0),
		"floor": 0.0,
		"spots": [Vector2(-5.0, 8.6), Vector2(4.4, 7.4)],
		"facings": [150.0, 60.0],
	},
	{
		"species": Creature.Species.WOLF,
		"area": Rect2(-11.0, -52.0, 20.0, 20.0),
		"floor": -3.0,
		"spots": [Vector2(-2.6, -43.6), Vector2(2.0, -41.0)],
		"facings": [20.0, -30.0],
	},
	{
		"species": Creature.Species.HOARSKULL,
		"area": Rect2(24.0, -62.0, 10.0, 12.0),
		"floor": -0.6,
		"spots": [Vector2(29.6, -56.4)],
		"facings": [-90.0],
		"roles": [HoarTactics.ROLE],
	},
	# Outra guarda o poço de luar do salão, atrás dos lobos.
	{
		"species": Creature.Species.HOARSKULL,
		"area": Rect2(-11.0, -52.0, 20.0, 20.0),
		"floor": -3.0,
		"spots": [Vector2(0.6, -48.4)],
		"facings": [0.0],
		"roles": [HoarTactics.ROLE],
	},
	{
		"species": Creature.Species.WOLF,
		"area": Rect2(-13.0, -90.0, 24.0, 18.0),
		"floor": -7.5,
		"spots": [Vector2(-6.0, -81.0), Vector2(-1.4, -78.0), Vector2(4.6, -78.4)],
		"facings": [40.0, 0.0, -40.0],
	},
	{
		"species": Creature.Species.SHELLTICK,
		"area": Rect2(-15.0, -76.0, 12.0, 26.0),
		"floor": -5.0,
		"spots": [Vector2(-10.6, -59.6)],
		"facings": [0.0],
		"roles": [ShelltickTactics.ROLE],
	},
	{
		"species": Creature.Species.SHELLTICK,
		"area": Rect2(-31.0, -80.0, 12.0, 58.0),
		"floor": -4.0,
		"spots": [Vector2(-27.6, -60.0), Vector2(-26.4, -44.0)],
		"facings": [0.0, 0.0],
		"roles": [ShelltickTactics.ROLE, ShelltickTactics.ROLE],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + FLOOR.mounts.filter(_is_still)


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]


## Os cachos de gelo que caem em quem passa (HangingIce): os do caminho, com o teto alto. Os do
## covil e os baixos ficam: a luta com a Frostmane já tem os pilares.
static func loose_ice() -> Array:
	return FLOOR.mounts.filter(_is_loose)


static func _is_still(row: Array) -> bool:
	return not _is_loose(row)


static func _is_loose(row: Array) -> bool:
	var spot: Vector3 = row[1]
	var from_lair: float = Vector2(spot.x - ARENA_CENTER.x, spot.z - ARENA_CENTER.z).length()

	return (
		row[0] == HangingIce.PIECE
		and spot.y - FLOOR.height_at(spot.x, spot.z) > LEAST_DROP
		and from_lair > ARENA_RADIUS + 3.0
	)
