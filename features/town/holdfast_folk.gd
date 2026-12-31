class_name HoldfastFolk
extends WestfoldFolk
## A gente de Holdfast: quem ferve as folhas caídas e estende o pano azul, quem vende debaixo das
## velas velhas, quem escuta o ferro no oco da árvore, quem pesca no píer e quem vigia do alto do
## elo. Lugares em metros a partir do pé da árvore (x a leste, z ao sul); "up" é a altura de quem
## está nas escadas. Números do Claude.

const AT_WORK: Array[Dictionary] = [
	# O pátio da tinta.
	{
		"body": WOMAN,
		"at": Vector2(42.6, 45.0),
		"to": Vector2(43.9, 47.2),
		"idle": &"ual2/Farm_Harvest"
	},
	{"body": MAN, "at": Vector2(47.0, 41.8), "to": Vector2(47.8, 43.6), "idle": &"ual2/Idle_Rail"},
	{
		"body": WOMAN,
		"at": Vector2(49.6, 50.6),
		"to": Vector2(51.6, 53.4),
		"idle": &"ual1/Interact",
	},
	# O oco: uma ajoelhada, um de pé, com a mão no ferro.
	{
		"body": WOMAN,
		"at": Vector2(-1.2, -8.6),
		"to": Vector2(0.0, -5.0),
		"idle": &"ual1/Fixing_Kneeling"
	},
	{"body": MAN, "at": Vector2(2.9, -12.4), "to": Vector2(0.0, -6.0), "idle": &"ual1/Idle"},
	# A praça.
	{"body": MAN, "at": Vector2(-3.4, -50.0), "to": Vector2(-1.6, -48.8), "turn": 0},
	{"body": WOMAN, "at": Vector2(-1.6, -48.8), "to": Vector2(-3.4, -50.0), "turn": 1},
	{"body": WOMAN, "at": Vector2(7.6, -57.0), "to": Vector2(9.6, -59.4), "idle": &"ual1/Idle"},
	{
		"body": MAN,
		"at": Vector2(4.6, -46.6),
		"to": Vector2(0.0, -30.0),
		"idle": &"ual2/Idle_FoldArms"
	},
	# Varanda da primeira escada, e o vigia no alto do elo.
	{"body": WOMAN, "land": 0, "to": Vector2(0.0, -90.0), "idle": &"ual2/Idle_Rail"},
	{
		"body": MAN,
		"look": Vector2(2.6, -1.9),
		"to": Vector2(90.0, -90.0),
		"idle": &"ual2/Idle_Rail"
	},
	# O píer.
	{
		"body": MAN,
		"at": Vector2(136.4, -83.0),
		"to": Vector2(150.0, -83.0),
		"deck": true,
		"idle": &"ual2/Idle_FoldArms"
	},
	{
		"body": WOMAN,
		"at": Vector2(128.0, -79.2),
		"to": Vector2(120.0, -79.8),
		"deck": true,
		"idle": &"ual2/Walk_Carry"
	},
]
const ROUNDS: Array[Array] = [
	[
		Vector2(3.0, -50.0),
		Vector2(34.0, -46.0),
		Vector2(54.0, -22.0),
		Vector2(62.0, 6.0),
		Vector2(51.0, 17.0),
	],
	[
		Vector2(-4.0, -55.0),
		Vector2(-36.0, -50.0),
		Vector2(-54.0, -20.0),
		Vector2(-57.0, 12.0),
		Vector2(-44.0, 40.0),
		Vector2(-14.0, 56.0),
	],
	[Vector2(2.0, -62.0), Vector2(2.0, -80.0), Vector2(-14.0, -96.0), Vector2(-38.0, -110.0)],
	[Vector2(0.8, -44.0), Vector2(0.4, -30.0), Vector2(-0.6, -14.0)],
	[Vector2(36.0, 50.0), Vector2(22.0, 54.0), Vector2(-14.0, 56.0)],
	[Vector2(40.0, -42.0), Vector2(62.0, -56.0), Vector2(74.0, -76.0), Vector2(92.0, -84.0)],
]

const PIER: Vector3 = Vector3(130.0, -32.0, -80.0)

var _marks: Dictionary


## marks: as varandas e o mirante da escada, no espaço do lugar.
func _init(place: Node3D, marks: Dictionary, day_night: DayNightCycle, who: Node3D) -> void:
	super(place, day_night, who)
	local_manner = &"holdfast"
	_marks = marks
	standing = AT_WORK
	walks = ROUNDS


## O povoado vai do tronco ao píer: conta o mais perto dos dois.
func _away_from(_place: WildsPlace) -> float:
	var here: Vector3 = listener.global_position
	var pier: Vector3 = _farm.to_global(PIER)
	var away: float = minf(here.distance_to(_farm.global_position), here.distance_to(pier))
	var is_night: bool = _day_night != null and _day_night.lamp_amount() > DUSK

	return INF if is_night and away > IN_SIGHT else away


func _stand(crew: Node3D, index: int) -> void:
	var person: Dictionary = standing[index]
	var high: float = NAN
	var at: Vector2 = person.get("at", Vector2.ZERO)

	if person.has("land"):
		var deck: Array = _marks["landings"][person["land"]]

		at = Vector2(deck[0], deck[2])
		high = deck[1]
	elif person.has("look"):
		var deck: Array = _marks["lookout"][0]

		at = Vector2(deck[0], deck[2]) + (person["look"] as Vector2)
		high = deck[1]
	elif person.has("deck"):
		high = Holdfast.DECK_LEVEL

	if not is_nan(high):
		person = person.duplicate()
		person["at"] = at

	_stand_as(crew, index, person)

	if not is_nan(high):
		(crew.get_child(-1) as Node3D).position.y = high + 0.05
