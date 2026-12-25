class_name Almostead
extends Node3D
## Uma aldeia de slimes grandes. Eles engoliram gente um dia e guardaram a forma: ficam de pé e
## fazem o que viram pela janela. Casas que são só a cara de uma casa, derramadas deles mesmos,
## com porta de verdade colada na frente e a última refeição ainda dentro; a mesa posta para
## ninguém; o varal de couros de lobo e javali. No meio, a manilha da Corrente que enferruja na
## água: é dali que slime nasce, e é ferro que eles procuram no sangue da caça. Na mata em volta,
## quem veio olhar deixou avisos e cadernos. Peças: tools_src/build_almosteads.py. Textos e
## números do Claude.

const MODELS: String = "res://art/almostead/%s.gltf"
const PLAN_PATH: String = "res://art/almostead/plan.json"
const SEEN: float = 300.0
## Peça, à direita, à frente, para onde a frente dela olha (à direita, à frente).
const PIECES: Array[Array] = [
	["well", Vector2(0.0, 0.0), Vector2(0.0, 40.0)],
	["house_gable", Vector2(-16.5, -7.0), Vector2(-3.0, -1.0)],
	["house_tall", Vector2(-3.5, -19.5), Vector2(-1.0, 0.0)],
	["house_low", Vector2(15.5, -10.5), Vector2(2.0, -1.0)],
	["house_gable", Vector2(18.5, 7.0), Vector2(3.0, 3.0)],
	["house_tall", Vector2(-17.5, 9.5), Vector2(-3.0, 5.0)],
	["table", Vector2(9.0, 14.6), Vector2(6.0, 30.0)],
	["washing", Vector2(-7.6, 14.6), Vector2(-5.0, 40.0)],
	["guest", Vector2(5.0, 18.2), Vector2(0.0, 50.0)],
	["signpost", Vector2(-2.6, 25.5), Vector2(1.0, 50.0)],
	["fence", Vector2(-7.4, 25.6), Vector2(-9.5, 40.0)],
	["fence", Vector2(-12.0, 24.2), Vector2(-17.0, 38.0)],
	["fence", Vector2(4.8, 26.2), Vector2(6.0, 40.0)],
	["fence", Vector2(9.4, 25.0), Vector2(13.0, 38.0)],
	["fence", Vector2(13.8, 22.8), Vector2(21.0, 34.0)],
	["fence", Vector2(24.6, -3.0), Vector2(40.0, -4.0)],
	["fence", Vector2(24.8, -7.8), Vector2(40.0, -12.0)],
	["kill_wolf", Vector2(-24.0, 0.5), Vector2(-20.0, 20.0)],
	["kill_boar", Vector2(8.5, -20.5), Vector2(20.0, -4.0)],
	["kill_boar", Vector2(8.8, 47.0), Vector2(-20.0, 60.0)],
	["kill_wolf", Vector2(-34.0, -30.0), Vector2(-60.0, -20.0)],
	["blind", Vector2(-15.5, 46.0), Vector2(-3.0, 0.0)],
]
## Quanto da trilha, contando da estrada, há até o aviso.
const WARNING_BACK: float = 13.0
const LAMP: Color = Color(1.0, 0.72, 0.4)
const GLOW: Color = Color(0.55, 1.0, 0.4)
const LAMP_ENERGY: float = 2.4
const LAMP_RANGE: float = 9.0
## O que a gente escreveu na entrada da trilha.
const WARNINGS: Array[String] = [
	"ALMOSTEAD\nNot a village. Do not knock.",
	"The lamps are lit.\nNobody lit them. Go home.",
	"If it waves, do not wave back.\nIt keeps what it learns.",
	"ALMOSTEAD\nThe last true door is behind you.",
	"Count your party going in.\nCount it again coming out.",
]
## O caderno de quem vigia: cada aldeia conta um pedaço de onde vêm e do que comem.
const NOTES: Array[String] = [
	(
		"The shackle fell before my grandmother was born.\nWhere it rusts, the wet wakes up.\n"
		+ "That is all a slime is."
	),
	(
		"Boars at dusk, wolves by night. Never the road.\nIt is the blood they want.\n"
		+ "There is iron in it."
	),
	(
		"The small ones never stand.\nThe tall ones each swallowed somebody, once,\n"
		+ "and liked the shape."
	),
	(
		"They poured a chimney today. Nothing burns under it.\n"
		+ "They watched it all evening, the way we do."
	),
	"They walk in through the wall.\nThe door is for us.",
]
const THEIR_BOARD: String = "It is nearly a word."
const LOOT: Array[Dictionary] = [
	{&"slime_jelly": 2, &"chain_iron": 2},
	{&"wolf_pelt": 2, &"chain_iron": 1, &"health_potion": 1},
	{&"slime_jelly": 1, &"mana_crystal": 1, &"chain_iron": 1},
]
const COINS: Array[int] = [80, 95, 110]
## O baú de quem não voltou, atrás da casa alta.
const CHEST: Vector2 = Vector2(-7.4, -23.6)

static var _plan: Dictionary = {}

var home: AlmosteadGround.Home
var ground: Callable
var chest: DungeonChest
var warning: CarvedStone
var notes: CarvedStone


func _init(where: AlmosteadGround.Home, world_ground: Callable, day_night: DayNightCycle) -> void:
	var lamps: Array[OmniLight3D] = []

	home = where
	ground = world_ground
	name = "Almostead%d" % home.number
	position = Vector3(home.at.x, float(ground.call(home.at.x, home.at.y)), home.at.y)

	for entry: Array in PIECES:
		lamps.append_array(_raise(entry[0], entry[1], entry[2]))

	var gate: float = home.trail - WARNING_BACK
	var beside_trail: Vector2 = Vector2(home.sway(gate) - 2.1, gate)

	lamps.append_array(_raise("warning", beside_trail, Vector2(0.0, home.trail + 20.0)))
	warning = _write(WARNINGS[home.number], beside_trail, 2.6, "Read the board", 2.6)
	notes = _write(NOTES[home.number], Vector2(-15.2, 47.0), 2.2, "Read the notebook", 2.6)
	_write(THEIR_BOARD, Vector2(-2.6, 25.7), 3.0, "Read their board", 2.2)
	add_child(LampRow.new(lamps, day_night))
	_hide_chest()


## Um ponto (à direita, à frente) neste nó, no chão do mundo.
func spot(at: Vector2) -> Vector3:
	var flat: Vector2 = home.beside(at.x, at.y)

	return Vector3(
		flat.x - position.x, float(ground.call(flat.x, flat.y)) - position.y, flat.y - position.z
	)


## O giro de quem está em at e olha para to.
func facing(at: Vector2, to: Vector2) -> float:
	var way: Vector2 = home.beside(to.x, to.y) - home.beside(at.x, at.y)

	return atan2(way.x, way.y)


func _raise(piece: String, at: Vector2, to: Vector2) -> Array[OmniLight3D]:
	var shown: Node3D = BuiltPiece.raise(MODELS, piece, true, SEEN)
	var found: Array[OmniLight3D] = []

	shown.position = spot(at)
	shown.rotation.y = facing(at, to)
	add_child(shown)

	for mark: Array in _glows_of(piece):
		var here: Vector3 = shown.transform * Vector3(mark[0], mark[1], mark[2])
		var color: Color = GLOW if piece == "well" else LAMP

		found.append(BuiltPiece.lamp(here, color, LAMP_ENERGY, LAMP_RANGE))

	return found


static func _glows_of(piece: String) -> Array:
	if _plan.is_empty():
		_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))

	return (_plan.get(piece, {}) as Dictionary).get("glows", [])


func _write(what: String, at: Vector2, height: float, prompt: String, reach: float) -> CarvedStone:
	var stone: CarvedStone = CarvedStone.new(what, height, prompt, reach)

	stone.position = spot(at)
	add_child(stone)

	return stone


func _hide_chest() -> void:
	var luck: int = home.number % LOOT.size()

	chest = DungeonChest.make(DungeonKit.of(FortPostern.CHEST_KIT))
	chest.loot.assign(LOOT[luck])
	chest.coins = COINS[luck]
	chest.position = spot(CHEST)
	chest.rotation.y = facing(CHEST, Vector2.ZERO)
	add_child(chest)
