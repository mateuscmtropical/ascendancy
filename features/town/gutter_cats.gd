class_name GutterCats
extends Node3D
## Os gatos da ladeira de Glasshaven, na sarjeta seca (RainGutters.SIDES). Quando a água corre eles
## já não estão, e voltam com ela seca; ninguém os vê sumir de perto. Lugares, cores e frases do
## Claude, o dono não escolheu.

## side e step: que ponto de que sarjeta; turn: graus.
const CATS: Array[Dictionary] = [
	{
		"side": 0,
		"step": 27,
		"turn": -150.0,
		"pose": StreetCat.Pose.SIT,
		"coat": Color(0.74, 0.42, 0.17),
		"stripe": Color(0.42, 0.19, 0.07),
		"says":
		[
			"It leans on your hand as if you owed it rent.",
			"One ear has a notch in it.\nThe other cat has a worse one.",
			"It allows this.",
		],
	},
	{
		"side": 1,
		"step": 12,
		"turn": 150.0,
		"pose": StreetCat.Pose.LOAF,
		"coat": Color(0.4, 0.39, 0.38),
		"stripe": Color(0.13, 0.13, 0.14),
		"says":
		[
			"Warm as a stone by the furnace.",
			"There is glass dust in its fur.\nIt glitters, and does not care.",
		],
	},
	{
		"side": 1,
		"step": 41,
		"turn": 62.0,
		"pose": StreetCat.Pose.SIT,
		"coat": Color(0.12, 0.11, 0.12),
		"stripe": Color(0.05, 0.05, 0.06),
		"says":
		[
			"It looks past you, up at the wall.\nThen at you, as if you should have done something.",
			"No collar. It has the whole street.",
		],
	},
]
## Só some ou volta com o herói a mais disto.
const UNSEEN: float = 24.0
const LOOK_SECONDS: float = 0.5

var gutters: RainGutters
var listener: Node3D
var cats: Array[StreetCat] = []

var _look_left: float = 0.0


func _init(runs: RainGutters, hero: Node3D) -> void:
	name = "GutterCats"
	gutters = runs
	listener = hero

	for one in CATS:
		var cat: StreetCat = StreetCat.new(one["pose"], one["coat"], one["stripe"], one["says"])

		cat.position = RainGutters.SIDES[one["side"]][one["step"]]
		cat.rotation_degrees.y = one["turn"]
		cat.listener = hero
		cats.append(cat)
		add_child(cat)


func _process(delta: float) -> void:
	_look_left -= delta

	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		mind_the_water()


func mind_the_water() -> void:
	for cat in cats:
		if listener != null and listener.global_position.distance_to(cat.global_position) < UNSEEN:
			continue

		cat.visible = gutters.fullness <= RainGutters.SHOWS
		cat.process_mode = PROCESS_MODE_INHERIT if cat.visible else PROCESS_MODE_DISABLED
