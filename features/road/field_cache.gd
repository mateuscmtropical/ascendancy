class_name FieldCache
extends DungeonChest
## O que alguém escondeu, perdeu ou guarda no meio da lavoura (WaysidePlan.FINDS): o pote enterrado,
## os bolsos do espantalho, o arado preso num elo, o mel. É um baú sem tampa: dá uma vez só, lembra
## como os outros (HeroKeeper), diz uma frase e, onde há o que mexer, a peça sobe. Referência: os
## tesouros sem marca no mapa de The Witcher 3, em que a cena conta quem os deixou. O que cada um
## dá, os textos e os lugares são do Claude, o dono não escolheu.

const WORDS_SECONDS: float = 8.0
const DIG_SOUND: AudioStream = preload("res://art/audio/knight/knight_slam.tres")
## prompt; at: à direita e à frente; reach e high: do aviso; loot e coins: um por lugar do tipo, em
## roda; words: um por lugar. piece: a peça que se mexe, onde ela está (piece_at), quanto sobe
## (lift), para onde aponta (turn, graus) e quanto se inclina (tip).
const FOUND: Dictionary[StringName, Dictionary] = {
	&"bees":
	{
		"prompt": "Take some honey",
		"at": Vector2(0.0, 0.7),
		"reach": 1.7,
		"high": 1.5,
		"loot": [{&"honey": 3}],
		"coins": [0],
		"words":
		[
			"The comb comes away warm. Nobody minds.",
			"Three jars, and one bee on your thumb,\nreading the lines.",
			"It tastes of the whole field at once.",
			"Somebody painted a door on every hive,\nso each of them finds her own.",
		],
	},
	&"plough_left":
	{
		"prompt": "Pull the share free",
		"at": Vector2(-1.3, 0.55),
		"reach": 1.8,
		"high": 1.4,
		"loot": [{&"chain_iron": 2}],
		"coins": [0],
		"words":
		[
			"It struck a link no bigger than a cart wheel.\nThere are more down there.",
			"The share came up bright on one side.\nIt had been trying to cut the Chain.",
		],
		"piece": "plough",
		"piece_at": Vector3(-0.72, 0.0, 0.32),
		"turn": 114.0,
		"lift": Vector3(-0.75, 0.1, 0.45),
		"tip": -9.0,
	},
	&"rick_den":
	{
		"prompt": "Search the straw",
		"at": Vector2(0.2, 0.5),
		"reach": 1.7,
		"high": 1.3,
		"loot":
		[
			{&"health_potion": 1},
			{&"stamina_potion": 1, &"honey": 1},
			{&"health_potion": 1, &"chain_iron": 1},
			{&"stamina_potion": 2},
		],
		"coins": [30, 42, 55, 24],
		"words":
		[
			"A blanket, a crust, and a drawing of a door.\nSomebody small lives here on bad days.",
			"Under the straw, a list:\nbread, boots, the other sea.",
			"Two people have slept here.\nOnly one of them folded the blanket.",
			"Scratched on the lamp:\nCOUNT TO A HUNDRED, THEN COME AND LOOK.",
		],
	},
	&"coat_crow":
	{
		"prompt": "Search the pockets",
		"at": Vector2(0.0, 0.6),
		"reach": 1.8,
		"high": 2.75,
		"loot": [{&"stamina_potion": 1}],
		"coins": [36],
		"words": ['A note, folded small:\n"I owe Fenn one coat. Signed, the sergeant."'],
	},
	&"last_tree":
	{
		"prompt": "Dig",
		"at": Vector2(1.5, 1.1),
		"reach": 1.8,
		"high": 1.3,
		"loot": [{&"health_potion": 1}],
		"coins": [140],
		"words": ["Four names on the lid, and the year they meant\nto come back."],
		"piece": "savings",
		"piece_at": Vector3(1.5, -0.66, 1.1),
		"lift": Vector3(0.0, 0.7, 0.0),
		"tip": 0.0,
	},
	&"bridge_trestle":
	{
		"prompt": "Open the mess box",
		"at": Vector2(-5.4, -4.5),
		"reach": 1.9,
		"high": 1.3,
		"loot": [{&"health_potion": 1}],
		"coins": [48],
		"words": ["Four biscuits, a razor, and a map\nof where the sergeant sleeps."],
	},
	&"bridge_log":
	{
		"prompt": "Reach into the bark",
		"at": Vector2(-5.2, 3.4),
		"reach": 1.9,
		"high": 1.3,
		"loot": [{&"mana_crystal": 1}],
		"coins": [30],
		"words":
		["Waxed paper, tied with root.\nWhoever split the tree left something for the tree."],
	},
	&"bridge_hump":
	{
		"prompt": "Look in the basket",
		"at": Vector2(-3.9, 4.6),
		"reach": 1.9,
		"high": 1.3,
		"loot": [{&"stamina_potion": 1, &"honey": 1}],
		"coins": [0],
		"words":
		['Left to cool by the water, with a note:\n"One sip each. I have marked the glass."'],
	},
	&"bridge_oath":
	{
		"prompt": "Turn the stone head",
		"at": Vector2(3.3, -5.6),
		"reach": 1.9,
		"high": 1.3,
		"loot": [{&"chain_iron": 1}],
		"coins": [95],
		"words": ["It had been facing the water.\nUnder it, the last pay of four knights."],
	},
	&"bridge_ropes":
	{
		"prompt": "Search the wet bundle",
		"at": Vector2(5.4, -3.9),
		"reach": 1.9,
		"high": 1.3,
		"loot": [{&"health_potion": 1}],
		"coins": [72],
		"words": ["Somebody would not pay, and jumped.\nHis bundle could not swim either."],
	},
	&"sword_row":
	{
		"prompt": "Look behind the stone",
		"at": Vector2(0.0, -1.4),
		"reach": 1.8,
		"high": 1.3,
		"loot": [{&"chain_iron": 2}],
		"coins": [64],
		"words":
		["A box of oaths, all signed, all folded once.\nThe coins are what was left of their pay."],
	},
	&"boot_fence":
	{
		"prompt": "Shake the last boot",
		"at": Vector2(3.6, 0.7),
		"reach": 1.8,
		"high": 1.7,
		"loot": [{&"stamina_potion": 1}],
		"coins": [27],
		"words": ["A key, a frog and a little money.\nThe frog would like the boot back."],
	},
	&"old_ram":
	{
		"prompt": "Look in the nest",
		"at": Vector2(-0.6, 2.0),
		"reach": 1.8,
		"high": 2.3,
		"loot": [{&"health_potion": 1}],
		"coins": [38],
		"words": ["Two eggs, a brass button and a coin from each\nof the men who used to push."],
	},
}

var words: Label3D = Label3D.new()

var _found: Dictionary
var _piece: Node3D
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _words_left: float = 0.0


## turn: quantos do mesmo tipo vêm antes deste.
func _init(kind: StringName, turn: int) -> void:
	var given: Array = FOUND[kind]["loot"]
	var purses: Array = FOUND[kind]["coins"]
	var texts: Array = FOUND[kind]["words"]
	var middle: Vector2 = FOUND[kind]["at"]

	name = "Cache"
	_found = FOUND[kind]
	loot = Dictionary(given[turn % given.size()], TYPE_STRING_NAME, &"", null, TYPE_INT, &"", null)
	coins = purses[turn % purses.size()]
	position = Vector3(middle.x, 0.0, middle.y)
	collision_layer = 0
	switch = DungeonSwitch.make(_found["prompt"], _found["reach"], _found["high"])
	switch.used.connect(_open)
	add_child(switch)
	add_to_group(Destruction.RESTORABLE_GROUP)
	_write(texts[turn % texts.size()])

	if _found.has("piece"):
		_piece = BuiltPiece.raise(WaysideRecipes.OWN, _found["piece"])
		add_child(_piece)
		_show(0.0)

	_voice.stream = DIG_SOUND
	_voice.pitch_scale = 1.6
	_voice.volume_db = -12.0
	_voice.unit_size = 4.0
	_voice.bus = Destruction.SOUND_BUS
	add_child(_voice)
	set_process(false)


func _process(delta: float) -> void:
	_words_left -= delta

	if _words_left <= 0.0:
		words.visible = false
		set_process(false)


func recall(names: Array) -> void:
	super(names)

	if is_open():
		_show(1.0)


func restore() -> void:
	super()
	words.visible = false
	_show(0.0)


func _open() -> void:
	words.visible = true
	_words_left = WORDS_SECONDS
	set_process(true)

	if _piece != null:
		_voice.play()
		FallDust.burst(get_parent(), global_position, 0.7)

	super()


## Onde o baú vira a tampa, aqui a peça sobe; e desce outra vez se a bolsa não tinha lugar.
func _turn_lid(angle: float) -> void:
	var from: float = 0.0 if angle != 0.0 else 1.0

	(
		_motion
		. tween_method(_show, from, 1.0 - from, OPEN_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


## share: 0 como estava, 1 fora do lugar.
func _show(share: float) -> void:
	if _piece == null:
		return

	var rest: Vector3 = _found["piece_at"]
	var lift: Vector3 = _found["lift"]

	_piece.position = rest - position * Vector3(1.0, 0.0, 1.0) + lift * share
	_piece.rotation_degrees = Vector3(
		float(_found["tip"]) * share, float(_found.get("turn", 0.0)), 0.0
	)


func _write(text: String) -> void:
	words.text = text
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 46
	words.outline_size = 12
	words.pixel_size = CarvedStone.PIXEL
	words.modulate = CarvedStone.COLOR
	words.position.y = float(_found["high"]) + 0.55
	words.visible = false
	add_child(words)
