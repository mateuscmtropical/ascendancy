class_name FarmWords
extends RefCounted
## O que dizem os da roça (FarmBelts): um por terreiro fala, e cada terreiro de um lugar diz o seu.
## Tudo o que contam é verdade no andar, e várias frases apontam o que há para
## achar e para que lado.
## Sem voz gravada. Referência: a gente do campo de The Witcher 3, que reclama da vida e no meio
## entrega o caminho. Textos do Claude, o dono não escolheu.

const PROMPT: String = "Talk"
const REACH: float = 2.4
const HIGH: float = 2.35
## Lugar (FarmBelts.Belt.name) -> as falas de cada terreiro, na ordem deles.
const SAID: Dictionary[String, Array] = {
	"Westfold":
	[
		[
			"You can grind flour inside a broken link.\nMy grandfather said so and they laughed. Look east.",
			"If a scarecrow is not where you left it,\ndo not go and ask it why.",
		],
		[
			"Four sacks of ten go to the mill.\nThe miller says three. The miller cannot count.",
			"My brother's plough stopped dead halfway down a row.\nHe has not gone back to ask why.",
			"The hill that walks stops below the village.\nWe set the clock by it. It is never late.",
		],
		[
			"Rain on cut wheat is a year lost.\nSo we look up more than we look at you. Nothing personal.",
			"Something small has been eating the hinges.\nIt only likes the good iron.",
		],
		["Bend, cut, turn, tie.\nYou get to know your own feet very well."],
		[
			"Leave a corner standing, for the birds.\nMy mother's rule. The birds have never said thank you."
		],
	],
	"Eastwater":
	[
		[
			"Barley asks for half the water wheat does.\nWe learned that the dry year.",
			"Those arches were built for one thing,\nand it was not the view.",
		],
		[
			"Walk west until the road bends and keep walking.\nThere are green houses. Nobody built them.",
			"They made a table and four chairs.\nThen they did not know what for.",
		],
		[
			"Oranges up here! The cold comes down the wall\nand turns round. My father felt it barefoot.",
		],
		["We cut from the east, so the sun is at our backs.\nBy noon it does not matter."],
	],
	"Spirewick":
	[
		[
			"Lavender for the bees, bees for the wax,\nwax for the flame. Pull one and the tower goes dark.",
			"Walk slowly. They are not angry.\nThey are busy, and you are in the way.",
		],
		[
			"When the bell rings after dark, listen after it.\nSomething out there answers.",
			"South and a long way east there is a tree\nholding a piece of the Chain. It has not let go.",
		],
		[
			"Everybody in town smells of candles.\nWe smell of this. We had the better idea.",
		],
		["Purple till the second frost, then grey.\nCome back when it is purple."],
	],
	"Glasshaven":
	[
		[
			"All this bread goes in at one gate.\nThen they send a boy out to ask if there is more.",
			"One night a week the bell goes and the south gate shuts.\nBe on the right side of it.",
		],
		[
			"Blue is flax. It opens in the morning\nand is done by noon, like my brother.",
			"The big bird does not take sheep.\nShe takes shine. Mind your buckles.",
		],
		[
			"See the arches? You can walk along the top.\nYou can also fall off the top. People do both.",
		],
		[
			"Glass wants sand, sand wants carts,\ncarts want my road. So there is my wheat, flat as a mat.",
		],
		["Cut low. Straw is a roof,\nand a roof is a daughter who visits."],
		["I counted the links from here once.\nI lost my place at the cloud."],
	],
	"North Post":
	[
		[
			"The soldiers eat, so we plant. We plant, so they stay.\nNobody has written it down.",
			"South-west, by the road, a tree grew through the iron.\nIt is worth the boots.",
			"Our scarecrow outranks the sergeant.\nIt is his own coat. He lost it at dice.",
		],
		["Short summer. You blink and it is stubble."],
	],
	"East Post":
	[
		[
			"Cows know before we do.\nWhen they all look the same way, look that way.",
			"A long walk south there is a house with a door,\nand no inside. Do not knock.",
		],
		["Hay first, talk after.\nWell. You have had the talk."],
	],
}


## O que diz o terreiro number de WaysidePlan; vazio onde ninguém fala (casa largada).
static func of(place: WaysidePlan.Spot) -> Array:
	var belt: FarmBelts.Belt = FarmBelts.belt_at(place.at.x, place.at.y)
	var before: int = 0

	if belt == null or not SAID.has(belt.name) or not _talks(place):
		return []

	for other in WaysidePlan.spots():
		if (
			other.number < place.number
			and _talks(other)
			and FarmBelts.belt_at(other.at.x, other.at.y) == belt
		):
			before += 1

	return SAID[belt.name][before] if before < SAID[belt.name].size() else []


## No terreiro largado não mora ninguém.
static func _talks(place: WaysidePlan.Spot) -> bool:
	return WaysidePlan.is_stead(place.kind) and place.kind != &"farm_left"
