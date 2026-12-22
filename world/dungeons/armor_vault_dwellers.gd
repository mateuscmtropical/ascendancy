class_name ArmorVaultDwellers
extends RefCounted
## As armaduras da masmorra (ArmorVaultPlan), as que acordam e as de enfeite, em metros da planta.

const LOW: float = 3.2
const MIDDLE: float = 6.4
const HIGH: float = 9.6
## Armaduras de enfeite, que nunca acordam: [pé, giro].
const STATUES: Array = [
	[Vector3(28, HIGH, 74.3), 0.0],
	[Vector3(24, HIGH, 74.3), 0.0],
	[Vector3(37.7, HIGH, 100), -90.0],
	[Vector3(37.7, HIGH, 116), -90.0],
	[Vector3(-29.7, MIDDLE, 92), 90.0],
	[Vector3(-4, MIDDLE, 83.4), 0.0],
	[Vector3(-12, MIDDLE, 83.4), 0.0],
	[Vector3(-17.7, LOW, 120), 90.0],
]

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
## As classes das armaduras (pedido do dono, 21/12): o plano já diz a de cada uma.
const WARRIOR: String = "warrior"
const ASSASSIN: String = "assassin"
const ARCHER: String = "archer"
const MAGE: String = "mage"
## 26 armaduras; cada posto é um bando à parte de no máximo 4. spots, facings (graus, 0 olha para o
## sul) e roles na mesma ordem. As primeiras salas só têm guerreiro, cada classe nova aparece
## sozinha antes de aparecer misturada, e nunca há dois magos juntos (um curaria o outro).
const GUARDS: Array = [
	# castelo: só guerreiros
	{
		"species": ARMOR,
		"area": Rect2(-3.5, -29, 11, 16),
		"floor": 0.1,
		"spots": [Vector2(7, -19), Vector2(-2, -15)],
		"facings": [180.0, 180.0],
		"roles": [WARRIOR, WARRIOR],
	},
	{
		"species": ARMOR,
		"area": Rect2(-21, -27, 5, 14),
		"floor": 0.1,
		"spots": [Vector2(-18.5, -20)],
		"facings": [180.0],
		"roles": [WARRIOR],
	},
	{
		"species": ARMOR,
		"area": Rect2(25.2, -7, 1, 13),
		"floor": MIDDLE + 0.1,
		"spots": [Vector2(25.7, 2)],
		"facings": [180.0],
		"roles": [WARRIOR],
	},
	{
		"species": ARMOR,
		"area": Rect2(-8, 1.5, 22, 8),
		"floor": LOW + 0.1,
		"spots": [Vector2(-4, 6), Vector2(9, 5)],
		"facings": [180.0, -90.0],
		"roles": [WARRIOR, WARRIOR],
	},
	# salão do trono vazio
	{
		"species": ARMOR,
		"area": Rect2(-10, 19, 20, 14),
		"floor": LOW + 0.1,
		"spots": [Vector2(-5, 31), Vector2(5, 31)],
		"facings": [180.0, 180.0],
		"roles": [WARRIOR, WARRIOR],
	},
	# guarita: o assassino espera ao lado da porta, de costas para ela
	{
		"species": ARMOR,
		"area": Rect2(-15, 75.5, 8, 5.5),
		"floor": HIGH + 0.1,
		"spots": [Vector2(-7.4, 80.6)],
		"facings": [-90.0],
		"roles": [ASSASSIN],
	},
	# salão das sentinelas
	{
		"species": ARMOR,
		"area": Rect2(7.5, 74.3, 21, 6),
		"floor": HIGH + 0.1,
		"spots": [Vector2(12, 74.3), Vector2(20, 74.3)],
		"facings": [0.0, 0.0],
		"roles": [WARRIOR, WARRIOR],
	},
	# corredor dos troféus: em linha reta, uma classe nova de cada vez
	{
		"species": ARMOR,
		"area": Rect2(31.5, 80, 6.4, 16),
		"floor": HIGH + 0.1,
		"spots": [Vector2(37.7, 88)],
		"facings": [-90.0],
		"roles": [ASSASSIN],
	},
	{
		"species": ARMOR,
		"area": Rect2(31.5, 98, 6.4, 14),
		"floor": HIGH + 0.1,
		"spots": [Vector2(34, 110)],
		"facings": [180.0],
		"roles": [ARCHER],
	},
	{
		"species": ARMOR,
		"area": Rect2(31.5, 114, 6.4, 16),
		"floor": HIGH + 0.1,
		"spots": [Vector2(34, 128)],
		"facings": [180.0],
		"roles": [MAGE],
	},
	# grande forja: os de longe no fundo
	{
		"species": ARMOR,
		"area": Rect2(0, 131.5, 23, 5.2),
		"floor": MIDDLE + 0.1,
		"spots": [Vector2(17, 133), Vector2(12, 136), Vector2(4, 132.4), Vector2(2, 136)],
		"facings": [90.0, 90.0, 90.0, 90.0],
		"roles": [WARRIOR, WARRIOR, ARCHER, MAGE],
	},
	# ponte: o arqueiro na outra ponta
	{
		"species": ARMOR,
		"area": Rect2(-1, 97, 2, 28),
		"floor": MIDDLE + 0.1,
		"spots": [Vector2(0, 113), Vector2(0, 99)],
		"facings": [0.0, 0.0],
		"roles": [WARRIOR, ARCHER],
	},
	# galeria das estátuas: dois assassinos entre as de enfeite, o mago no fundo
	{
		"species": ARMOR,
		"area": Rect2(-28.5, 82.3, 26, 10),
		"floor": MIDDLE + 0.1,
		"spots": [Vector2(-8, 83.4), Vector2(-24, 82.3), Vector2(-27, 88)],
		"facings": [0.0, 0.0, 90.0],
		"roles": [ASSASSIN, ASSASSIN, MAGE],
	},
	# margem da lava
	{
		"species": ARMOR,
		"area": Rect2(-17.7, 101.5, 6.2, 12),
		"floor": LOW + 0.1,
		"spots": [Vector2(-17.7, 108)],
		"facings": [90.0],
		"roles": [ASSASSIN],
	},
	{
		"species": ARMOR,
		"area": Rect2(-17.7, 115, 6.2, 13.4),
		"floor": LOW + 0.1,
		"spots": [Vector2(-12.2, 121), Vector2(-15.6, 127.6)],
		"facings": [180.0, 180.0],
		"roles": [ARCHER, MAGE],
	},
]
