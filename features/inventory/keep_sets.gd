extends "res://features/inventory/item_labels.gd"
## Conjuntos do castelo. Cada guarda pode deixar uma das quatro peças que
## correspondem à sua função. Os modelos vestíveis são os já usados pelo herói.

const DROP_CHANCE := 0.5
const SLOTS := [Slot.HEAD, Slot.BODY, Slot.HANDS, Slot.LEGS]
const PARTS := ["helm", "coat", "gloves", "boots"]
const IRON := [&"elmo_ferro", &"peitoral_ferro", &"manoplas_ferro", &"grevas_ferro"]
const SETS := {
	"warrior":
	{
		"name": "Oathguard",
		"titles": ["Helm", "Plate", "Gauntlets", "Greaves"],
		"types": ["Helm", "Chest armor", "Gauntlets", "Greaves"],
		"worn": IRON,
		"weight": [4, 9, 3, 5],
		"stats":
		{
			Stat.DEFENSE: [11, 12, 9, 11],
			Stat.POISE: [4, 6, 2, 4],
		},
		"texts":
		[
			(
				"Narrow-visored iron worn in the Hall of Oaths. "
				+ "Keeps a watcher's head steady under heavy blows."
			),
			(
				"Locked plates forged for the honor guard of the Fourteen. "
				+ "Spreads a strike so you hold your ground."
			),
			(
				"Heavy iron cuffs stamped with the gate crest. "
				+ "Built to hold a line without yielding an inch."
			),
			(
				"Weighted greaves of the hollow honor guard. "
				+ "They anchor your stance against a staggering blow."
			),
		],
	},
	"mage":
	{
		"name": "Starwell",
		"titles": ["Hood", "Mantle", "Gloves", "Boots"],
		"types": ["Hood", "Overcoat", "Gloves", "Boots"],
		"worn": [&"capuz", &"sobretudo_preto", &"luvas_couro", &"botas_couro"],
		"weight": [1, 3, 1, 1],
		"stats":
		{
			Stat.DEFENSE: [7, 8, 6, 6],
			Stat.INTELLIGENCE: [1, 1, 1, 1],
			Stat.MANA: [10, 12, 8, 6],
		},
		"texts":
		[
			(
				"Deep indigo wool stitched with the stopped constellations. "
				+ "Quiets the mind for spellcraft."
			),
			(
				"Lined with star charts copied before the armillary froze. "
				+ "Arcane current settles smoothly in its weave."
			),
			(
				"Chalk-dusted leather worn by the keep's astromancers. "
				+ "Keeps a casting hand steady as mana draws."
			),
			(
				"Soft-soled boots made for the brass rosette of the Star Chamber. "
				+ "Silent beneath a gathering spell."
			),
		],
	},
	"assassin":
	{
		"name": "Cryptshade",
		"titles": ["Hood", "Jerkin", "Gloves", "Boots"],
		"types": ["Hood", "Chest garment", "Gloves", "Boots"],
		"worn": [&"capuz", &"gibao", &"luvas_couro", &"botas_couro"],
		"weight": [1, 4, 1, 2],
		"stats":
		{
			Stat.DEFENSE: [7, 9, 6, 8],
			Stat.STAMINA: [8, 12, 8, 12],
			Stat.RECOVERY: [2, 3, 3, 4],
		},
		"texts":
		[
			(
				"Smoked leather worn among The Thirteen Beds. "
				+ "Shadows cling to its brim while you wait to strike."
			),
			(
				"Supple, uncreaking leather cut for the crypt stalkers. "
				+ "Leaves enough breath for one more lunge."
			),
			(
				"Thin-palmed gloves stained with candle wax from the tombs. "
				+ "Never slip on a quick blade."
			),
			(
				"Silent boots that pace between stone effigies. "
				+ "Light enough to spring before an echo fades."
			),
		],
	},
	"archer":
	{
		"name": "Gallery Watch",
		"titles": ["Hood", "Coat", "Gloves", "Boots"],
		"types": ["Hood", "Overcoat", "Gloves", "Boots"],
		"worn": [&"capuz", &"sobretudo_couro", &"luvas_couro", &"botas_couro"],
		"weight": [1, 5, 2, 2],
		"stats":
		{
			Stat.DEFENSE: [8, 10, 7, 7],
			Stat.STAMINA: [6, 10, 8, 8],
			Stat.RECOVERY: [3, 4, 5, 4],
		},
		"texts":
		[
			(
				"Trimmed to keep an archer's sight clear "
				+ "from the gallery terrace above the lord's collection."
			),
			(
				"Layered leather cut loose at the shoulder "
				+ "so a sentry draws cleanly and catches breath between shots."
			),
			(
				"Reinforced across two fingers for the crossbow cord. "
				+ "Worn by the hollow marksmen of the Long Gallery."
			),
			(
				"Gripped soles built for the stone parapet. "
				+ "Keeps a watcher light-footed when forced off the ledge."
			),
		],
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
				"type": spec["types"][i],
				"tab": Tab.APPAREL,
				"slot": SLOTS[i],
				"rarity": 2,
				"value": 100,
				"model": "res://art/apparel/%s_male.glb" % spec["worn"][i],
				"worn": spec["worn"][i],
				"stats": stats,
				"text": spec["texts"][i],
			}
	return result
