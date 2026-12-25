class_name WaysideRecipes
extends RefCounted
## O que cada lugar da beira da estrada (WaysidePlan) tem: peças, gente, palavras e achados. Metros
## à direita e à frente do meio dele, com a frente para a estrada. Referências: as cenas pequenas
## da estrada em The Witcher 3 e Ghost of Tsushima (alguém fazendo alguma coisa, sem marca no
## mapa), os menires de Zelda Breath of the Wild, o colosso inacabado de Naxos. Falas, números e
## nomes do Claude.

const OWN: String = "res://art/wayside/%s.gltf"
const WESTFOLD: String = "res://art/westfold/%s.gltf"
const HAVEN: String = "res://art/glasshaven/%s.gltf"
const ROAD: String = "res://art/road/%s.gltf"
const WILDS: String = "res://art/wilds/%s.gltf"
const PROPS: String = "res://art/props/%s.gltf"
const MAN: PackedScene = WestfoldFolk.MAN
const WOMAN: PackedScene = WestfoldFolk.WOMAN
const SIT: StringName = &"ual1/Sitting_Idle"
const SIT_AND_TALK: StringName = &"ual1/Sitting_Talking"
const KNEEL: StringName = &"ual1/Fixing_Kneeling"
const CHOP: StringName = &"ual2/TreeChopping"
const REAP: StringName = &"ual2/Farm_Harvest"
const PLANT: StringName = &"ual2/Farm_PlantSeed"
const ARMS: StringName = &"ual2/Idle_FoldArms"
const RAISED: StringName = &"ual1/Idle_Torch"
const LOOK: StringName = &"ual1/Idle"

## Vistos de longe: a silhueta que chama da estrada.
const LANDMARKS: Array[StringName] = [
	&"link", &"ribs", &"ring", &"cairn", &"tower", &"giant", &"tree"
]
## Os que têm gente também de noite.
const AWAKE_AT_NIGHT: Array[StringName] = [&"camp", &"shelter"]
## Peça: [pasta, nome, direita, frente, giro em graus].
const PIECES: Dictionary[StringName, Array] = {
	&"link": [[OWN, "link", 0.0, 0.0, 0.0]],
	&"ribs": [[OWN, "ribs", 1.6, 0.0, 0.0], [ROAD, "bundle", 3.4, 4.3, 40.0]],
	&"ring": [[OWN, "ring", 0.0, 0.0, 0.0]],
	&"cairn": [[OWN, "cairn", 0.0, 0.0, 20.0]],
	&"tower": [[OWN, "tower", 0.0, 0.0, 0.0]],
	&"charcoal": [[OWN, "charcoal", 0.0, 0.0, 0.0]],
	&"hut":
	[
		[OWN, "hut", -4.4, 0.6, 6.0],
		[OWN, "hurdle", 1.0, 2.2, 0.0],
		[OWN, "hurdle", 3.0, 2.2, 0.0],
		[OWN, "hurdle", 5.0, 2.2, 0.0],
		[OWN, "hurdle", 1.0, -3.8, 0.0],
		[OWN, "hurdle", 3.0, -3.8, 0.0],
		[OWN, "hurdle", 5.0, -3.8, 0.0],
		[OWN, "hurdle", 0.0, 1.2, 90.0],
		[OWN, "hurdle", 0.0, -0.8, 90.0],
		[OWN, "hurdle", 0.0, -2.8, 90.0],
		[OWN, "hurdle", 6.0, 1.2, 90.0],
		[OWN, "hurdle", 6.0, -0.8, 90.0],
		[OWN, "hurdle", 6.0, -2.8, 90.0],
	],
	&"shelter": [[OWN, "shelter", -0.6, 0.0, 0.0]],
	&"easel": [[OWN, "easel", 0.0, -0.4, 180.0], [ROAD, "backpack", -1.5, 0.3, 150.0]],
	&"graves": [[OWN, "graves", 0.0, 0.0, 0.0]],
	&"giant": [[OWN, "giant", 0.0, 0.0, 0.0]],
	&"tree": [[OWN, "tree", 0.0, -0.6, 0.0], [ROAD, "log_seat", 3.0, 3.2, 150.0]],
	&"orchard":
	[
		[WILDS, "apple_tree", -4.6, 1.2, 0.0],
		[WILDS, "apple_tree", 0.4, -0.6, 130.0],
		[WILDS, "apple_tree", 5.2, 1.0, 250.0],
		[WILDS, "apple_tree", -2.4, -5.0, 60.0],
		[WILDS, "apple_tree", 3.2, -5.2, 200.0],
		[OWN, "ladder", 1.7, 1.2, 200.0],
		[PROPS, "FarmCrate_Apple", -1.8, 2.8, 15.0],
		[PROPS, "FarmCrate_Apple", -0.9, 3.0, 80.0],
		[PROPS, "Barrel_Apples", 3.4, 3.4, 0.0],
	],
	&"camp":
	[
		[ROAD, "cook_fire", 0.0, 0.0, 0.0],
		[ROAD, "log_seat", 0.0, -1.75, 0.0],
		[ROAD, "log_seat", 1.75, 0.0, 270.0],
		[ROAD, "log_seat", -1.75, 0.0, 90.0],
		[ROAD, "lean_to", 0.4, -3.6, 0.0],
		[ROAD, "bedroll", -2.6, -2.4, 40.0],
	],
	&"sawyers":
	[
		[HAVEN, "yard_saw", -1.6, 0.4, 0.0],
		[HAVEN, "yard_staves", 3.2, -1.6, 20.0],
		[HAVEN, "wall_logs", 0.4, -3.6, 0.0],
		[ROAD, "log_seat", 3.4, 2.2, 200.0],
	],
	&"hives":
	[
		[HAVEN, "yard_skeps", -1.8, -0.8, 0.0],
		[HAVEN, "yard_skeps", 2.0, -1.4, -14.0],
		[HAVEN, "wall_herbs", 3.6, 1.6, 200.0],
	],
	&"stall": [[ROAD, "wagon", 0.0, -1.6, 90.0], [ROAD, "wagon_shop", 0.0, 1.5, 0.0]],
	&"farm":
	[
		[WESTFOLD, "cottage", -8.0, 0.0, 9.0],
		[WESTFOLD, "barn", 9.0, 1.0, -13.0],
		[WESTFOLD, "granary", -2.4, -11.4, 0.0],
		[OWN, "rick", -11.0, -12.0, 30.0],
		[WESTFOLD, "cart", 1.4, 4.4, 28.0],
		[WESTFOLD, "basket", -4.2, 3.2, 0.0],
		[WESTFOLD, "basket", -3.4, 3.7, 70.0],
		[WESTFOLD, "lamp", -1.6, 7.6, 0.0],
		[WILDS, "apple_tree", -14.6, 4.6, 40.0],
		[HAVEN, "wall_logs", 4.6, -13.4, 0.0],
	],
	&"grange":
	[
		[WESTFOLD, "barn", -10.0, 0.0, 12.0],
		[WESTFOLD, "cottage", 8.6, -1.0, -10.0],
		[WESTFOLD, "granary", 1.0, -9.0, 0.0],
		[WESTFOLD, "granary", 7.6, -13.2, 90.0],
		[OWN, "rick", -1.6, -14.6, 10.0],
		[WESTFOLD, "threshing_floor", 0.4, 5.6, 0.0],
		[WESTFOLD, "cart", -7.4, 6.4, 160.0],
		[WESTFOLD, "basket", 3.8, 3.2, 20.0],
		[WESTFOLD, "lamp", 6.2, 8.2, 0.0],
		[WILDS, "apple_tree", 15.2, 4.4, 130.0],
		[WILDS, "apple_tree", 14.6, -9.6, 220.0],
	],
	&"farm_left":
	[
		[WESTFOLD, "cottage", -4.0, 0.0, -7.0],
		[OWN, "rick", 7.4, -6.4, 0.0],
		[WESTFOLD, "cart", 5.0, 3.4, 105.0],
		[WESTFOLD, "basket", 2.4, 3.0, 50.0],
		[OWN, "hurdle", -9.4, 5.4, 20.0],
		[OWN, "hurdle", 0.6, 7.6, -8.0],
		[WILDS, "apple_tree", 9.0, 6.4, 40.0],
	],
	&"reapers":
	[
		[OWN, "rick", -2.6, -2.4, 0.0],
		[WESTFOLD, "cart", 2.2, -0.6, 15.0],
		[WESTFOLD, "basket", 0.2, 2.2, 0.0],
	],
	&"bees":
	[
		[OWN, "beehouse", 0.0, -1.6, 0.0],
		[OWN, "skep_bench", -5.4, 0.6, 38.0],
		[OWN, "skep_bench", 5.4, 0.4, -36.0],
		[WESTFOLD, "basket", -2.6, 1.4, 25.0],
	],
	&"plough_left": [[OWN, "field_link", 0.0, 0.0, 114.0]],
	&"rick_den": [[OWN, "hollow_rick", 0.0, 0.0, 0.0]],
	&"rain_stone": [[OWN, "rain_stone", 0.0, 0.0, 0.0]],
	&"kite_crow": [[OWN, "kite_crow", 0.0, 0.0, 0.0]],
	&"coat_crow": [[OWN, "coat_crow", 0.0, 0.0, 0.0]],
	&"cow_stone": [[OWN, "cow_stone", 0.0, 0.4, 0.0]],
	&"helm_post": [[OWN, "helm_post", 0.0, 0.0, 0.0]],
	&"last_tree": [[WILDS, "apple_tree", -0.8, -0.8, 70.0], [OWN, "dug_earth", 1.5, 1.1, 0.0]],
	&"bridge_trestle":
	[[OWN, "bridge_trestle", 0.0, 0.0, 0.0], [OWN, "soldier_box", -5.4, -4.5, 100.0]],
	&"bridge_log": [[OWN, "bridge_log", 0.0, 0.0, 0.0]],
	&"bridge_hump": [[OWN, "bridge_hump", 0.0, 0.0, 0.0], [WESTFOLD, "basket", -3.9, 4.6, 30.0]],
	&"bridge_oath": [[OWN, "bridge_oath", 0.0, 0.0, 0.0], [OWN, "stone_head", 3.3, -5.6, 200.0]],
	&"bridge_ropes": [[OWN, "bridge_ropes", 0.0, 0.0, 0.0], [ROAD, "bundle", 5.4, -3.9, 70.0]],
}
## Caixa dos objetos que não trazem a sua: tamanho.
const SOLIDS: Dictionary[String, Vector3] = {
	"log_seat": Vector3(1.7, 0.45, 0.42),
	"lean_to": Vector3(2.0, 1.2, 0.8),
	"wagon": Vector3(1.7, 2.0, 3.4),
	"wagon_shop": Vector3(2.4, 1.0, 0.8),
	"FarmCrate_Apple": Vector3(0.7, 0.5, 0.5),
	"Barrel_Apples": Vector3(0.7, 0.9, 0.7),
	"apple_tree": Vector3(0.45, 3.0, 0.45),
}
## Quem está ali (WestfoldFolk.standing).
const PEOPLE: Dictionary[StringName, Array] = {
	&"link": [{"body": WOMAN, "at": Vector2(0.4, 3.0), "to": Vector2(0.1, 0.0), "idle": KNEEL}],
	&"ribs":
	[
		{"body": MAN, "at": Vector2(2.6, 4.2), "to": Vector2(1.0, 0.0), "idle": ARMS},
		{"body": MAN, "at": Vector2(-1.6, 0.4), "to": Vector2(6.0, 0.0), "size": 0.8},
	],
	&"cairn": [{"body": MAN, "at": Vector2(1.7, 1.5), "to": Vector2(0.0, 0.0), "idle": ARMS}],
	&"charcoal":
	[
		{"body": MAN, "at": Vector2(4.7, 1.9), "to": Vector2(5.0, 0.6), "idle": CHOP},
		{"body": WOMAN, "at": Vector2(-2.4, 2.5), "to": Vector2(0.0, 0.4), "idle": ARMS},
	],
	&"hut":
	[
		{"body": MAN, "at": Vector2(-0.8, 3.0), "to": Vector2(3.0, 0.0), "idle": ARMS},
		{"body": WOMAN, "at": Vector2(-5.6, 3.0), "to": Vector2(-5.0, 4.0), "idle": PLANT},
	],
	&"easel":
	[{"body": WOMAN, "at": Vector2(0.15, 0.75), "to": Vector2(0.0, -0.4), "idle": RAISED}],
	&"graves": [{"body": WOMAN, "at": Vector2(0.6, 1.35), "to": Vector2(1.6, 1.3), "idle": KNEEL}],
	&"giant":
	[
		{"body": MAN, "at": Vector2(2.6, 2.1), "to": Vector2(2.8, 0.0), "idle": CHOP},
		{"body": MAN, "at": Vector2(-0.4, 4.4), "to": Vector2(0.0, 0.0), "idle": ARMS},
	],
	&"orchard":
	[
		{"body": WOMAN, "at": Vector2(1.9, 2.3), "to": Vector2(1.4, 0.0), "idle": RAISED},
		{"body": MAN, "at": Vector2(-3.4, 2.7), "to": Vector2(-4.4, 1.4), "idle": REAP},
	],
	&"sawyers":
	[
		{"body": MAN, "at": Vector2(2.5, 0.0), "to": Vector2(3.2, -1.4), "idle": CHOP},
		{"body": MAN, "at": Vector2(3.05, 2.9), "to": Vector2(1.0, 6.0), "idle": SIT},
	],
	&"hives": [{"body": WOMAN, "at": Vector2(-1.6, 0.9), "to": Vector2(-1.8, -0.8), "idle": REAP}],
	&"shelter": [{"body": MAN, "at": Vector2(-1.5, -0.28), "to": Vector2(-1.5, 4.0), "idle": SIT}],
	&"camp":
	[
		{"body": MAN, "at": Vector2(0.0, -1.4), "to": Vector2.ZERO, "idle": SIT_AND_TALK},
		{"body": WOMAN, "at": Vector2(1.4, 0.0), "to": Vector2.ZERO, "idle": SIT},
	],
	&"tree": [],
	&"ring": [],
	&"tower": [],
	&"stall": [],
	&"farm":
	[
		{"body": WOMAN, "at": Vector2(-3.8, 4.4), "to": Vector2(-3.8, 3.2), "idle": REAP},
		{"body": MAN, "at": Vector2(4.8, 6.2), "to": Vector2(2.4, 4.6), "idle": ARMS},
		{"body": MAN, "at": Vector2(-7.6, 7.4), "to": Vector2(-9.0, 9.0), "idle": PLANT},
	],
	&"grange":
	[
		{"body": MAN, "at": Vector2(0.4, 3.4), "to": Vector2(0.4, 5.6), "idle": CHOP},
		{"body": WOMAN, "at": Vector2(2.6, 6.0), "to": Vector2(0.4, 5.6), "idle": REAP},
		{"body": WOMAN, "at": Vector2(9.8, 3.2), "to": Vector2(6.0, 9.0), "idle": ARMS},
		{"body": MAN, "at": Vector2(-3.6, 7.4), "to": Vector2(-6.4, 6.6), "turn": 0},
	],
	&"farm_left": [],
	&"reapers":
	[
		{"body": MAN, "at": Vector2(-1.4, 4.2), "to": Vector2(-3.4, 6.4), "idle": REAP},
		{"body": WOMAN, "at": Vector2(1.6, 4.8), "to": Vector2(0.6, 7.4), "idle": REAP},
		{"body": MAN, "at": Vector2(4.4, 3.2), "to": Vector2(6.6, 5.0), "idle": REAP},
	],
	&"bees": [{"body": WOMAN, "at": Vector2(-2.7, 2.3), "to": Vector2(-5.0, 0.8), "idle": REAP}],
	&"plough_left": [],
	&"rick_den": [],
	&"rain_stone": [],
	&"kite_crow": [],
	&"coat_crow": [],
	&"cow_stone": [],
	&"helm_post": [],
	&"last_tree": [],
	&"bridge_trestle": [],
	&"bridge_log": [],
	&"bridge_hump":
	[
		{"body": WOMAN, "at": Vector2(-0.45, 1.8), "to": Vector2(0.5, 1.8), "idle": ARMS},
		{"body": MAN, "at": Vector2(0.65, 1.8), "to": Vector2(-0.45, 1.8)},
	],
	&"bridge_oath":
	[
		{"body": MAN, "at": Vector2(5.5, 1.2), "to": Vector2(4.4, 1.2), "idle": KNEEL},
		{
			"body": MAN,
			"at": Vector2(6.9, -1.7),
			"to": Vector2(5.4, 0.8),
			"idle": ARMS,
			"size": 0.85
		},
	],
	&"bridge_ropes": [],
}
## [o que se lê ali, à direita, à frente, altura das palavras, alcance]
const READ_AT: Dictionary[StringName, Array] = {
	&"link": ["Read the ribbons", 0.0, 2.3, 2.0, 2.4],
	&"ribs": ["Read his notes", 3.4, 4.3, 2.0, 1.9],
	&"ring": ["Read the slab", 0.0, 0.2, 2.0, 2.4],
	&"cairn": ["Read the pennants", 0.0, 0.6, 2.6, 2.6],
	&"tower": ["Read the wall", 0.7, 3.4, 2.4, 1.8],
	&"easel": ["Look at the canvas", 0.0, 0.2, 2.5, 2.2],
	&"graves": ["Read the stone", 1.6, 0.6, 1.8, 2.0],
	&"giant": ["Read the chalk", 1.0, 1.9, 2.6, 2.4],
	&"tree": ["Knock", 0.0, 2.1, 2.7, 2.0],
	&"farm_left": ["Read the door", -3.8, 1.2, 2.5, 2.2],
	&"rain_stone": ["Read the lines", 0.0, 0.9, 2.5, 2.2],
	&"kite_crow": ["Read the kite", 0.0, 0.5, 2.9, 2.2],
	&"cow_stone": ["Read the stone", 0.0, 0.9, 1.9, 2.2],
	&"helm_post": ["Read the blade", 0.0, 0.7, 2.1, 2.2],
	&"bridge_trestle": ["Read the beam", -6.8, 1.6, 2.6, 2.0],
	&"bridge_log": ["Count the rings", -6.4, 0.0, 2.3, 2.0],
	&"bridge_hump": ["Read the ribbons", 0.0, -1.8, 2.4, 1.9],
	&"bridge_oath": ["Read the plinth", -7.0, 1.7, 2.3, 2.0],
	&"bridge_ropes": ["Read the board", -7.0, 0.0, 2.3, 2.0],
}
## Cada lugar do mesmo tipo com as suas palavras.
const WORDS: Dictionary[StringName, Array] = {
	&"link":
	[
		"For Ansa, who went up the chain to see.",
		"It fell in my grandmother's time.\nShe said the sky was quieter after.",
		"Forty ribbons, one for each who carried it here.\nIt had not moved. They had.",
		"Do not strike it after dark.\nShe answers.",
		"I tied this for luck and found a coin.\nI tied the coin too.",
		"One less link. Still holding.",
		"My father heard it land from nine miles off.\nHe thought it was his name.",
		"Put your ear to it.\nNo, the other side.",
	],
	&"ribs":
	[
		"Eight ribs to a side. The Old Barrow has eight.\nI have not told the people who ride her.",
		"Not a dragon. It ate grass.\nSo did the last three, and nobody believed me.",
		"It lay down facing the lake.\nThey all lie down facing the lake.",
		"There is moss on the inside of the ribs.\nThings lived in her while she walked.",
	],
	&"ring":
	[
		"Seven came to count the links.\nSix counted the same.",
		"Stand here on a clear night.\nNow you are the eighth stone.",
		"The lintel is newer. Someone wanted a door.\nA door to what?",
		"The sign that glows least was cut last.\nHe was in a hurry.",
		"Leave no bread here. It is gone by morning,\nand there are no birds.",
		"Two of them lean toward each other.\nWe let them.",
	],
	&"cairn":
	[
		"One stone each. No more, says the rule.\nSomebody's child did not read the rule.",
		"From here you can see the way you came.\nIt looks shorter, does it not?",
		"Red for the ones who went.\nWhite for the ones who came back.",
		"Wind from the wall today. Take a coat.",
		"The top stone falls every spring.\nEvery spring somebody climbs.",
		"If you are lost, wait. The road is not.",
		"Left at the two pines. There is one pine now.",
		"We were eleven. This is the eleventh stone.",
		"Good boots, bad knees, fine view.",
		"Put here by a man with no sense of direction.\nIt has helped many.",
		"Blue is for the ones we are still waiting for.",
		"Say the name of somebody at home. Then walk.",
		"No wolves this side of the stones.\nThe wolves cannot read.",
	],
	&"tower":
	[
		"First watch: nothing.\nSecond watch: nothing.\nThird watch: they were already inside.",
		"Tamsin was here.\nSo was the sergeant. Run.",
		"We lit the fire. Nobody lit theirs.",
		"Count the steps in the dark.\nThere are twenty-nine. There were thirty.",
		"Relief comes on the ninth.\nWhich month, Harl? WHICH MONTH?",
		"Left something upstairs for whoever holds it next.",
		"The door faces the wrong way.\nWe all said so. The mason did not hear it twice.",
		"Forty nights and not one goblin.\nThen the forty-first.",
		"If you can read this you are standing in the soup.",
	],
	&"easel":
	[
		"It is the chain, but she painted a bird on it.\nThere is no bird up there. Is there?",
		"The road in the picture has somebody on it.\nHe stands where you are standing.",
		"Seven skies scraped off, one on top of the other.",
		'In the corner, small: "Not for sale. Ask twice."',
		"She has painted the hills an hour later than they are.",
		'She has left a white gap where the wall should be.\n"It would not hold still," she says.',
	],
	&"graves":
	[
		"BRAM\nHe said the bridge would hold.",
		"ODA AND HER GOOSE\nIn that order.",
		"A TRAVELLER\nWe did not know your name. We know your coat.",
		"PELL, DROVER\nThe cows came home without him.",
		"MIRREN\nNot lost. We know exactly where she is.",
		"HERE LIES NOBODY YET\nPaid for in advance.",
		"JORY, WHO WAS RIGHT\nabout the mushrooms being the other kind.",
		"TWO BROTHERS\nThe wall between them is their own request.",
	],
	&"giant":
	[
		"PAID to the belt. Owed from there down.",
		"The king wants him standing by harvest.\nWhich king? They have stopped writing.",
	],
	&"tree":
	[
		'"Nobody lives here. It is a tree."',
		'"If you are the rain, come in.\nIf you are not, wipe your feet."',
		'"I moved out of town for the quiet.\nThat is four of you today."',
		'"Knock twice for no.\nKnock once for no."',
	],
	&"farm_left":
	[
		"Gone to my sister in Eastwater. Took the hens.\nThe wheat can look after itself.",
		"To the gentlemen from the post:\nthere is nothing left to tax. We checked too.",
		(
			"Back by harvest. The apple tree is minding the money.\n"
			+ "(Four marks are scratched under it, one for each.)"
		),
	],
	&"rain_stone":
	[
		"One line for the rain of each year.\nThe lines go down. The last one is under the trough.",
	],
	&"kite_crow":
	[
		'On the tail, in a child\'s hand:\n"IF FOUND, IT WAS GOING TO THE CHAIN."',
	],
	&"cow_stone": ["HERE LIES DUCHESS THE FIRST\nBest of us. She could open gates."],
	&"helm_post":
	[
		"We held the gate until the bread ran out.\nThen we held it hungry.",
	],
	&"bridge_trestle":
	["BUILT BETWEEN SUNSET AND BREAKFAST\nby the Third, who had been promised breakfast."],
	&"bridge_log":
	["Somebody has counted the rings as far as six hundred,\nand then cut the word LUNCH."],
	&"bridge_hump":
	["Ask on the top, says the rule.\nIf the answer is no, there are two ways down."],
	&"bridge_oath":
	["WE SWORE TO HOLD THIS BRIDGE.\nUnder it, in another hand: You did not say how long."],
	&"bridge_ropes": ["PAY AT THE FORT.\nOr pay the river, it takes everything."],
}
## O baú de alguns: à direita, à frente, altura (acima do chão do meio), giro.
const CHEST_AT: Dictionary[StringName, Array] = {
	&"tower": [1.55, -0.6, 6.32, 250.0],
	&"ribs": [9.4, -0.3, 0.0, -90.0],
	&"tree": [-3.0, -2.6, 0.0, 215.0],
	&"farm_left": [-11.4, -4.6, 0.0, 250.0],
}
const LOOT: Array[Dictionary] = [
	{&"health_potion": 1, &"chain_iron": 1},
	{&"stamina_potion": 2},
	{&"mana_crystal": 1, &"health_potion": 1},
]
const COINS: Array[int] = [45, 70, 55]
## Para onde os braços do abrigo podem apontar.
const NAMED: Dictionary[String, Vector2] = {
	"The village": Vector2(0.0, 0.0),
	"Glasshaven": Vector2(3650.0, -3650.0),
	"Spirewick": Vector2(-3810.0, -4000.0),
	"Westfold": Vector2(-2510.0, 1640.0),
	"Eastwater": Vector2(3170.0, 2390.0),
	"Anchorfoot": Vector2(3760.0, 4080.0),
	"The Drowned Link": Vector2(170.0, 4090.0),
	"Holdfast": Vector2(-720.0, -2262.0),
	"North Post": Vector2(1920.0, -4130.0),
	"Middle Post": Vector2(1860.0, -1785.0),
	"East Post": Vector2(4280.0, -1840.0),
}
const SHOWN_NAMES: int = 3


## O que se lê nos braços de um abrigo em at: os três lugares mais perto, com a distância.
static func arms_at(at: Vector2) -> String:
	var names: Array = NAMED.keys()
	var lines: PackedStringArray = PackedStringArray()

	names.sort_custom(
		func(one: String, other: String) -> bool:
			return at.distance_to(NAMED[one]) < at.distance_to(NAMED[other])
	)

	for index in SHOWN_NAMES:
		var there: Vector2 = NAMED[names[index]]

		lines.append(
			"%s  %.1f km %s" % [names[index], at.distance_to(there) / 1000.0, heading(there - at)]
		)

	return "\n".join(lines)


static func heading(way: Vector2) -> String:
	const WINDS: Array[String] = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]

	return WINDS[posmod(roundi(way.angle() / (PI / 4.0)), WINDS.size())]
