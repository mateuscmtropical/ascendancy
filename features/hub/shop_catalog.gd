class_name ShopCatalog
## As lojas da praça que vendem: o nome na tela, quem atende (o nó do lojista em Townsfolk, no
## hub.tscn; com "aboard", o da feira da Old Barrow, BarrowFair), o prefixo das falas dele
## (art/audio/voices/<voz>_<fala>.ogg, de tools_src/generate_shop_voices.py) e a vitrine, na ordem
## da tela. Cada loja vende só o que é do ofício dela e nenhum item está em duas vitrines (o
## ferreiro as armas, o armeiro o ferro de vestir, o alfaiate a roupa, como as lojas de armas,
## armaduras e itens do Dragon Quest), e cada uma só compra o que faz sentido para ela: as
## categorias de "buys" (TRADE_BY_ITEM diz a de cada item; a roupa sorteada vale pela do tipo dela).
## Porquês em
## docs/review/economia_referencias.md e docs/review/equipamento_referencias.md.

enum Shop { SMITH, INN, MAGIC, ALCHEMY, GENERAL, ARMOR, TAILOR, PEDDLER }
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
		"buys": [&"weapon", &"metal", &"bone"],
		"stock":
		[
			&"espada_curta",
			&"adaga",
			&"clava",
			&"machado",
			&"maca",
			&"espada_longa",
			&"lanca",
			&"tidewake",
			&"broquel",
		],
	},
	Shop.INN:
	{
		"name": "Inn",
		"keeper": &"Shopkeeper04Innkeeper",
		"voice": "inn",
		"buys": [&"food"],
		"stock": [&"roast_meat", &"stew"],
	},
	Shop.MAGIC:
	{
		"name": "Arcane Shop",
		"keeper": &"Shopkeeper02",
		"voice": "magic",
		"buys": [&"magic"],
		"stock": [&"mana_potion", &"mana_crystal", &"colar_presa", &"anel_corredor"],
	},
	Shop.ALCHEMY:
	{
		"name": "Alchemist",
		"keeper": &"Shopkeeper05",
		"voice": "alchemy",
		"buys": [&"potion", &"reagent", &"medicine"],
		"stock": [&"health_potion", &"stamina_potion"],
	},
	Shop.GENERAL:
	{
		"name": "General Store",
		"keeper": &"Shopkeeper06",
		"voice": "general",
		"buys": [&"food", &"medicine"],
		"stock": [&"bread", &"bandage"],
	},
	Shop.ARMOR:
	{
		"name": "Armorer",
		"keeper": &"Shopkeeper01",
		"voice": "armor",
		"buys": [&"metal"],
		"stock": [&"elmo_ferro", &"manoplas_ferro", &"grevas_ferro", &"peitoral_ferro"],
	},
	Shop.TAILOR:
	{
		"name": "Tailor",
		"keeper": &"Shopkeeper03",
		"voice": "tailor",
		"buys": [&"cloth", &"hide"],
		"stock": [&"luvas_couro", &"botas_couro", &"capuz", &"gibao", &"sobretudo_couro"],
	},
	# O mascate compra de tudo: é quem passa onde não há loja. A voz é emprestada até gravar a dele.
	Shop.PEDDLER:
	{
		"name": "Barrow Fair",
		"keeper": &"BarrowPeddler",
		"aboard": true,
		"voice": "general",
		"buys":
		[
			&"weapon",
			&"metal",
			&"cloth",
			&"bone",
			&"hide",
			&"reagent",
			&"magic",
			&"food",
			&"medicine",
			&"potion"
		],
		"stock": [&"roasted_boar_meat"],
	},
}

## A categoria de cada item, para saber que loja o compra.
const TRADE_BY_ITEM: Dictionary[StringName, StringName] = {
	&"espada_curta": &"weapon",
	&"broquel": &"weapon",
	&"clava": &"weapon",
	&"lanca": &"weapon",
	&"tidewake": &"weapon",
	&"adaga": &"weapon",
	&"machado": &"weapon",
	&"maca": &"weapon",
	&"espada_longa": &"weapon",
	&"elmo_ferro": &"metal",
	&"peitoral_ferro": &"metal",
	&"manoplas_ferro": &"metal",
	&"grevas_ferro": &"metal",
	&"capuz": &"cloth",
	&"gibao": &"cloth",
	&"luvas_couro": &"cloth",
	&"botas_couro": &"cloth",
	&"sobretudo_couro": &"cloth",
	&"sobretudo_preto": &"cloth",
	&"boar_tusk": &"bone",
	&"chain_iron": &"metal",
	&"slime_jelly": &"reagent",
	&"wolf_pelt": &"hide",
	&"goblin_charm": &"magic",
	&"bread": &"food",
	&"roast_meat": &"food",
	&"boar_meat": &"food",
	&"roasted_boar_meat": &"food",
	&"stew": &"food",
	&"bandage": &"medicine",
	&"stamina_potion": &"potion",
	&"health_potion": &"potion",
	&"mana_potion": &"magic",
	&"mana_crystal": &"magic",
	&"colar_presa": &"magic",
	&"colar_lua": &"magic",
	&"colar_lago": &"magic",
	&"anel_corredor": &"magic",
	&"anel_vigia": &"magic",
	&"anel_rei": &"magic",
}

static var _voices: Dictionary[String, AudioStream] = {}


static func stock_of(shop: Shop) -> Array[StringName]:
	var stock: Array[StringName] = []

	stock.assign(SHOPS[shop]["stock"])

	return stock


## A loja compra o item? Só o da categoria dela (a peça sorteada pela categoria do tipo).
static func buys(shop: Shop, item: StringName) -> bool:
	var kind := GearRoll.kind_of(item)
	var piece: StringName = GearRoll.KeepSets.items.get(kind, {}).get("worn", kind)
	return SHOPS[shop]["buys"].has(TRADE_BY_ITEM.get(piece, &""))


## O clipe da fala do lojista, ou nulo se ainda não foi gerado.
static func voice_of(shop: Shop, line: Line) -> AudioStream:
	var path: String = VOICE_PATH % [SHOPS[shop]["voice"], LINE_NAMES[line]]

	if _voices.has(path):
		return _voices[path]

	var clip: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null

	_voices[path] = clip

	return clip
