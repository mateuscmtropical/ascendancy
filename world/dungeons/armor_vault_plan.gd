class_name ArmorVaultPlan
extends RefCounted
## Planta da masmorra das armaduras vivas (chefe boss_2), no espaço do lugar: x leste, z sul, y para
## cima, zero no chão do campo. O castelo em ruínas (CastleRuinsPlan) é a entrada; do fundo do salão
## dele se sobe a uma cratera de três terraços em volta de um poço de lava e se desce até o chefe:
## - y 9,6: guarita (sem saída), salão das sentinelas, corredor dos troféus, torre quebrada (a queda
##   de mão única);
## - y 6,4: grande forja, depósito de minério (sem saída), ponte sobre a lava, galeria das estátuas,
##   altar (sem saída);
## - y 3,2: margem da lava, passagem sob a ponte, antecâmara;
## - y 0: corredor do poço, com a grade que só abre por dentro para o campo, e a arena redonda.
## Um caminho só, e os cantos sem saída guardam os baús. A estrutura (laço em volta de um vazio,
## degraus, queda sem volta, atalho no fim) é a do Undead Settlement do Dark Souls 3, sem copiar o
## traçado; a armadura que parece estátua é o Armos do Zelda. Medidas e quantidades do Claude.
## Ainda não é a planta do catálogo: test_armor_vault a monta à parte.

const KIT: String = CastleRuinsPlan.KIT
## Kits que se somam ao KIT.
const MORE_KITS: Array[String] = ["res://art/dungeons/armory_kit.glb"]
## O meio do quadrado (0, 0) das salas: o meio do poço.
const CRATER: Vector2 = Vector2(0.0, 112.0)
const LOW: float = 3.2
const MIDDLE: float = 6.4
const HIGH: float = 9.6

const ARENA_CENTER: Vector3 = Vector3(57.2, 0.0, 126.0)
const ARENA_RADIUS: float = 13.5
## A parede da arena: 24 lados de 4 m, com o do oeste aberto (a porta).
const RING_SIDES: int = 24
const RING_RADIUS: float = 15.19
const RING_WALLS: Array[String] = ["hall_wall_plain", "hall_wall_b", "hall_wall_c"]
const FOG_DOOR_SPOT: Vector3 = Vector3(42.0, 0.0, 126.0)
const FOG_DOOR_SIZE: Vector2 = Vector2(4.0, 6.6)
## A grade e o baú da torre são os do castelo; os de cá ficam em EXTRA_GATES e EXTRA_CHESTS.
const GATE_SPOT: Vector3 = CastleRuinsPlan.GATE_SPOT
const GATE_RISE: float = CastleRuinsPlan.GATE_RISE
const LEVER_SPOT: Vector3 = CastleRuinsPlan.LEVER_SPOT
const CHEST_SPOT: Vector3 = CastleRuinsPlan.CHEST_SPOT
const CHEST_TURN: float = CastleRuinsPlan.CHEST_TURN
## Grades a mais: [pé, alavanca, quanto sobe]. A do corredor do poço desce para dentro do chão.
const EXTRA_GATES: Array = [[Vector3(40, 0, 130), Vector3(36.4, 0, 128.4), -5.6]]
## Baús a mais: [pé, giro].
const EXTRA_CHESTS: Array = [
	[Vector3(-16.4, HIGH, 78), 90.0],
	[Vector3(-12.2, MIDDLE, 133.4), 45.0],
	[Vector3(15.6, MIDDLE, 88), -90.0],
	[Vector3(9.6, LOW, 128.2), 180.0],
	[Vector3(14.4, LOW, 128.2), 180.0],
]
## Lava: [retângulo (x, z), altura do lume].
const LAVA: Array = [[Rect2(-10, 94, 28, 28), 0.35], [Rect2(18, 82, 12, 40), 0.35]]

const OUTLINE: Rect2 = Rect2(-31.0, -38.0, 107.0, 182.0)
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
	Rect2(-6.0, 46.0, 12.0, 28.0),
	Rect2(-30.0, 74.0, 68.0, 68.0),
	Rect2(38.0, 110.0, 35.0, 32.0),
]
const TRODDEN: Array[Rect2] = [
	Rect2(-1.6, -60.0, 3.2, 16.0),
	Rect2(-3.4, -72.0, 3.4, 13.0),
	Rect2(-5.6, -82.0, 3.6, 11.0),
	Rect2(-5.0, -45.0, 10.0, 7.0),
	Rect2(-30.0, -39.0, 61.0, 2.5),
	Rect2(-30.0, -38.0, 2.5, 64.0),
	Rect2(28.0, -38.0, 2.5, 54.0),
	Rect2(36.0, 130.5, 8.0, 8.0),
]

const OLD_FLOOR: Array[String] = ["hall_floor_a", "hall_floor_a", "hall_floor_b"]
const ROUGH_FLOOR: Array[String] = ["floor_worn", "floor_b", "floor_worn"]
const HALL_WALLS: Array[String] = ["hall_wall_plain", "hall_wall_c", "hall_wall_b"]
const PLAIN_WALLS: Array[String] = ["hall_wall_c", "hall_wall_plain"]
const TRENCH_WALLS: Array[String] = [DungeonRooms.TRENCH]
const ROOMS: Array[Dictionary] = [
	{
		"name": "Grand stair",
		"at": Rect2i(-1, -16, 3, 3),
		"level": 1,
		"floor": OLD_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Stair landing",
		"at": Rect2i(-1, -13, 3, 3),
		"level": 2,
		"floor": OLD_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Crater gate",
		"at": Rect2i(-1, -10, 3, 3),
		"level": 3,
		"floor": OLD_FLOOR,
		"walls": HALL_WALLS,
	},
	{
		"name": "Guard room",
		"at": Rect2i(-4, -9, 3, 2),
		"level": 3,
		"floor": ROUGH_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Hall of sentinels",
		"at": Rect2i(2, -9, 6, 2),
		"level": 3,
		"floor": OLD_FLOOR,
		"walls": HALL_WALLS,
	},
	{
		"name": "Trophy corridor",
		"at": Rect2i(8, -9, 2, 15),
		"level": 3,
		"floor": OLD_FLOOR,
		"walls": HALL_WALLS,
	},
	{
		"name": "Broken tower",
		"at": Rect2i(8, 6, 2, 2),
		"level": 3,
		"floor": ROUGH_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Great forge",
		"at": Rect2i(0, 5, 8, 3),
		"level": 2,
		"floor": ROUGH_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Ore store",
		"at": Rect2i(-3, 5, 3, 3),
		"level": 2,
		"floor": ROUGH_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Statue gallery",
		"at": Rect2i(-7, -7, 9, 3),
		"level": 2,
		"floor": OLD_FLOOR,
		"walls": HALL_WALLS,
	},
	{
		"name": "Altar",
		"at": Rect2i(2, -7, 3, 3),
		"level": 2,
		"floor": OLD_FLOOR,
		"walls": HALL_WALLS,
	},
	{
		"name": "Lava shore",
		"at": Rect2i(-4, -4, 2, 9),
		"level": 1,
		"floor": ROUGH_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Under the bridge",
		"at": Rect2i(-2, 3, 4, 2),
		"level": 1,
		"floor": ROUGH_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Antechamber",
		"at": Rect2i(2, 3, 3, 2),
		"level": 1,
		"floor": OLD_FLOOR,
		"walls": PLAIN_WALLS,
	},
	{
		"name": "Pit corridor",
		"at": Rect2i(5, 3, 6, 2),
		"level": 0,
		"floor": ROUGH_FLOOR,
		"walls": TRENCH_WALLS,
	},
	{"name": "Lava", "at": Rect2i(-2, -4, 7, 7), "level": 0},
	{"name": "Lava", "at": Rect2i(5, -7, 3, 10), "level": 0},
]
## Por onde se passa: [quadrado (coluna, andar, fileira), lado].
const OPENINGS: Array = [
	# do salão do castelo à escadaria
	[Vector3i(-1, 1, -16), Vector2i(0, -1)],
	[Vector3i(0, 1, -16), Vector2i(0, -1)],
	[Vector3i(1, 1, -16), Vector2i(0, -1)],
	# os dois lances
	[Vector3i(-1, 2, -13), Vector2i(0, -1)],
	[Vector3i(0, 2, -13), Vector2i(0, -1)],
	[Vector3i(1, 2, -13), Vector2i(0, -1)],
	[Vector3i(-1, 3, -10), Vector2i(0, -1)],
	[Vector3i(0, 3, -10), Vector2i(0, -1)],
	[Vector3i(1, 3, -10), Vector2i(0, -1)],
	# terraço de cima
	[Vector3i(-1, 3, -9), Vector2i(-1, 0)],
	[Vector3i(1, 3, -9), Vector2i(1, 0)],
	[Vector3i(1, 3, -8), Vector2i(1, 0)],
	[Vector3i(7, 3, -9), Vector2i(1, 0)],
	[Vector3i(9, 3, 5), Vector2i(0, 1)],
	# a queda de mão única para a forja
	[Vector3i(8, 3, 6), Vector2i(-1, 0)],
	# terraço do meio: depósito, as duas pontas da ponte, altar
	[Vector3i(0, 2, 7), Vector2i(-1, 0)],
	[Vector3i(0, 2, 5), Vector2i(0, -1)],
	[Vector3i(0, 2, -5), Vector2i(0, 1)],
	[Vector3i(1, 2, -7), Vector2i(1, 0)],
	# a escada para a margem da lava
	[Vector3i(-4, 2, -5), Vector2i(0, 1)],
	[Vector3i(-3, 2, -5), Vector2i(0, 1)],
	# terraço de baixo
	[Vector3i(-3, 1, 3), Vector2i(1, 0)],
	[Vector3i(-3, 1, 4), Vector2i(1, 0)],
	[Vector3i(1, 1, 3), Vector2i(1, 0)],
	[Vector3i(1, 1, 4), Vector2i(1, 0)],
	[Vector3i(4, 1, 3), Vector2i(1, 0)],
	[Vector3i(4, 1, 4), Vector2i(1, 0)],
	# a arena e a grade do atalho
	[Vector3i(10, 0, 3), Vector2i(1, 0)],
	[Vector3i(10, 0, 4), Vector2i(1, 0)],
	[Vector3i(10, 0, 4), Vector2i(0, 1)],
]
## Paredes com nicho, cada uma com a sua armadura: a que acorda está em GUARDS, a de enfeite em
## STATUES (ArmorVaultDwellers), e quem passa não sabe qual é qual.
const NICHES: Array = [
	[Vector3i(7, 3, -9), Vector2i(0, -1)],
	[Vector3i(3, 3, -9), Vector2i(0, -1)],
	[Vector3i(5, 3, -9), Vector2i(0, -1)],
	[Vector3i(6, 3, -9), Vector2i(0, -1)],
	[Vector3i(9, 3, -6), Vector2i(1, 0)],
	[Vector3i(9, 3, -3), Vector2i(1, 0)],
	[Vector3i(9, 3, 1), Vector2i(1, 0)],
	[Vector3i(-6, 2, -7), Vector2i(0, -1)],
	[Vector3i(-7, 2, -5), Vector2i(-1, 0)],
	[Vector3i(-4, 1, -1), Vector2i(-1, 0)],
	[Vector3i(-4, 1, 2), Vector2i(-1, 0)],
]
## Quem mora aqui (ArmorVaultDwellers).
const GUARDS: Array = ArmorVaultDwellers.GUARDS
const STATUES: Array = ArmorVaultDwellers.STATUES

## O que muda no castelo: o fundo do salão vira porta, o trono dá um passo à frente para deixar
## passar, e o entulho de fora sai do caminho da escadaria.
const CASTLE_WITHOUT: Array[String] = ["great_window", "throne"]
const STAIR_WELL: Rect2 = Rect2(-7.0, 47.0, 14.0, 30.0)
const THRONE_CANDLES: Rect2 = Rect2(-3.0, 40.5, 6.0, 1.0)

const WALLS: Array = [
	["hall_front", Vector3(0, LOW, 46), 0],
	["throne", Vector3(0, LOW, 37), 180],
	["stairs_wide", Vector3(0, LOW, 54.86), 180],
	["stairs_wide", Vector3(0, MIDDLE, 66.86), 180],
	["stairs_narrow", Vector3(-15.1, LOW, 97.14), 0],
	["stairs_narrow", Vector3(-12.9, LOW, 97.14), 0],
	["stairs_wide", Vector3(21.14, 0, 126), 90],
	["bridge_pier", Vector3(0, 0, 100), 90],
	["bridge_pier", Vector3(0, 0, 108), 90],
	["bridge_pier", Vector3(0, 0, 116), 90],
	["bridge_pier", Vector3(0, 0, 126), 90],
	["floor_rosette", ARENA_CENTER, 0],
	["throne", Vector3(67.2, 0, 126), -90],
]
## A ponte: o primeiro vão, o passo e quantos.
const BRIDGE: Array = [Vector3(0, MIDDLE, 96), Vector3(0, 0, 4), 9]

const DRESSING: Array = [
	# escadaria
	["brazier", Vector3(-4.8, LOW, 48.6), 0],
	["brazier", Vector3(4.8, LOW, 48.6), 0],
	["brazier", Vector3(-4.8, HIGH, 72.4), 0],
	["brazier", Vector3(4.8, HIGH, 72.4), 0],
	["rubble_s", Vector3(4.8, MIDDLE, 60.6), 40],
	# guarita
	["weapon_rack", Vector3(-9.4, HIGH, 75.4), 0],
	["candles", Vector3(-16.6, HIGH, 80.2), 30],
	["torch", Vector3(-12, HIGH + 2.4, 81.4), 180],
	# sentinelas
	["brazier", Vector3(8, HIGH, 80.4), 0],
	["brazier", Vector3(20, HIGH, 80.4), 0],
	["rubble_s", Vector3(16, HIGH, 80.4), 100],
	# troféus: braseiros a oeste, na beira da lava
	["brazier", Vector3(31.4, HIGH, 84), 0],
	["brazier", Vector3(31.4, HIGH, 100), 0],
	["brazier", Vector3(31.4, HIGH, 116), 0],
	["weapon_rack", Vector3(37, HIGH, 94), 90],
	["weapon_rack", Vector3(37, HIGH, 122), 90],
	["bones", Vector3(36.4, HIGH + 0.08, 104), 0],
	# torre quebrada
	["rubble_m", Vector3(35.4, HIGH, 139.4), 0],
	["torch", Vector3(37.4, HIGH + 2.4, 136), -90],
	# grande forja
	["forge_hearth", Vector3(20, MIDDLE, 140.4), 180],
	["forge_hearth", Vector3(10, MIDDLE, 140.4), 180],
	["anvil", Vector3(20.4, MIDDLE, 137.8), 20],
	["anvil", Vector3(9.4, MIDDLE, 137.8), 160],
	["weapon_rack", Vector3(15, MIDDLE, 140.6), 180],
	["rubble_s", Vector3(27.6, MIDDLE, 140.2), 0],
	# depósito
	["ore_pile", Vector3(-11.6, MIDDLE, 139.6), 20],
	["ore_pile", Vector3(-4.2, MIDDLE, 132.2), 200],
	["torch", Vector3(-8, MIDDLE + 2.4, 130.6), 0],
	# galeria e altar
	["brazier", Vector3(-19.4, MIDDLE, 92.6), 0],
	["brazier", Vector3(4.6, MIDDLE, 92.4), 0],
	["candles", Vector3(-25.6, MIDDLE, 92.6), 0],
	["tomb", Vector3(12, MIDDLE, 92), 90],
	["candles", Vector3(12, MIDDLE + 1.1, 92), 0],
	["candles", Vector3(16.6, MIDDLE, 90.4), 60],
	["candles", Vector3(16.6, MIDDLE, 85.4), 200],
	# margem da lava
	["bones", Vector3(-12, LOW + 0.08, 104), 0],
	["rubble_s", Vector3(-11.8, LOW, 116), 60],
	["torch", Vector3(-17.4, LOW + 2.4, 114), 90],
	# antecâmara: o descanso antes do chefe
	["brazier", Vector3(7.2, LOW, 123.4), 0],
	["brazier", Vector3(16.8, LOW, 123.4), 0],
	["candles", Vector3(12, LOW, 128.8), 0],
	["banner_short", Vector3(12, LOW + 2.9, 129.3), 180],
	# corredor do poço
	["torch", Vector3(28, 2.4, 122.7), 0],
	["torch", Vector3(36, 2.4, 122.7), 0],
	["torch", Vector3(30, 2.4, 129.3), 180],
	# arena
	["brazier", Vector3(64.6, 0, 120.4), 0],
	["brazier", Vector3(64.6, 0, 131.6), 0],
	["brazier", Vector3(50, 0, 115.6), 0],
	["brazier", Vector3(50, 0, 136.4), 0],
	["rubble_m", Vector3(57, 0, 138.6), 0],
	["rubble_s", Vector3(58.4, 0, 113.4), 90],
]
const FLAME_BY_PIECE: Dictionary[String, Array] = {
	"torch": [Vector3(0.0, 0.5, 0.36), 0.34, 8.0],
	"brazier": [Vector3(0.0, 1.08, 0.0), 0.8, 15.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 0.9, 11.0],
	"forge_hearth": [Vector3(0.0, 1.05, 0.0), 0.7, 12.0],
}
const TREES: Array = CastleRuinsPlan.TREES
## Os quadrados em que cabe o piso da arena.
const ARENA_FLOOR: Dictionary = {"at": Rect2i(11, 0, 8, 8), "level": 0}


## Todas as peças montadas: [nome, posição, giro].
static func pieces() -> Array:
	return (
		CastleRuinsPlan.pieces().filter(_stays_in_the_castle)
		+ DungeonRooms.pieces(ROOMS, OPENINGS, NICHES, CRATER)
		+ range(BRIDGE[2]).map(_bridge_span)
		+ range(1, RING_SIDES).map(_ring_wall)
		+ DungeonRooms.floor_of(ARENA_FLOOR, ROUGH_FLOOR, CRATER).filter(_is_in_the_arena)
		+ WALLS
		+ DRESSING
	)


static func _stays_in_the_castle(piece: Array) -> bool:
	var spot: Vector2 = Vector2(piece[1].x, piece[1].z)

	return (
		piece[0] not in CASTLE_WITHOUT
		and not STAIR_WELL.has_point(spot)
		and not THRONE_CANDLES.has_point(spot)
	)


static func _bridge_span(index: int) -> Array:
	return ["bridge_span", BRIDGE[0] + BRIDGE[1] * index, 90.0]


## O lado 0 da roda olha para o oeste: é a porta, e fica aberto.
static func _ring_wall(side: int) -> Array:
	var turn: float = -90.0 + side * 360.0 / RING_SIDES
	var outward: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(turn))

	return [RING_WALLS[side % RING_WALLS.size()], ARENA_CENTER + outward * RING_RADIUS, turn]


static func _is_in_the_arena(tile: Array) -> bool:
	return tile[1].distance_to(ARENA_CENTER) < RING_RADIUS + 0.4
