class_name ShopCatalog
## As lojas da praça que vendem: o nome na tela, quem atende (o nó do lojista em Townsfolk, no
## hub.tscn), o prefixo das falas dele (art/audio/voices/<voz>_<fala>.ogg, de
## tools_src/generate_shop_voices.py) e a vitrine, na ordem da tela. Toda loja compra qualquer
## item (como o NPC do Ragnarok). Porquês de cada vitrine em docs/review/economia_referencias.md.

enum Shop { SMITH, INN, MAGIC, ALCHEMY, GENERAL }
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
		"stock": [&"espada_curta", &"clava", &"lanca", &"broquel"],
	},
	Shop.INN:
	{
		"name": "Inn",
		"keeper": &"Shopkeeper04Innkeeper",
		"voice": "inn",
		"stock": [&"bread", &"roast_meat", &"health_potion"],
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
		"stock": [&"health_potion", &"mana_potion"],
	},
	Shop.GENERAL:
	{
		"name": "General Store",
		"keeper": &"Shopkeeper06",
		"voice": "general",
		"stock": [&"bread", &"health_potion"],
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
