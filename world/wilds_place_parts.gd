class_name WildsPlaceParts
extends RefCounted
## As peças de que os lugares do plano são feitos (casas, muros, torres, tendas) e o que
## cada uma é: o modelo de art/ (ou a forma simples que o desenha), o tamanho para a colisão e
## para a massa de longe, e até onde se vê com detalhe. Só dados, sem nó.
## Casa: origem no meio da fachada, o corpo vai para -Z (frente = +Z), como os lotes da vila.
## Forma simples: origem no meio da base, tamanho 1 (a escala da transformação dá o tamanho).
## Pendente: tenda, paliçada, fogueira e torre de madeira do posto e do forte ainda são formas
## simples com material liso; o acampamento tem modelos próprios (CAMP_*, art/outlaw_camp).
## O streamer carrega 6 anéis de 64 m (~384 m): nenhum alcance daqui vale além disso.

enum Part {
	HOUSE_SOBRADO_10,
	HOUSE_HANSEATICA,
	HOUSE_ARTDECO,
	HOUSE_PALACETE,
	HOUSE_TUDOR,
	HOUSE_MEDITERRANEA,
	HOUSE_SOBRADO_8,
	HOUSE_PEDRA,
	HOUSE_PEDRA_B,
	HOUSE_CHALE,
	HOUSE_TERREA,
	HOUSE_TERREA_B,
	SHOP_GENERAL,
	SHOP_TAVERN,
	SHOP_SMITH,
	SHOP_ARMOR,
	SHOP_GUILD,
	TOWER_STONE,
	GATE,
	FOUNTAIN_LARGE,
	FOUNTAIN_SMALL,
	LAMP_POST,
	BENCH,
	BANNER_RED,
	BANNER_BANDIT,
	BARREL,
	CRATE,
	STALL,
	STONE_BOX,
	WOOD_BOX,
	LOG,
	TOWER_WOOD,
	CATHEDRAL,
	CASARAO,
	TENT_A,
	TENT_B,
	FLAME,
	PROXY,
	COLLIDER,
	DOME_PORCH_A,
	DOME_PORCH_B,
	DOME_LONG_A,
	DOME_LONG_B,
	DOME_TALL_A,
	DOME_TALL_B,
	DOME_SMALL_A,
	DOME_SMALL_B,
	DOME_CHURCH,
	DOME_BELL_TOWER,
	DOME_PORTAL,
	DOME_EGG,
	UMBRELLA_PINE,
	WHEAT,
	FLOWER_BED,
	VILLAGE_GATE,
	FENCE,
	CLOTHESLINE,
	CROP_ROW,
	WOODPILE,
	HAYSTACK,
	WELL,
	NOTICE_BOARD,
	SCARECROW,
	STALL_CART,
	BARREL_APPLES,
	BUCKET,
	SIGNPOST,
	SIDE_WINDOW,
	FLOWER_TUB,
	BUNTING,
	CAMP_ROCK_LONG,
	CAMP_ROCK_SHORT,
	CAMP_ROCK_GOBLET,
	CAMP_ROCK_TOWER,
	CAMP_ROCK_SLAB,
	CAMP_RANCHO,
	CAMP_WATCH_TOWER,
	CAMP_GATE,
	CAMP_PALISADE,
	CAMP_STAKES,
	CAMP_TENT_RIDGE,
	CAMP_TENT_ROUND,
	CAMP_AWNING,
	CAMP_WAGON_WRECK,
	CAMP_LOOT_CART,
	CAMP_LOOT_PILE,
	CAMP_SADDLES,
	CAMP_FIRE,
	CAMP_MEAT_RACK,
	CAMP_CAGE,
	CAMP_TORCH,
	CAMP_WEAPON_RACK,
}

## Até esta distância (m) a casa e a loja se veem inteiras; dali até FAR_RANGE vale a massa de longe
## (PROXY: paredes, telhado e janelas do mesmo modelo numa malha só, WildsPlaceModels.far_mesh_of).
const DETAIL_RANGE: float = 70.0
const FAR_RANGE: float = 420.0
const SMALL_RANGE: float = 90.0
const WALL_RANGE: float = 460.0
## As peças pintadas miúdas: um alcance só, para o pedaço desenhar todas numa malha.
const PAINTED_RANGE: float = 130.0
## Catedral e casarão: vistos inteiros de longe, sem massa simples (são um de cada).
const LANDMARK_RANGE: float = 380.0
## Metros em que o sumiço de cada peça vai aos poucos.
const FADE_MARGIN: float = 24.0
const HOUSE_FADE: float = 8.0

## `scene`: prédio único de muitas malhas (loja, catedral, casarão): entra na cena como o modelo
## inteiro, com a colisão que ele já traz, em vez de um MultiMesh por malha.
## `model`: glTF. `shape`: forma simples (WildsPlaceModels). `painted`: formas com cor por vértice
## (WildsPlaceForms). `box`: caixa de colisão do tamanho dado, com o meio da base na origem.
## `size`: largura, altura e fundo da casa. `range`: até onde se vê. `shadow`: faz
## sombra nos anéis perto. `solid`: tem colisão (a caixa é o `size` da casa, ou a forma simples
## inteira). Casa (HOUSES) ganha massa de longe.
const SPECS: Dictionary[Part, Dictionary] = {
	Part.HOUSE_SOBRADO_10:
	{"model": "res://art/town/houses/sobrado_w10_0.gltf", "size": Vector3(10.0, 10.5, 10.0)},
	Part.HOUSE_HANSEATICA:
	{"model": "res://art/town/houses/hanseatica_w10_0.gltf", "size": Vector3(10.0, 16.9, 12.0)},
	Part.HOUSE_ARTDECO:
	{"model": "res://art/town/houses/artdeco_w10_0.gltf", "size": Vector3(10.0, 8.3, 10.0)},
	Part.HOUSE_PALACETE:
	{"model": "res://art/town/houses/palacete_w10_0.gltf", "size": Vector3(10.0, 14.0, 10.0)},
	Part.HOUSE_TUDOR:
	{"model": "res://art/town/houses/tudor_w12_0.gltf", "size": Vector3(12.0, 13.9, 10.0)},
	Part.HOUSE_MEDITERRANEA:
	{"model": "res://art/town/houses/mediterranea_w8_0.gltf", "size": Vector3(8.0, 9.8, 10.0)},
	Part.HOUSE_SOBRADO_8:
	{"model": "res://art/town/houses/sobrado_w8_1.gltf", "size": Vector3(8.0, 10.5, 10.0)},
	Part.HOUSE_PEDRA:
	{"model": "res://art/town/houses/pedra_w8_0.gltf", "size": Vector3(8.0, 8.6, 9.0)},
	Part.HOUSE_PEDRA_B:
	{"model": "res://art/town/houses/pedra_w8_1.gltf", "size": Vector3(8.0, 8.6, 9.0)},
	Part.HOUSE_CHALE:
	{"model": "res://art/town/houses/chale_w10_1.gltf", "size": Vector3(10.0, 9.5, 10.0)},
	Part.HOUSE_TERREA:
	{"model": "res://art/town/houses/terrea_w6_0.gltf", "size": Vector3(6.0, 6.9, 9.0)},
	Part.HOUSE_TERREA_B:
	{"model": "res://art/town/houses/terrea_w6_2.gltf", "size": Vector3(6.0, 6.9, 9.0)},
	Part.SHOP_GENERAL:
	{
		"model": "res://art/town/shops/shop_general.gltf",
		"size": Vector3(18.0, 14.3, 20.0),
		"scene": true,
	},
	Part.SHOP_TAVERN:
	{
		"model": "res://art/town/shops/shop_tavern.gltf",
		"size": Vector3(18.0, 18.2, 20.0),
		"scene": true,
	},
	Part.SHOP_SMITH:
	{
		"model": "res://art/town/shops/shop_smith.gltf",
		"size": Vector3(24.0, 11.2, 20.0),
		"scene": true,
	},
	Part.SHOP_ARMOR:
	{
		"model": "res://art/town/shops/shop_armor.gltf",
		"size": Vector3(18.0, 15.8, 20.0),
		"scene": true,
	},
	Part.SHOP_GUILD:
	{
		"model": "res://art/town/shops/shop_guild.gltf",
		"size": Vector3(24.0, 15.3, 20.0),
		"scene": true,
	},
	Part.TOWER_STONE:
	{
		"model": "res://art/town/houses/torre_w8_0.gltf",
		"size": Vector3(8.0, 20.0, 8.0),
		"range": 380.0,
		"shadow": true,
	},
	Part.GATE:
	{
		"model": "res://art/town/town_gate.gltf",
		"range": 380.0,
		"shadow": true,
	},
	Part.FOUNTAIN_LARGE:
	{
		"model": "res://art/town/fountain_large.gltf",
		"range": 200.0,
	},
	Part.FOUNTAIN_SMALL:
	{
		"model": "res://art/town/fountain_small.gltf",
		"range": SMALL_RANGE,
	},
	Part.LAMP_POST:
	{
		"model": "res://art/town/lamp_post.gltf",
		"range": SMALL_RANGE,
	},
	Part.BENCH:
	{
		"model": "res://art/town/park_bench.gltf",
		"range": SMALL_RANGE,
	},
	Part.BANNER_RED:
	{
		"model": "res://art/props/Banner_1.gltf",
		"range": 200.0,
	},
	Part.BANNER_BANDIT:
	{
		"model": "res://art/props/Banner_2.gltf",
		"range": 200.0,
	},
	Part.BARREL:
	{
		"model": "res://art/props/Barrel.gltf",
		"range": SMALL_RANGE,
	},
	Part.CRATE:
	{
		"model": "res://art/props/Crate_Wooden.gltf",
		"range": SMALL_RANGE,
	},
	Part.STALL:
	{
		"model": "res://art/props/Stall_Empty.gltf",
		"range": SMALL_RANGE,
	},
	Part.STONE_BOX:
	{
		"shape": &"box",
		"material": &"stone",
		"range": WALL_RANGE,
		"shadow": true,
		"solid": true,
	},
	Part.WOOD_BOX: {"shape": &"box", "material": &"wood", "range": 260.0, "shadow": true},
	Part.LOG: {"shape": &"log", "material": &"wood", "range": 380.0, "shadow": true},
	Part.TOWER_WOOD: {"shape": &"watchtower", "material": &"wood", "range": 380.0, "shadow": true},
	Part.CATHEDRAL:
	{
		"model": "res://art/town/cathedral.gltf",
		"size": Vector3(26.0, 30.0, 48.0),
		"scene": true,
		"range": LANDMARK_RANGE,
	},
	Part.CASARAO:
	{
		"model": "res://art/town/casarao.gltf",
		"size": Vector3(90.0, 20.0, 25.0),
		"scene": true,
		"range": LANDMARK_RANGE,
	},
	Part.TENT_A: {"shape": &"tent", "material": &"cloth_ochre", "range": 300.0, "shadow": true},
	Part.TENT_B: {"shape": &"tent", "material": &"cloth_red", "range": 300.0, "shadow": true},
	Part.FLAME: {"shape": &"flame", "material": &"flame", "range": 140.0},
	Part.VILLAGE_GATE: {"painted": &"village_gate", "range": 380.0, "shadow": true},
	Part.DOME_PORCH_A:
	{"model": "res://art/town/dome_village/dome_porch_a.gltf", "size": Vector3(9.0, 8.2, 10.8)},
	Part.DOME_PORCH_B:
	{"model": "res://art/town/dome_village/dome_porch_b.gltf", "size": Vector3(9.0, 8.2, 10.8)},
	Part.DOME_LONG_A:
	{"model": "res://art/town/dome_village/dome_long_a.gltf", "size": Vector3(11.0, 7.6, 7.9)},
	Part.DOME_LONG_B:
	{"model": "res://art/town/dome_village/dome_long_b.gltf", "size": Vector3(11.0, 7.6, 7.9)},
	Part.DOME_TALL_A:
	{"model": "res://art/town/dome_village/dome_tall_a.gltf", "size": Vector3(8.4, 9.9, 9.9)},
	Part.DOME_TALL_B:
	{"model": "res://art/town/dome_village/dome_tall_b.gltf", "size": Vector3(8.4, 9.9, 9.9)},
	Part.DOME_SMALL_A:
	{"model": "res://art/town/dome_village/dome_small_a.gltf", "size": Vector3(7.2, 7.0, 8.2)},
	Part.DOME_SMALL_B:
	{"model": "res://art/town/dome_village/dome_small_b.gltf", "size": Vector3(7.2, 7.0, 8.2)},
	Part.DOME_CHURCH:
	{
		"model": "res://art/town/dome_village/dome_church.gltf",
		"size": Vector3(17.0, 29.0, 19.6),
		"range": 420.0,
		"shadow": true,
	},
	Part.DOME_BELL_TOWER:
	{
		"model": "res://art/town/dome_village/dome_bell_tower.gltf",
		"size": Vector3(6.4, 14.0, 6.2),
		"range": 380.0,
		"shadow": true,
	},
	Part.DOME_PORTAL:
	{
		"model": "res://art/town/dome_village/dome_portal.gltf",
		"range": 380.0,
		"shadow": true,
	},
	Part.DOME_EGG:
	{
		"model": "res://art/town/dome_village/dome_egg.gltf",
		"range": 200.0,
		"shadow": true,
		"box": Vector3(3.0, 4.4, 3.0),
	},
	Part.UMBRELLA_PINE:
	{
		"model": "res://art/town/dome_village/umbrella_pine.gltf",
		"range": 420.0,
		"shadow": true,
		"box": Vector3(0.8, 8.0, 0.8),
	},
	Part.WHEAT: {"model": "res://art/town/dome_village/wheat_patch.gltf", "range": 160.0},
	Part.FLOWER_BED: {"painted": &"flower_bed", "range": PAINTED_RANGE},
	Part.FENCE:
	{"painted": &"fence", "range": PAINTED_RANGE, "shadow": true, "box": Vector3(1.0, 1.0, 0.15)},
	Part.CLOTHESLINE: {"painted": &"clothesline", "range": PAINTED_RANGE, "shadow": true},
	Part.CROP_ROW: {"painted": &"crop_row", "range": PAINTED_RANGE},
	Part.WOODPILE:
	{
		"painted": &"woodpile",
		"range": PAINTED_RANGE,
		"shadow": true,
		"box": Vector3(1.8, 0.95, 1.5)
	},
	Part.HAYSTACK:
	{"painted": &"haystack", "range": PAINTED_RANGE, "shadow": true, "box": Vector3(2.4, 2.4, 2.4)},
	Part.WELL:
	{"painted": &"well", "range": PAINTED_RANGE, "shadow": true, "box": Vector3(2.0, 1.1, 2.0)},
	Part.NOTICE_BOARD:
	{
		"painted": &"notice_board",
		"range": PAINTED_RANGE,
		"shadow": true,
		"box": Vector3(2.2, 2.2, 0.2)
	},
	Part.SIDE_WINDOW: {"painted": &"side_window", "range": PAINTED_RANGE},
	Part.FLOWER_TUB: {"painted": &"flower_tub", "range": PAINTED_RANGE, "shadow": true},
	Part.BUNTING: {"painted": &"bunting", "range": PAINTED_RANGE},
	Part.SCARECROW: {"painted": &"scarecrow", "range": PAINTED_RANGE, "shadow": true},
	Part.STALL_CART: {"model": "res://art/props/Stall_Cart_Empty.gltf", "range": SMALL_RANGE},
	Part.BARREL_APPLES: {"model": "res://art/props/Barrel_Apples.gltf", "range": 50.0},
	Part.BUCKET: {"model": "res://art/props/Bucket_Wooden_1.gltf", "range": 40.0},
	Part.SIGNPOST: {"model": "res://art/town/signpost.gltf", "range": SMALL_RANGE},
	Part.CAMP_ROCK_LONG:
	{"model": "res://art/outlaw_camp/rock_wall_long.gltf", "range": 420.0, "scene": true},
	Part.CAMP_ROCK_SHORT:
	{"model": "res://art/outlaw_camp/rock_wall_short.gltf", "range": 420.0, "scene": true},
	Part.CAMP_ROCK_GOBLET:
	{"model": "res://art/outlaw_camp/rock_goblet.gltf", "range": 420.0, "scene": true},
	Part.CAMP_ROCK_TOWER:
	{"model": "res://art/outlaw_camp/rock_tower.gltf", "range": 420.0, "scene": true},
	Part.CAMP_ROCK_SLAB:
	{"model": "res://art/outlaw_camp/rock_slab.gltf", "range": 380.0, "scene": true},
	Part.CAMP_RANCHO: {"model": "res://art/outlaw_camp/rancho.gltf", "range": 380.0, "scene": true},
	Part.CAMP_WATCH_TOWER:
	{"model": "res://art/outlaw_camp/watch_tower.gltf", "range": 420.0, "scene": true},
	Part.CAMP_GATE: {"model": "res://art/outlaw_camp/gate.gltf", "range": 380.0, "scene": true},
	Part.CAMP_PALISADE:
	{
		"model": "res://art/outlaw_camp/palisade.gltf",
		"range": 380.0,
		"shadow": true,
		"box": Vector3(4.1, 3.2, 0.5)
	},
	Part.CAMP_STAKES:
	{
		"model": "res://art/outlaw_camp/stakes.gltf",
		"range": 200.0,
		"shadow": true,
		"box": Vector3(3.2, 1.3, 1.4)
	},
	Part.CAMP_TENT_RIDGE:
	{"model": "res://art/outlaw_camp/ridge_tent.gltf", "range": 300.0, "scene": true},
	Part.CAMP_TENT_ROUND:
	{"model": "res://art/outlaw_camp/round_tent.gltf", "range": 300.0, "scene": true},
	Part.CAMP_AWNING: {"model": "res://art/outlaw_camp/awning.gltf", "range": 200.0, "scene": true},
	Part.CAMP_WAGON_WRECK:
	{"model": "res://art/outlaw_camp/wagon_wreck.gltf", "range": 260.0, "scene": true},
	Part.CAMP_LOOT_CART:
	{"model": "res://art/outlaw_camp/loot_cart.gltf", "range": 200.0, "scene": true},
	Part.CAMP_LOOT_PILE:
	{"model": "res://art/outlaw_camp/loot_pile.gltf", "range": 130.0, "scene": true},
	Part.CAMP_SADDLES:
	{"model": "res://art/outlaw_camp/pack_saddles.gltf", "range": 130.0, "scene": true},
	Part.CAMP_FIRE: {"model": "res://features/wilds/camp_fire.tscn", "range": 260.0, "scene": true},
	Part.CAMP_MEAT_RACK:
	{"model": "res://art/outlaw_camp/meat_rack.gltf", "range": 130.0, "scene": true},
	Part.CAMP_CAGE: {"model": "res://art/outlaw_camp/cage.gltf", "range": 160.0, "scene": true},
	Part.CAMP_TORCH:
	{
		"model": "res://art/outlaw_camp/torch.gltf",
		"range": 200.0,
		"shadow": true,
		"box": Vector3(0.25, 2.3, 0.25)
	},
	Part.CAMP_WEAPON_RACK:
	{"model": "res://art/outlaw_camp/weapon_rack.gltf", "range": 130.0, "scene": true},
	Part.PROXY: {"range": FAR_RANGE, "near": DETAIL_RANGE},
	Part.COLLIDER:
	{
		"solid": true,
	},
}
## Casas e lojas: ganham massa de longe, colisão do tamanho e o alcance do detalhe.
const HOUSES: Array[Part] = [
	Part.HOUSE_SOBRADO_10,
	Part.HOUSE_HANSEATICA,
	Part.HOUSE_ARTDECO,
	Part.HOUSE_PALACETE,
	Part.HOUSE_TUDOR,
	Part.HOUSE_MEDITERRANEA,
	Part.HOUSE_SOBRADO_8,
	Part.HOUSE_PEDRA,
	Part.HOUSE_PEDRA_B,
	Part.HOUSE_CHALE,
	Part.HOUSE_TERREA,
	Part.HOUSE_TERREA_B,
	Part.SHOP_GENERAL,
	Part.SHOP_TAVERN,
	Part.SHOP_SMITH,
	Part.SHOP_ARMOR,
	Part.SHOP_GUILD,
	Part.TOWER_STONE,
	Part.DOME_PORCH_A,
	Part.DOME_PORCH_B,
	Part.DOME_LONG_A,
	Part.DOME_LONG_B,
	Part.DOME_TALL_A,
	Part.DOME_TALL_B,
	Part.DOME_SMALL_A,
	Part.DOME_SMALL_B,
	Part.CATHEDRAL,
	Part.CASARAO,
]


## Prédio único posto na cena como modelo inteiro (com a colisão dele).
static func is_scene(part: int) -> bool:
	return SPECS[part].get("scene", false)


static func is_house(part: int) -> bool:
	return HOUSES.has(part)


## Largura, altura e fundo da casa; ZERO para o que não é casa.
static func size_of(part: int) -> Vector3:
	return SPECS[part].get("size", Vector3.ZERO)


## Até que distância a peça se vê (a casa, só até onde a massa de longe a substitui).
static func range_of(part: int) -> float:
	return SPECS[part].get("range", DETAIL_RANGE)


static func fade_of(part: int) -> float:
	return HOUSE_FADE if has_far_mass(part) or part == Part.PROXY else FADE_MARGIN


## A partir de que distância a peça aparece (a massa de longe das casas).
static func near_of(part: int) -> float:
	return SPECS[part].get("near", 0.0)


## Casa ou loja trocada pela massa de longe depois de DETAIL_RANGE (torre e catedral não são).
static func has_far_mass(part: int) -> bool:
	return is_house(part) and range_of(part) <= DETAIL_RANGE


static func has_shadow(part: int) -> bool:
	return is_house(part) or SPECS[part].get("shadow", false)


## Colisão da peça: caixa (tamanho, centro no espaço da peça) ou (ZERO, ZERO) sem colisão.
## Casa: o tamanho dela, centrado no corpo; forma simples e COLLIDER: a caixa de tamanho 1.
static func collider_of(part: int) -> Array[Vector3]:
	var size: Vector3 = size_of(part)

	if is_scene(part):
		return [Vector3.ZERO, Vector3.ZERO]

	if is_house(part):
		return [size, Vector3(0.0, size.y * 0.5, -size.z * 0.5)]

	if SPECS[part].has("box"):
		return [SPECS[part]["box"], Vector3(0.0, SPECS[part]["box"].y * 0.5, 0.0)]

	if SPECS[part].get("solid", false):
		return [Vector3.ONE, Vector3(0.0, 0.5, 0.0)]

	return [Vector3.ZERO, Vector3.ZERO]
