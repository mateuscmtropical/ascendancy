class_name MirePlan
extends RefCounted
## A cisterna afogada do Mire (boss_3), nos eixos da planta: x leste, z sul, zero no chão da boca,
## que olha para o norte. É o esgoto de uma cidade mais velha que o charco engoliu: o ralo, com as
## barras rebentadas de dentro para fora; as celas; o poço, 25 m de pedra com uma corrente no meio e
## a descida pela parede; a sala do barqueiro, com o baú, a meio caminho; e o salão da cisterna, com
## três poças: é nelas que o baque do Mire levanta onda. A galeria do oeste volta às celas. A luz é
## dos cogumelos. A rocha é de tools_src/boss_caves.py ("mire"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
const MORE_KITS: Array[String] = [
	"res://art/dungeons/mire_kit.glb",
	"res://art/dungeons/mine_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/mire_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(0.0, -19.0, 130.0)
const ARENA_RADIUS: float = 16.0
const FOG_DOOR_SPOT: Vector3 = Vector3(0.0, -18.9, 112.4)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.8, 6.8)
## O vão da sala do chefe, por onde a névoa fecha (BossRoom): de uma rocha à outra, no estreito
## onde o túnel encontra a sala.
const ROOM_DOORS: Array = [[Vector2(-7.0, 111.4), Vector2(7.0, 111.4)]]
const GATE_SPOT: Vector3 = Vector3(-14.6, -4.6, 44.3)
const GATE_TURN: float = 90.0
const GATE_RISE: float = 3.3
const LEVER_SPOT: Vector3 = Vector3(-18.6, -4.8, 42.8)
const CHEST_SPOT: Vector3 = Vector3(46.6, -11.8, 94.6)
const CHEST_TURN: float = 225.0

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

const GROUND: Dictionary = {
	"origin": Vector2(-4054.0, -1202.0),
	"level": 65.0,
	"reach": 60.0,
	"pits": [[Rect2(-12.0, -23.0, 25.0, 23.0), 0.0, 1.35]],
	"pads": [[Rect2(-10.0, -18.0, 21.0, 18.0), 0.0, 8.0]],
	"road":
	[
		Vector3(54.0, -20.0, 9.0),
		Vector3(42.0, -19.0, 8.4),
		Vector3(26.0, -16.0, 5.0),
		Vector3(10.0, -12.0, 0.6),
		Vector3(2.0, -10.0, 0.0)
	],
	"yards": [Rect2(-6.0, -14.0, 13.0, 15.0)],
	"holes": [Rect2(-4.0, -2.0, 8.0, 8.0)],
}

const GLOW: Color = Color(1.0, 0.76, 0.46)
const SICK: Color = Color(0.55, 0.85, 0.45)
## A água do charco: escura e parada, com ilhas de limo.
const BOG: Dictionary = {"scum_amount": 0.5}
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/mire.glb",
	"floor": "res://art/dungeons/caves/mire_floor.tres",
	"look":
	{
		"damp": 0.75,
		"moss_tint": Color(0.2, 0.3, 0.1),
		"wall_tint": Color(0.6, 0.62, 0.5),
		"floor_dark_color": Color(0.09, 0.09, 0.05),
		"floor_light_color": Color(0.26, 0.25, 0.15),
	},
	"air": [AABB(Vector3(-40.0, -28.0, 4.0), Vector3(96.0, 42.0, 150.0))],
	"dark": [Color(0.36, 0.44, 0.3), 0.5],
	"shafts":
	[
		[Vector3(9.0, 6.6, 84.0), 3.4, 24.0, Color(0.8, 0.95, 0.7), 8.0],
	],
	"glows":
	[
		[Vector3(-4.0, -1.4, 37.0), GLOW, 13.0, 1.7],
		[Vector3(9.0, -1.6, 45.0), SICK, 10.0, 1.2],
		[Vector3(-3.0, -14.6, 76.0), GLOW, 14.0, 2.0],
		[Vector3(18.0, -7.0, 88.0), GLOW, 11.0, 1.6],
		[Vector3(0.4, -14.8, 99.0), GLOW, 12.0, 1.7],
		[Vector3(43.0, -9.4, 94.0), SICK, 11.0, 1.8],
		[Vector3(-13.0, -15.6, 126.0), GLOW, 15.0, 2.4],
		[Vector3(13.0, -15.6, 136.0), GLOW, 15.0, 2.4],
		[Vector3(0.0, -15.0, 145.0), SICK, 15.0, 2.0],
		[Vector3(-30.0, -10.0, 62.0), GLOW, 9.0, 1.2],
	],
	"pools":
	[
		[Vector3(-4.0, -3.86, 38.0), 4.4, 0.3, BOG],
		[Vector3(8.6, -3.88, 41.6), 2.8, 0.3, BOG],
		[Vector3(4.0, -17.84, 79.0), 7.4, 0.3, BOG],
		[Vector3(42.0, -11.66, 91.0), 3.6, 0.3, BOG],
		[Vector3(-8.4, -18.86, 124.0), 4.8, 0.3, BOG],
		[Vector3(8.6, -18.86, 130.6), 5.0, 0.3, BOG],
		[Vector3(-4.6, -18.86, 139.6), 4.6, 0.3, BOG],
	],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
	"fungus_tall": [Vector3(0.1, 1.6, 0.3), 0.0, 7.5],
}

## Peças no terreiro: [peça, onde, giro].
const YARD: Array = [
	["drain_portal", Vector3(0.0, 0.0, 0.4), 180.0],
	["reeds", Vector3(-6.4, 0.0, -5.0), 0.0],
	["reeds", Vector3(-8.0, 0.0, -9.0), 80.0],
	["reeds", Vector3(7.4, 0.0, -4.6), 140.0],
	["reeds", Vector3(8.8, 0.0, -8.0), 220.0],
	["goo_mound", Vector3(-2.0, 0.0, -4.0), 30.0],
	["goo_mound", Vector3(3.0, 0.0, -8.0), 100.0],
	["cistern_stump", Vector3(-5.6, 0.0, -14.0), 30.0],
	["lantern_pole", Vector3(5.4, 0.0, -11.4), 200.0],
	["bones", Vector3(2.0, 0.0, -5.6), 60.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["goo_mound", 0.6, 8.0, 0.0, 0.0],
	["bones", -1.0, 14.0, 80.0, 0.0],
	["fungus_tall", 4.6, 30.6, 0.0, 0.0],
	["cell_bars", -9.4, 34.0, 120.0, 0.0],
	["cell_bars", -4.4, 48.0, 190.0, 0.0],
	["cell_bars", 12.8, 35.4, 60.0, 0.0],
	["goo_sac", -7.0, 45.6, 0.0, 0.0],
	["goo_sac", 13.0, 41.0, 100.0, 0.0],
	["cistern_pillar", 2.4, 36.6, 20.0, -0.4],
	["cistern_stump", 4.6, 46.0, 160.0, 0.0],
	["fungus_tall", -9.0, 39.6, 90.0, 0.0],
	["step_stone", -4.8, 37.4, 20.0, 0.0],
	["fungus_tall", 11.0, 55.6, 0.0, 0.0],
	["cistern_pillar", -4.4, 72.0, 0.0, 0.0],
	["cistern_stump", 11.0, 74.0, 60.0, 0.0],
	["goo_sac", -5.6, 87.0, 40.0, 0.0],
	["fungus_tall", -7.4, 78.0, 0.0, 0.0],
	["fungus_tall", 11.6, 82.4, 200.0, 0.0],
	["step_stone", 2.0, 76.0, 40.0, 0.0],
	["step_stone", 5.0, 81.0, 100.0, 0.0],
	["sunk_boat", 41.0, 91.4, 130.0, -0.1],
	["fungus_tall", 47.0, 89.0, 60.0, 0.0],
	["bones", 45.0, 95.6, 0.0, 0.0],
	["fungus_tall", -31.0, 66.0, 0.0, 0.0],
	["goo_mound", -28.6, 54.0, 0.0, 0.0],
	["cistern_pillar", -14.6, 119.0, 30.0, 0.0],
	["cistern_pillar", 14.8, 120.6, -40.0, 0.0],
	["cistern_pillar", -15.0, 137.4, 80.0, 0.0],
	["cistern_pillar", 14.0, 141.0, 200.0, 0.0],
	["cistern_stump", 1.0, 146.4, 10.0, 0.0],
	["goo_sac", -10.4, 143.6, 0.0, 0.0],
	["goo_sac", 16.2, 131.0, 70.0, 0.0],
	["fungus_tall", -17.4, 128.0, 0.0, 0.0],
	["fungus_tall", 8.0, 145.4, 120.0, 0.0],
	["fungus_tall", 10.6, 116.4, 200.0, 0.0],
	["goo_mound", 1.6, 122.0, 0.0, 0.0],
	["goo_mound", 0.4, 133.4, 90.0, 0.0],
]

## Os ralos que jorram limo (GooVent): [x, z, em que parte da roda começa]. Dois nas celas, dois no
## fundo do poço e, no corredor do salão, quatro que se passa contando o tempo.
const VENTS: Array = [
	[-0.4, 42.2, 0.0],
	[4.4, 39.6, 0.5],
	[3.4, 85.0, 0.2],
	[-1.4, 88.4, 0.7],
	[1.4, 97.0, 0.0],
	[-0.8, 100.6, 0.33],
	[2.2, 103.0, 0.66],
	[-0.6, 106.4, 0.0],
]

const GUARDS: Array = [
	{
		"species": Creature.Species.SLIME,
		"area": Rect2(-8.0, -17.0, 17.0, 14.0),
		"floor": 0.0,
		"spots": [Vector2(-3.4, -7.6), Vector2(4.2, -6.0)],
		"facings": [200.0, 160.0],
	},
	{
		"species": Creature.Species.SLIME,
		"area": Rect2(-10.0, 32.0, 23.0, 16.0),
		"floor": -4.0,
		"spots": [Vector2(-6.0, 41.4), Vector2(1.0, 44.4)],
		"facings": [160.0, 180.0],
	},
	# Entre os cogumelos das celas, um que anda; outro no fundo do poço, perto do slime grande.
	{
		"species": Creature.Species.MURKCAP,
		"area": Rect2(-10.0, 32.0, 23.0, 16.0),
		"floor": -4.0,
		"spots": [Vector2(6.6, 38.6)],
		"facings": [200.0],
		"roles": [CapTactics.ROLE],
	},
	{
		"species": Creature.Species.MURKCAP,
		"area": Rect2(-6.0, 70.0, 20.0, 20.0),
		"floor": -18.0,
		"spots": [Vector2(8.4, 82.0)],
		"facings": [-20.0],
		"roles": [CapTactics.ROLE],
	},
	{
		"species": Creature.Species.SLIME,
		"area": Rect2(37.0, 86.0, 12.0, 12.0),
		"floor": -11.8,
		"spots": [Vector2(42.0, 95.0)],
		"facings": [-90.0],
	},
	{
		"species": Creature.Species.SLIME_BRUTE,
		"area": Rect2(-6.0, 70.0, 20.0, 20.0),
		"floor": -18.0,
		"spots": [Vector2(1.0, 83.6)],
		"facings": [100.0],
	},
	{
		"species": Creature.Species.SLIME,
		"area": Rect2(-6.0, 70.0, 20.0, 20.0),
		"floor": -18.0,
		"spots": [Vector2(-2.0, 79.0), Vector2(7.6, 76.0)],
		"facings": [60.0, 0.0],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + FLOOR.mounts


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]
