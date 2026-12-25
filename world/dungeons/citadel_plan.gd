class_name CitadelPlan
extends RefCounted
## A cidade do rei goblin debaixo da serra (floor_boss, a chave do andar), nos eixos da planta: x
## leste, z sul, zero no chão da boca, que olha para o norte. Fora, a muralha dupla de estacas, com
## as portas desencontradas, e a caveira do bicho que morava aqui antes deles. Dentro, uma sacada
## mostra a cidade inteira de uma vez: as tocas de couro em volta do caldeirão, a forja, o tambor. A
## descida é pela parede do oeste e a subida ao trono pela do leste; a despensa do saque fica no
## fundo, ao sul; a galeria do leste volta à entrada e só abre por dentro. No salão, os ídolos que o
## rei mandou fazer de si mesmo (FallingLoad) caem em cima dele. A rocha é de
## tools_src/boss_caves.py ("citadel"). Números do Claude.
const KIT: String = "res://art/dungeons/castle_kit.glb"
const MORE_KITS: Array[String] = [
	"res://art/dungeons/citadel_kit.glb",
	"res://art/dungeons/mine_kit.glb",
]
const FLOOR: CaveFloor = preload("res://art/dungeons/caves/citadel_floor.tres")

const ARENA_CENTER: Vector3 = Vector3(18.0, -4.0, 99.0)
const ARENA_RADIUS: float = 16.0
const FOG_DOOR_SPOT: Vector3 = Vector3(16.8, -3.9, 81.2)
const FOG_DOOR_SIZE: Vector2 = Vector2(7.8, 6.8)
const GATE_SPOT: Vector3 = Vector3(9.6, -0.5, 12.9)
const GATE_TURN: float = 80.0
const GATE_RISE: float = 3.3
const LEVER_SPOT: Vector3 = Vector3(14.6, -0.6, 12.2)
const CHEST_SPOT: Vector3 = Vector3(-28.0, -9.4, 87.6)
const CHEST_TURN: float = 125.0

const OUTLINE: Rect2 = Rect2(0.0, 0.0, 0.0, 0.0)
const PAVED: Array[Rect2] = []
const TRODDEN: Array[Rect2] = []
const TREES: Array = []

const GROUND: Dictionary = {
	"origin": Vector2(4142.0, 4458.0),
	"level": 85.0,
	"reach": 60.0,
	"pits": [[Rect2(-21.0, -36.0, 42.0, 36.0), 0.0, 1.35]],
	"pads": [[Rect2(-19.0, -33.0, 38.0, 33.0), 0.0, 8.0]],
	"road":
	[
		Vector3(-28.0, -72.0, 1.0),
		Vector3(-20.0, -60.0, 1.6),
		Vector3(-10.0, -48.0, 1.4),
		Vector3(-2.0, -39.0, 0.6),
		Vector3(0.0, -30.0, 0.0)
	],
	"yards": [Rect2(-17.0, -31.0, 34.0, 32.0)],
	"holes": [Rect2(-4.0, -2.0, 8.0, 8.0)],
}

const FIRE: Color = Color(1.0, 0.56, 0.24)
const COALS: Color = Color(1.0, 0.36, 0.12)
const CAVE: Dictionary = {
	"skin": "res://art/dungeons/caves/citadel.glb",
	"floor": "res://art/dungeons/caves/citadel_floor.tres",
	"look":
	{
		"damp": 0.2,
		"wall_tint": Color(0.72, 0.6, 0.5),
		"floor_dark_color": Color(0.27, 0.19, 0.13),
		"floor_light_color": Color(0.54, 0.4, 0.27),
	},
	"air": [AABB(Vector3(-40.0, -16.0, 4.0), Vector3(86.0, 38.0, 120.0))],
	"dark": [Color(0.46, 0.36, 0.3), 0.55],
	"shafts": [[Vector3(6.0, 13.0, 45.0), 3.6, 23.0, Color(0.85, 0.82, 0.75), 6.0]],
	"glows":
	[
		[Vector3(6.0, -6.4, 45.0), FIRE, 24.0, 5.0],
		[Vector3(3.5, -7.6, 57.4), COALS, 12.0, 2.6],
		[Vector3(-7.0, 1.0, 40.0), FIRE, 20.0, 3.0],
		[Vector3(17.0, 1.0, 53.0), FIRE, 20.0, 3.0],
		[Vector3(18.0, 5.0, 99.0), FIRE, 24.0, 4.4],
		# As brasas dos dois lados do círculo: o chão da luta se lê até a névoa.
		[Vector3(6.0, 0.6, 95.0), COALS, 14.0, 2.6],
		[Vector3(30.0, 0.6, 95.0), COALS, 14.0, 2.6],
		# As duas rampas da cidade: a que desce a oeste e a que sobe ao trono.
		[Vector3(-11.0, -1.0, 44.0), FIRE, 15.0, 2.6],
		[Vector3(23.0, -1.6, 50.0), FIRE, 15.0, 2.6],
		[Vector3(13.0, 0.4, 70.0), FIRE, 12.0, 2.0],
		[Vector3(18.0, -0.6, 107.0), COALS, 14.0, 2.4],
		# A âncora atrás do trono, para a silhueta dela sair do escuro.
		[Vector3(18.0, 3.4, 108.0), FIRE, 13.0, 2.4],
		[Vector3(-24.0, -6.0, 84.0), FIRE, 11.0, 1.6],
	],
}

const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"brazier": [Vector3(0.0, 1.08, 0.0), 0.8, 13.0],
	"brazier_iron": [Vector3(0.0, 1.5, 0.0), 0.95, 12.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
	"trophy_pole": [Vector3(0.1, 4.8, 0.0), 0.5, 9.0],
	"cauldron": [Vector3(0.0, 0.3, 0.0), 1.5, 14.0],
	"forge": [Vector3(0.0, 0.7, 1.6), 0.5, 9.0],
	"watchtower": [Vector3(0.9, 7.9, 1.75), 0.0, 9.0],
	"lantern_pole": [Vector3(0.05, 2.0, 0.55), 0.0, 9.0],
	"lantern_hook": [Vector3(0.0, -0.4, 0.5), 0.0, 9.5],
	"hut": [Vector3(0.0, 0.7, 1.9), 0.0, 6.5],
	"hut_stilts": [Vector3(1.7, 2.5, 2.0), 0.0, 7.0],
}

## Peças no terreiro: [peça, onde, giro].
const YARD: Array = [
	["skull_gate", Vector3(0.0, 0.0, -4.0), 180.0],
	# A de fora, com a porta no meio e uma torre de cada lado.
	["watchtower", Vector3(-6.4, 0.0, -30.0), 180.0],
	["watchtower", Vector3(6.4, 0.0, -30.0), 180.0],
	["palisade", Vector3(-11.4, 0.0, -30.4), 180.0],
	["palisade", Vector3(-17.2, 0.0, -29.6), 172.0],
	["palisade", Vector3(11.4, 0.0, -30.4), 180.0],
	["palisade", Vector3(17.2, 0.0, -29.6), 188.0],
	# A de dentro, com a porta a leste: quem entra atravessa o terreiro debaixo das torres.
	["palisade", Vector3(-15.0, 0.0, -14.6), 180.0],
	["palisade", Vector3(-9.0, 0.0, -14.8), 180.0],
	["palisade", Vector3(-3.0, 0.0, -14.6), 180.0],
	["palisade", Vector3(3.0, 0.0, -14.8), 180.0],
	["palisade", Vector3(15.6, 0.0, -14.6), 180.0],
	["war_banner", Vector3(-3.6, 0.0, -32.2), 180.0],
	["war_banner", Vector3(3.8, 0.0, -32.2), 180.0],
	["war_banner", Vector3(6.6, 0.0, -14.4), 170.0],
	["war_banner", Vector3(12.2, 0.0, -14.4), 190.0],
	["spikes", Vector3(-4.0, 0.0, -37.4), 20.0],
	["spikes", Vector3(5.6, 0.0, -36.6), -16.0],
	["spikes", Vector3(-11.0, 0.0, -34.4), 6.0],
	["spikes", Vector3(12.0, 0.0, -34.0), -8.0],
	["brazier_iron", Vector3(-7.4, 0.0, -7.0), 0.0],
	["brazier_iron", Vector3(7.0, 0.0, -7.0), 40.0],
	["war_drum", Vector3(-12.6, 0.0, -7.0), 130.0],
	["hut", Vector3(-13.4, 0.0, -21.6), 90.0],
	["meat_rack", Vector3(-8.4, 0.0, -25.4), 0.0],
	["campfire", Vector3(-7.2, 0.0, -20.6), 0.0],
	["hut", Vector3(14.0, 0.0, -7.4), 220.0],
	["bones", Vector3(3.4, 0.0, -7.6), 60.0],
	["bones", Vector3(-2.6, 0.0, -20.0), 150.0],
]
## Peças dentro da caverna: [peça, x, z, giro, quanto acima do chão dela].
const INSIDE: Array = [
	["cauldron", 6.0, 45.0, 0.0, 0.0],
	["forge", 3.6, 60.4, 180.0, 0.0],
	["war_drum", 11.4, 31.0, 0.0, 0.0],
	["brazier_iron", 8.3, 30.9, 20.0, 0.0],
	["hut_stilts", 0.4, 33.4, 20.0, 0.0],
	["hut_stilts", -6.6, 46.4, 90.0, 0.0],
	["hut", -5.0, 38.6, 60.0, 0.0],
	["hut", 17.0, 31.0, -40.0, 0.0],
	["hut", 14.4, 53.6, -140.0, 0.0],
	["hut_stilts", 18.6, 47.0, -90.0, 0.0],
	["hut", 21.0, 52.6, -100.0, 0.0],
	["hut", -11.0, 41.0, 80.0, 0.0],
	["war_banner", 2.6, 39.6, 150.0, 0.0],
	["war_banner", 10.0, 39.0, 200.0, 0.0],
	["trophy_pole", 3.0, 54.4, 20.0, 0.0],
	["trophy_pole", 11.4, 57.0, -30.0, 0.0],
	["trophy_pole", -2.0, 42.6, 70.0, 0.0],
	["meat_rack", 11.6, 41.0, 60.0, 0.0],
	["meat_rack", 1.4, 50.6, 130.0, 0.0],
	["war_banner", -1.0, 62.0, 200.0, 0.0],
	["bones", 3.0, 41.0, 0.0, 0.0],
	["bones", 9.6, 49.6, 100.0, 0.0],
	["spikes", -8.2, 56.6, 40.0, 0.0],
	["loot_pile", -21.6, 88.0, 0.0, 0.0],
	["loot_pile", -29.6, 82.2, 120.0, 0.0],
	["kings_seat", 18.0, 110.0, 180.0, 0.0],
	["loot_pile", 13.2, 111.6, 40.0, 0.0],
	["loot_pile", 22.8, 111.6, 200.0, 0.0],
	["war_banner", 14.4, 114.0, 180.0, 0.0],
	["war_banner", 21.6, 114.0, 180.0, 0.0],
	["brazier_iron", 11.0, 108.8, 0.0, 0.0],
	["brazier_iron", 25.0, 108.8, 30.0, 0.0],
	["brazier_iron", 3.6, 98.0, 60.0, 0.0],
	["brazier_iron", 32.4, 98.0, 0.0, 0.0],
	["war_drum", 5.0, 105.4, 120.0, 0.0],
	["war_drum", 31.0, 105.4, 240.0, 0.0],
]
## Os ídolos do salão (FallingLoad): [x, z, giro].
const LOADS: Array = [
	[10.2, 92.0, 150.0], [25.8, 92.0, 210.0], [9.4, 102.6, 100.0], [26.6, 102.6, 260.0]
]
## A ponta da Corrente (KingAnchor), com o trono entre as unhas dela: [x, z, giro].
const ANCHOR: Array = [[18.0, 112.2, 180.0]]

## Os tambores de guerra (WarDrum): onde estão, onde o goblin para para bater, o chão dele e dos que
## vêm, e as portas das tocas de onde eles saem.
const DRUMS: Array = [
	{
		"drum": Vector2(-12.6, -7.0),
		"stand": Vector2(-11.6, -7.85),
		"area": Rect2(-12.0, -12.6, 24.0, 11.0),
		"doors": [Vector2(11.8, -9.7), Vector2(11.0, -10.6)],
	},
	{
		"drum": Vector2(11.4, 31.0),
		"stand": Vector2(11.4, 32.3),
		"area": Rect2(-10.0, 32.0, 32.0, 26.0),
		"doors": [Vector2(15.1, 33.3), Vector2(-2.4, 40.1), Vector2(12.5, 51.3)],
	},
]

const GUARDS: Array = [
	{
		"species": Creature.Species.GOBLIN,
		"area": Rect2(-16.0, -28.0, 32.0, 12.0),
		"floor": 0.0,
		"spots": [Vector2(-3.0, -22.6), Vector2(3.0, -21.6)],
		"facings": [180.0, 190.0],
		"roles": ["archer", "blade"],
	},
	{
		"species": Creature.Species.GOBLIN_RAGGED,
		"area": Rect2(-12.0, -12.6, 24.0, 11.0),
		"floor": 0.0,
		"spots": [Vector2(-4.4, -6.6), Vector2(4.6, -5.0)],
		"facings": [150.0, 170.0],
	},
	{
		"species": Creature.Species.GOBLIN_RAGGED,
		"area": Rect2(-10.0, 32.0, 32.0, 26.0),
		"floor": -10.0,
		"spots": [Vector2(1.6, 45.0), Vector2(10.4, 45.6), Vector2(6.6, 40.4)],
		"facings": [90.0, -90.0, 0.0],
	},
	{
		"species": Creature.Species.GOBLIN,
		"area": Rect2(-10.0, 32.0, 32.0, 26.0),
		"floor": -10.0,
		"spots": [Vector2(5.0, 55.4), Vector2(9.0, 35.4)],
		"facings": [180.0, 0.0],
		"roles": ["blade", "archer"],
	},
	{
		"species": Creature.Species.GOBLIN,
		"area": Rect2(-31.0, 79.0, 12.0, 12.0),
		"floor": -9.4,
		"spots": [Vector2(-23.6, 83.0)],
		"facings": [30.0],
		"roles": ["blade"],
	},
	{
		"species": Creature.Species.GOBLIN,
		"area": Rect2(11.0, 62.0, 10.0, 16.0),
		"floor": -3.0,
		"spots": [Vector2(12.4, 71.0), Vector2(14.6, 73.0)],
		"facings": [200.0, 200.0],
		"roles": ["blade", "archer"],
	},
	# O tesouro que os dois de cima parecem guardar.
	{
		"species": Creature.Species.LOCKJAW,
		"area": Rect2(11.0, 62.0, 10.0, 16.0),
		"floor": -3.0,
		"spots": [Vector2(17.6, 74.6)],
		"facings": [215.0],
		"roles": [LockjawTactics.ROLE],
	},
]


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return YARD + INSIDE.map(_on_floor) + FLOOR.mounts


static func _on_floor(row: Array) -> Array:
	return [row[0], Vector3(row[1], FLOOR.height_at(row[1], row[2]) + row[4], row[2]), row[3]]
