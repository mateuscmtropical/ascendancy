class_name RoadTalk
extends Node3D
## O que os viajantes contam a quem os para na estrada. O que dizem é verdade: onde está a Old
## Barrow agora, que lugar há ali perto e para que lado, a quantos minutos a pé (WaysidePlan). É
## assim que se acha o que não está no mapa. Referência: os boatos dos viajantes de The Witcher 3 e
## as pistas de Zelda Breath of the Wild, ditas e não marcadas. Falas e números do Claude.

const PROMPT: String = "Talk"
const REACH: float = 2.8
const TALK_SECONDS: float = 8.0
const WORDS_HIGH: float = 2.25
const POSE: StringName = &"ual1/Idle_Talking"
const LISTEN: StringName = &"ual1/Idle"
## Passo de quem dá a direção, em metros por minuto.
const METRES_A_MINUTE: float = 90.0
## Um lugar vale a pena contar entre estas distâncias.
const NEAREST: float = 140.0
const FARTHEST: float = 1600.0
const RUMOURS: Dictionary[StringName, String] = {
	&"link": "A link of the great chain fell in the grass %s.\nLinkmites have been at it.",
	&"ribs": "Something enormous died %s.\nThe ribs are still standing.",
	&"ring": "There are standing stones %s.\nMy mother would not cross them.",
	&"cairn": "There is a cairn %s.\nPut a stone on it. Everyone does.",
	&"tower": "An old watchtower, broken at the top, %s.\nNobody ever cleared it out.",
	&"giant": "Somebody carved a giant and gave up on him, %s.",
	&"tree": "There is a hollow oak %s.\nPeople hide things in it.",
	&"stall": "A stall sells by the road %s.\nFair prices, for the road.",
	&"camp": "Folk camp %s.\nThey share the fire if you ask.",
	&"farm_left": "There is a farm standing empty %s.\nThe kettle is still on its hook.",
	&"hives": "Bees and honey %s.\nWalk slowly there.",
	&"bridge_trestle":
	"The Third built a bridge in one night %s.\nIt has stood ever since, out of spite.",
	&"bridge_log": "There is a tree over the river %s.\nYou go in through the roots.",
	&"bridge_hump": "People tie ribbons on a stone bridge %s.\nMind who you stop with on the top.",
	&"bridge_oath": "Four knights hold a bridge %s.\nNot one of them has a head.",
	&"bridge_ropes": "The fort hung a rope bridge %s.\nLook at the flags before you look down.",
	&"lamp_wall": "They leave a lamp for each who climbs, %s.\nMost are still burning.",
	&"cart_scale": "Two men are arguing over a cart scale %s.\nThey were at it last week.",
	&"quintain": "A knight is teaching a boy to hit a post %s.\nThe post is winning.",
	&"lost_millstone": "Osk lost a millstone %s.\nHe is standing next to it.",
	&"chain_harp": "A man plays the wind on a piece of the chain %s.",
	&"sky_ladder": "Somebody is building a ladder to the next floor %s.\nIt is not going badly.",
	&"sword_row": "A whole company put their swords in the ground %s.\nAnd went home.",
	&"boat_house": "A family lives under a boat %s.\nThere is no water near it.",
	&"semaphore": "There is a hill that waves its arms %s.\nWave back. He likes it.",
	&"boot_fence": "Lost a boot in the mire? Look on the fence %s.",
	&"bread_oven": "The best bread is baked outside the wall %s.\nBring wood.",
	&"old_ram": "The last ram of the siege is %s.\nIts guard was never told it is over.",
}
const WINDS: Array[String] = [
	"east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"
]
const BARROW: String = "Looking for the Old Barrow? She is %s.\nYou will hear the bell first."
const OWN: Dictionary[RoadParty.Kind, Array] = {
	RoadParty.Kind.PILGRIMS:
	[
		"We walk to the Anchor and touch the last link.\nThen we walk home.",
		"My grandfather carved a notch on every milestone.\nI look for them.",
	],
	RoadParty.Kind.PAIR:
	[
		"She says we took the wrong fork.\nWe took the right one. It is just long.",
		"We sleep where the road finds us.",
	],
	RoadParty.Kind.CARTERS:
	[
		"Wheat out, iron back.\nThe horse knows the way better than we do.",
		"If the wheel sings, it is dry.\nIf it stops singing, run.",
	],
	RoadParty.Kind.DROVERS:
	[
		"The big one is Duchess.\nShe decides when we stop.",
		"They will not cross a bridge that rings.\nI do not blame them.",
	],
	RoadParty.Kind.PATROL:
	[
		"Keep to the road at night.\nWhat comes out of the grass does not knock.",
		"Goblins took a wagon on this stretch.\nIf you see it roll, break a wheel.",
	],
}

var barrow_at: Callable = Callable()
var give: DungeonSwitch = DungeonSwitch.make(PROMPT, REACH, WORDS_HIGH)
var words: Label3D = Label3D.new()

var _kind: RoadParty.Kind
## Qual vem agora: cada grupo começa de um ponto, e cada conversa traz outra coisa.
var _turn: int
var _left: float = 0.0


func _init(kind: RoadParty.Kind, number: int) -> void:
	name = "RoadTalk"
	_kind = kind
	_turn = number
	give.used.connect(tell)
	add_child(give)
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 46
	words.outline_size = 12
	words.pixel_size = CarvedStone.PIXEL
	words.modulate = CarvedStone.COLOR
	words.position.y = WORDS_HIGH
	words.visible = false
	add_child(words)
	set_process(false)


func _process(delta: float) -> void:
	_left -= delta

	if _left <= 0.0:
		words.visible = false
		give.reset()
		set_process(false)


func is_talking() -> bool:
	return _left > 0.0


## Quem fala gesticula, os outros escutam.
func pose_of(person: Node3D) -> StringName:
	return POSE if person == get_parent() else LISTEN


func tell() -> void:
	words.text = line_at(Vector2(global_position.x, global_position.z), _turn)
	words.visible = true
	_turn += 1
	_left = TALK_SECONDS
	set_process(true)


## O que se ouve em here: um lugar perto, a vida de quem fala, a Old Barrow, nesta roda.
func line_at(here: Vector2, turn: int) -> String:
	var barrow: Vector2 = barrow_at.call() if barrow_at.is_valid() else Vector2.INF
	var own: Array = OWN[_kind]

	match posmod(turn, 4):
		0:
			return rumour_at(here, turn)
		1:
			return own[0]
		2:
			return (
				BARROW % way_to(here, barrow) if barrow.is_finite() else rumour_at(here, turn + 1)
			)

	return own[1]


## Um dos três lugares que valem a pena mais perto dali; sem nenhum, a rima dos marcos.
static func rumour_at(here: Vector2, turn: int) -> String:
	var worth: Array[WaysidePlan.Spot] = WaysidePlan.spots().filter(
		func(spot: WaysidePlan.Spot) -> bool:
			var away: float = spot.at.distance_to(here)

			return RUMOURS.has(spot.kind) and away > NEAREST and away < FARTHEST
	)
	var told: WaysidePlan.Spot

	if worth.is_empty():
		return "Nothing on this stretch but the road.\nThat is how I like it."

	worth.sort_custom(
		func(one: WaysidePlan.Spot, other: WaysidePlan.Spot) -> bool:
			return one.at.distance_to(here) < other.at.distance_to(here)
	)
	@warning_ignore("integer_division")
	told = worth[(turn / 4) % mini(worth.size(), 3)]

	return RUMOURS[told.kind] % way_to(here, told.at)


## "north-east of here, about 6 minutes on foot".
static func way_to(here: Vector2, there: Vector2) -> String:
	var way: Vector2 = there - here
	var minutes: int = maxi(roundi(way.length() / METRES_A_MINUTE), 1)
	var wind: String = WINDS[posmod(roundi(way.angle() / (PI / 4.0)), WINDS.size())]

	return "%s of here, about %d minute%s on foot" % [wind, minutes, "" if minutes == 1 else "s"]
