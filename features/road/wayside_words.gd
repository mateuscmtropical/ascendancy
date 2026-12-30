class_name WaysideWords
extends RefCounted
## O que se lê e o que se ouve nos lugares da beira da estrada (WaysideRecipes): cada um do mesmo
## tipo com as suas palavras. Textos do Claude, o dono não escolheu nenhum.

const READ: Dictionary[StringName, Array] = {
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
	&"lamp_wall":
	[
		"ONE FOR EACH WHO WENT UP. TAKE YOURS BACK.\nEleven did, this year. Nobody counts the others."
	],
	&"cart_scale": ["Turnips, 41 stone. Turnips, 40 stone.\nTurnips and one brother-in-law, 52."],
	&"quintain": ["HIT IT AND DUCK.\nUnder it: Hit it. Under that: Duck, Tobin."],
	&"lost_millstone": ["MOVED HERE BY NOBODY.\nReward for whoever moves it on. Bring friends."],
	&"chain_harp":
	["Four notes, over and over, and a fifth\nonly when the wind comes down the Chain."],
	&"sky_ladder":
	["RUNGS: 212. SKY: STILL THERE.\nEvery tenth rung has a name on it. They paid for them."],
	&"sword_row": ["WE PUT THEM DOWN HERE.\nPick yours up if you ever find out what for."],
	&"boat_house": ["THE PATIENCE, of no harbour yet.\nKnock on the keel."],
	&"semaphore": ["Both arms up: enemy. Both down: supper.\nOne of each: Harl is asleep again."],
	&"boot_fence": ["LEFT ONES ONLY, PLEASE.\nThe mire has all the right ones."],
	&"bread_oven":
	["BROUGHT WOOD, BAKES FIRST.\nBrought gossip, bakes last. Brought both, sits down."],
	&"old_ram":
	[
		"ADVANCE ON THE THIRD HORN.\nTwo small lines are scratched after it. There is room for one more."
	],
}
## O que diz o primeiro da gente do lugar, a cada pergunta.
const SAID: Dictionary[StringName, Array] = {
	&"lamp_wall":
	[
		"I light the ones the wind puts out.\nThey were lit once. That should count.",
		"Leave one before you go up. It costs nothing\nand it gives me something to look after.",
		"That one? My son's. He is only late.",
	],
	&"cart_scale":
	[
		"By the stone, by the cart or by the argument.\nThe argument weighs most.",
		"He says the scale is crooked. The scale is leaning.\nIt is not the same thing.",
	],
	&"quintain":
	[
		"He hits it, and it hits him. That is the whole lesson.\nMost knights pay for it.",
		"The horse is wood because the last one learned faster\nthan the boy did.",
	],
	&"lost_millstone":
	[
		"It rolled a mile, turned at the bend and stopped.\nIt drives better than Osk does.",
		"We could push it. We have talked about pushing it.\nWe are on our second day of talking.",
	],
	&"chain_harp":
	[
		"I strung it with wire from a link. It took a winter.\nNow the Chain tells me when it moves.",
		"Shh. There. That was the third floor.",
	],
	&"sky_ladder":
	[
		"Forty rungs more, I think. I thought so last year too.",
		"Everybody asks how to beat the boss.\nNobody asks how high the ceiling is.",
	],
	&"boat_house":
	[
		"The lake was a field once, they say.\nThen why not the other way about?",
		"Dry inside. Which, for a boat, is all one asks.",
	],
	&"semaphore":
	[
		"I ask the next hill if all is well.\nThe next hill asks me. That is the job.",
		"Last week he sent: GOOSE. We are still working on it.",
	],
	&"boot_fence":
	[
		"I came for eels. I am going home with one boot.",
		"If you hear it suck its teeth, walk faster.",
	],
	&"bread_oven":
	[
		"Going out? Take the small one, it is only burnt on one side.",
		"Everyone from outside the wall bakes here.\nIf you want to know anything, bring dough.",
	],
	&"old_ram":
	[
		"I was told to wait for the third horn.\nThe man with the horn went home in the spring.",
		"Blackbirds, mostly. One year a fox.\nBest posting I ever had.",
	],
}
