class_name CampLoot
extends DungeonSwitch
## What the bandits robbed, to be taken back: every loot pile and loaded cart of a camp or of the
## fort (WildsOutlawParts) can be searched once, for coins, a supply and at times a piece of gear
## (the owner, 23/12: "e tem loots lá também"). What does not fit in the bag stays there for later.
## The same camp always holds the same things, and "Restore world" fills it again. What each holds
## is Claude's number, the owner did not pick it.

const PROMPT: String = "Search the loot"
## By part: how far it reaches, how high the prompt is, the coins (least, most) and how many
## supplies.
const SPEC_BY_PART: Dictionary[int, Dictionary] = {
	WildsOutlawParts.Part.LOOT_PILE:
	{"reach": 2.6, "height": 1.5, "coins": Vector2i(12, 30), "supplies": 1},
	WildsOutlawParts.Part.LOOT_CART:
	{"reach": 3.2, "height": 2.2, "coins": Vector2i(30, 60), "supplies": 2},
}
const SUPPLIES: Array[StringName] = [
	&"health_potion", &"stamina_potion", &"bread", &"mana_crystal", &"hide"
]

var loot: Dictionary[StringName, int] = {}
var coins: int = 0

var _left: Dictionary[StringName, int] = {}
var _coins_left: int = 0


static func all_of(camp: WildsPlace, height_at: Callable) -> Array[CampLoot]:
	var found: Array[CampLoot] = []

	for piece: Array in camp.layout.pieces:
		if SPEC_BY_PART.has(piece[0]):
			var spot: Vector2 = piece[1]
			var pile: CampLoot = CampLoot.new()

			pile._set_up(PROMPT, SPEC_BY_PART[piece[0]]["reach"], SPEC_BY_PART[piece[0]]["height"])
			pile._draw_loot(SPEC_BY_PART[piece[0]], hash(spot))
			pile.position = Vector3(spot.x, height_at.call(spot.x, spot.y), spot.y)
			found.append(pile)

	return found


func _ready() -> void:
	super()
	used.connect(_hand_over)
	add_to_group(Destruction.RESTORABLE_GROUP)
	restore()


func restore() -> void:
	_left = loot.duplicate()
	_coins_left = coins
	reset()


func _draw_loot(spec: Dictionary, loot_seed: int) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var gear: StringName

	random.seed = loot_seed
	coins = random.randi_range(spec["coins"].x, spec["coins"].y)

	for _pick: int in spec["supplies"]:
		var supply: StringName = SUPPLIES[random.randi_range(0, SUPPLIES.size() - 1)]

		loot[supply] = loot.get(supply, 0) + 1

	gear = GearRoll.drop_from(GearRoll.Source.THIEF, random)

	if gear != &"":
		loot[gear] = 1


func _hand_over() -> void:
	var bag: Inventory = get_tree().get_first_node_in_group(Inventory.GROUP) as Inventory

	if bag == null:
		reset()

		return

	bag.add_coins(_coins_left)
	_coins_left = 0

	for item: StringName in _left.keys():
		if bag.can_take(item, _left[item]):
			bag.pick_up(item, _left[item])
			_left.erase(item)
		else:
			bag.pickup_refused.emit(item)

	if not _left.is_empty():
		reset()
