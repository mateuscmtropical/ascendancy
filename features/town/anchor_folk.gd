class_name AnchorFolk
extends WestfoldFolk
## A gente de Anchorfoot: os ferreiros que batem a corrente velha, quem conversa na praça olhando a
## argola e quem sobe a rua. Recolhe à noite como a de Westfold. Lugares em metros à direita e à
## frente do portão da muralha: números do Claude.

const AT_WORK: Array[Dictionary] = [
	{
		"body": MAN,
		"at": Vector2(-17.3, 41.2),
		"to": Vector2(-18.6, 41.0),
		"idle": &"ual2/TreeChopping"
	},
	{
		"body": MAN,
		"at": Vector2(-16.2, 38.6),
		"to": Vector2(-18.2, 39.0),
		"idle": &"ual2/TreeChopping",
		"size": 1.04,
	},
	{"body": MAN, "at": Vector2(8.6, 19.4), "to": Vector2(10.4, 20.6), "turn": 0},
	{"body": WOMAN, "at": Vector2(10.4, 20.6), "to": Vector2(8.6, 19.4), "turn": 1},
	{
		"body": WOMAN,
		"at": Vector2(-12.0, 60.6),
		"to": Vector2(0.0, 30.0),
		"idle": &"ual2/Idle_FoldArms"
	},
	{
		"body": WOMAN,
		"at": Vector2(12.4, 100.0),
		"to": Vector2(0.0, 60.0),
		"idle": &"ual1/Idle",
	},
	{
		"body": MAN,
		"at": Vector2(-13.0, 121.0),
		"to": Vector2(-6.0, 126.0),
		"idle": &"ual2/Walk_Carry",
	},
	# Quem vende nas bancas da praça e da feira de baixo, e quem compra.
	{
		"body": WOMAN,
		"at": Vector2(-11.4, 23.6),
		"to": Vector2(-8.0, 23.6),
		"idle": &"ual2/Idle_FoldArms"
	},
	{"body": MAN, "at": Vector2(12.8, 25.4), "to": Vector2(10.0, 25.4), "idle": &"ual1/Idle"},
	{"body": MAN, "at": Vector2(-17.5, 112.5), "to": Vector2(-15.0, 112.5), "turn": 0},
	{"body": WOMAN, "at": Vector2(-15.2, 112.4), "to": Vector2(-17.5, 112.5), "turn": 1},
	{
		"body": WOMAN,
		"at": Vector2(-17.5, 107.5),
		"to": Vector2(-15.0, 107.5),
		"idle": &"ual2/Idle_FoldArms"
	},
]
const ROUNDS: Array[Array] = [
	[Vector2(3.0, 24.0), Vector2(-9.0, 17.0), Vector2(-26.0, 16.0), Vector2(-34.0, 22.0)],
	[Vector2(3.5, 58.0), Vector2(3.5, 84.0), Vector2(0.0, 104.0), Vector2(-5.0, 136.0)],
	[Vector2(24.0, 22.0), Vector2(20.0, 30.0), Vector2(12.0, 40.0), Vector2(12.0, 64.0)],
]


func _init(place: Node3D, day_night: DayNightCycle, who: Node3D) -> void:
	super(place, day_night, who)
	local_manner = &"anchor"
	standing = AT_WORK
	walks = ROUNDS
