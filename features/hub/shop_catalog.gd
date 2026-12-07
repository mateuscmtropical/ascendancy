class_name ShopCatalog
## As lojas da praça que vendem: o nome na tela, quem atende (o nó do lojista em Townsfolk, no
## hub.tscn), o prefixo das falas dele (art/audio/voices/<voz>_<fala>.ogg, de
## tools_src/generate_shop_voices.py) e a vitrine, na ordem da tela. Cada loja vende só o que é
## do ofício dela e nenhum item está em duas vitrines (o ferreiro as armas, o armeiro o ferro de
## vestir, o alfaiate a roupa, como as lojas de armas, armaduras e itens do Dragon Quest); toda
## loja compra qualquer item (como o NPC do Ragnarok). Porquês em
## docs/review/economia_referencias.md e docs/review/equipamento_referencias.md.

enum Shop { SMITH, INN, MAGIC, ALCHEMY, GENERAL, ARMOR, TAILOR }
## As falas de cada lojista: ao abrir, ao fechar, ao vender para o jogador, ao comprar dele e
## quando as moedas não pagam.
enum Line { GREETING, FAREWELL, BUY, SELL, POOR }

const VOICE_PATH: String = "res://art/audio/voices/%s_%s.ogg"
const LINE_NAMES: Dictionary[Line, String] = {
	Line.GREETING: "greeting",
	Line.FAREWELL: "farewell",
	Line.BUY: "buy",
	Line.SELL: "sell",
	Line.POOR: "poor",
}
const SHOPS: Dictionary[Shop, Dictionary] = {
	Shop.SMITH:
	{
		"name": "Blacksmith",
		"keeper": &"Shopkeeper00",
		"voice": "smith",
		"stock":
		[
			&"espada_curta",
			&"adaga",
			&"clava",
			&"machado",
			&"maca",
			&"espada_longa",
			&"lanca",
			&"broquel",
		],
	},
	Shop.INN:
	{
		"name": "Inn",
		"keeper": &"Shopkeeper04Innkeeper",
		"voice": "inn",
		"stock": [&"roast_meat", &"stew"],
	},
	Shop.MAGIC:
	{
		"name": "Arcane Shop",
		"keeper": &"Shopkeeper02",
		"voice": "magic",
		"stock": [&"mana_potion", &"mana_crystal"],
	},
	Shop.ALCHEMY:
	{
		"name": "Alchemist",
		"keeper": &"Shopkeeper05",
		"voice": "alchemy",
		"stock": [&"health_potion", &"stamina_potion"],
	},
	Shop.GENERAL:
	{
		"name": "General Store",
		"keeper": &"Shopkeeper06",
		"voice": "general",
		"stock": [&"bread", &"bandage"],
	},
	Shop.ARMOR:
	{
		"name": "Armorer",
		"keeper": &"Shopkeeper01",
		"voice": "armor",
		"stock": [&"elmo_ferro", &"manoplas_ferro", &"grevas_ferro", &"peitoral_ferro"],
	},
	Shop.TAILOR:
	{
		"name": "Tailor",
		"keeper": &"Shopkeeper03",
		"voice": "tailor",
		"stock":
		[&"luvas_couro", &"botas_couro", &"capuz", &"capa_viagem", &"gibao", &"sobretudo_couro"],
	},
}


static func stock_of(shop: Shop) -> Array[StringName]:
	var stock: Array[StringName] = []

	stock.assign(SHOPS[shop]["stock"])

	return stock


## O clipe da fala do lojista, ou nulo se ainda não foi gerado.
static func voice_of(shop: Shop, line: Line) -> AudioStream:
	var path: String = VOICE_PATH % [SHOPS[shop]["voice"], LINE_NAMES[line]]

	return load(path) if ResourceLoader.exists(path) else null
