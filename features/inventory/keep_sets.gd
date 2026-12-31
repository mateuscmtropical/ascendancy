extends "res://features/inventory/item_labels.gd"
## Conjuntos do castelo. Cada guarda pode deixar uma das quatro peças que
## correspondem à sua função. Os modelos vestíveis são os já usados pelo herói.

const DROP_CHANCE := 0.5
const SLOTS := [Slot.HEAD, Slot.BODY, Slot.HANDS, Slot.LEGS]
const TYPES := ["Head armor", "Chest armor", "Hand armor", "Leg armor"]
const PARTS := ["helm", "coat", "gloves", "boots"]
const IRON := [&"elmo_ferro", &"peitoral_ferro", &"manoplas_ferro", &"grevas_ferro"]
const SETS := {
	"warrior":
	{
		"name": "Oathguard",
		"titles": ["Helm", "Plate", "Gauntlets", "Greaves"],
		"worn": IRON,
		"weight": [4, 9, 3, 5],
		"stats":
		{
			Stat.DEFENSE: [11, 12, 9, 11],
			Stat.POISE: [4, 6, 2, 4],
		},
		"text": "Locked plates spread a blow and help you hold your ground.",
	},
	"mage":
	{
		"name": "Starwell",
		"titles": ["Hood", "Mantle", "Gloves", "Boots"],
		"worn": [&"capuz", &"sobretudo_preto", &"luvas_couro", &"botas_couro"],
		"weight": [1, 3, 1, 1],
		"stats":
		{
			Stat.DEFENSE: [7, 8, 6, 6],
			Stat.INTELLIGENCE: [1, 1, 1, 1],
			Stat.MANA: [10, 12, 8, 6],
		},
		"text": "The old star charts are stitched into the lining to steady a spell.",
	},
	"assassin":
	{
		"name": "Cryptshade",
		"titles": ["Hood", "Jerkin", "Gloves", "Boots"],
		"worn": [&"capuz", &"gibao", &"luvas_couro", &"botas_couro"],
		"weight": [1, 4, 1, 2],
		"stats":
		{
			Stat.DEFENSE: [7, 9, 6, 8],
			Stat.STAMINA: [8, 12, 8, 12],
			Stat.RECOVERY: [2, 3, 3, 4],
		},
		"text": "Soft leather leaves enough breath for one more lunge.",
	},
	"archer":
	{
		"name": "Gallery Watch",
		"titles": ["Hood", "Coat", "Gloves", "Boots"],
		"worn": [&"capuz", &"sobretudo_couro", &"luvas_couro", &"botas_couro"],
		"weight": [1, 5, 2, 2],
		"stats":
		{
			Stat.DEFENSE: [8, 10, 7, 7],
			Stat.STAMINA: [6, 10, 8, 8],
			Stat.RECOVERY: [3, 4, 5, 4],
		},
		"text": "Light layers let a sentry catch a breath between shots.",
	},
}

static var items: Dictionary[StringName, Dictionary] = _catalog()


static func piece(role: String, index: int) -> StringName:
	return StringName("keep_%s_%s" % [role, PARTS[index]])


static func drop(role: String, rng: RandomNumberGenerator) -> StringName:
	if not SETS.has(role) or rng.randf() >= DROP_CHANCE:
		return &""
	return piece(role, rng.randi_range(0, SLOTS.size() - 1))


static func _catalog() -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	for role: String in SETS:
		var spec: Dictionary = SETS[role]
		for i in SLOTS.size():
			var stats := {Stat.WEIGHT: float(spec["weight"][i])}
			for stat in spec["stats"]:
				stats[stat] = float(spec["stats"][stat][i])
			result[piece(role, i)] = {
				"name": "%s %s" % [spec["name"], spec["titles"][i]],
				"type": TYPES[i],
				"tab": Tab.APPAREL,
				"slot": SLOTS[i],
				"rarity": 2,
				"value": 100,
				"model": "res://art/apparel/%s_male.glb" % spec["worn"][i],
				"worn": spec["worn"][i],
				"stats": stats,
				"text": spec["text"]
			}
	return result
