class_name WildsOutlawParts
extends RefCounted
## As peças dos bandidos: acampamentos e forte, modelos de tools_src/build_outlaw_camp.py em
## art/outlaw_camp. Os mesmos dados de WildsPlaceParts.SPECS (lá está o que cada chave quer dizer),
## à parte para caber; os números começam em 1000 para não cruzar com WildsPlaceParts.Part, e
## WildsPlaceParts.spec_of acha aqui o que não acha lá. Alcances e caixas: números do Claude, dono
## não escolheu.

enum Part {
	ROCK_LONG = 1000,
	ROCK_SHORT,
	ROCK_GOBLET,
	ROCK_TOWER,
	ROCK_SLAB,
	RANCHO,
	WATCH_TOWER,
	GATE,
	PALISADE,
	STAKES,
	TENT_RIDGE,
	TENT_ROUND,
	AWNING,
	WAGON_WRECK,
	LOOT_CART,
	LOOT_PILE,
	SADDLES,
	FIRE,
	MEAT_RACK,
	CAGE,
	TORCH,
	WEAPON_RACK,
	WOODPILE,
	STOOLS,
	BONES,
	CLOTH_HEAP,
	FORT_WALL,
	FORT_WALL_LADDER,
	FORT_TOWER,
	FORT_GATEHOUSE,
	FORT_BRIDGE,
	FORT_SHED,
	FORT_CORRAL,
	FORT_FORGE,
	FORT_HALL,
	LODGE,
}

const DIR: String = "res://art/outlaw_camp/"
const FAR: float = 420.0
const SPECS: Dictionary[Part, Dictionary] = {
	Part.ROCK_LONG: {"model": DIR + "rock_wall_long.gltf", "range": FAR, "scene": true},
	Part.ROCK_SHORT: {"model": DIR + "rock_wall_short.gltf", "range": FAR, "scene": true},
	Part.ROCK_GOBLET: {"model": DIR + "rock_goblet.gltf", "range": FAR, "scene": true},
	Part.ROCK_TOWER: {"model": DIR + "rock_tower.gltf", "range": FAR, "scene": true},
	Part.ROCK_SLAB: {"model": DIR + "rock_slab.gltf", "range": 380.0, "scene": true},
	Part.RANCHO: {"model": DIR + "rancho.gltf", "range": 380.0, "scene": true},
	Part.WATCH_TOWER: {"model": DIR + "watch_tower.gltf", "range": FAR, "scene": true},
	Part.GATE: {"model": DIR + "gate.gltf", "range": 380.0, "scene": true},
	Part.PALISADE:
	{"model": DIR + "palisade.gltf", "range": 380.0, "shadow": true, "box": Vector3(4.1, 3.2, 0.5)},
	Part.STAKES:
	{"model": DIR + "stakes.gltf", "range": 200.0, "shadow": true, "box": Vector3(3.2, 1.3, 1.4)},
	Part.TENT_RIDGE: {"model": DIR + "ridge_tent.gltf", "range": 300.0, "scene": true},
	Part.TENT_ROUND: {"model": DIR + "round_tent.gltf", "range": 300.0, "scene": true},
	Part.AWNING: {"model": DIR + "awning.gltf", "range": 200.0, "scene": true},
	Part.WAGON_WRECK: {"model": DIR + "wagon_wreck.gltf", "range": 260.0, "scene": true},
	Part.LOOT_CART: {"model": DIR + "loot_cart.gltf", "range": 200.0, "scene": true},
	Part.LOOT_PILE: {"model": DIR + "loot_pile.gltf", "range": 130.0, "scene": true},
	Part.SADDLES: {"model": DIR + "pack_saddles.gltf", "range": 130.0, "scene": true},
	Part.FIRE: {"model": "res://features/wilds/camp_fire.tscn", "range": 260.0, "scene": true},
	Part.MEAT_RACK: {"model": DIR + "meat_rack.gltf", "range": 130.0, "scene": true},
	Part.CAGE: {"model": DIR + "cage.gltf", "range": 160.0, "scene": true},
	Part.TORCH:
	{"model": DIR + "torch.gltf", "range": 200.0, "shadow": true, "box": Vector3(0.25, 2.3, 0.25)},
	Part.WEAPON_RACK: {"model": DIR + "weapon_rack.gltf", "range": 130.0, "scene": true},
	Part.WOODPILE:
	{
		"model": DIR + "woodpile.gltf",
		"range": 130.0,
		"shadow": true,
		"box": Vector3(2.0, 1.0, 0.64)
	},
	Part.STOOLS: {"model": DIR + "stools.gltf", "range": 90.0},
	Part.BONES: {"model": DIR + "bones.gltf", "range": 70.0},
	Part.CLOTH_HEAP: {"model": DIR + "cloth_heap.gltf", "range": 90.0},
	Part.FORT_WALL:
	{"model": DIR + "fort_wall.gltf", "range": FAR, "shadow": true, "box": Vector3(8.0, 6.0, 2.9)},
	Part.FORT_WALL_LADDER:
	{
		"model": DIR + "fort_wall_ladder.gltf",
		"range": FAR,
		"shadow": true,
		"box": Vector3(8.0, 6.0, 2.9)
	},
	Part.FORT_TOWER: {"model": DIR + "fort_tower.gltf", "range": FAR, "scene": true},
	Part.FORT_GATEHOUSE: {"model": DIR + "fort_gatehouse.gltf", "range": FAR, "scene": true},
	Part.FORT_BRIDGE: {"model": DIR + "fort_bridge.gltf", "range": 300.0, "scene": true},
	Part.FORT_SHED: {"model": DIR + "fort_shed.gltf", "range": 300.0, "scene": true},
	Part.FORT_CORRAL: {"model": DIR + "fort_corral.gltf", "range": 260.0, "scene": true},
	Part.FORT_FORGE: {"model": DIR + "fort_forge.gltf", "range": 380.0, "scene": true},
	Part.FORT_HALL: {"model": DIR + "fort_hall.gltf", "range": FAR, "scene": true},
	Part.LODGE: {"model": DIR + "lodge.gltf", "range": 380.0, "scene": true},
}
