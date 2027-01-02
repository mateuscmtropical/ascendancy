class_name Inventory
extends Node
## O que o jogador carrega: quantos de cada item (ItemCatalog), o que está equipado em cada lugar
## do corpo (as duas mãos, cabeça, corpo, mãos, pernas, colar e anel) e as moedas. Os bichos mortos
## pelo jogador chamam pick_up_loot pelo grupo, como o XP (o aviso de coleta ouve item_picked_up).
## WeaponHands e PlayerOutfit só mostram no corpo o que está equipado aqui; o jogador começa com
## a espada e o broquel equipados e sem roupa por cima (o dano de antes). Comprar e vender só
## mexem aqui (ShopScreen pede); usar um consumível devolve as barras pelo Vitals.

signal changed
signal equipment_changed
signal item_picked_up(item: StringName, count: int)
signal coins_changed(coins: int)
## A pick-up that did not fit in the bag (the toast says so).
signal pickup_refused(item: StringName)
## Comeu ou bebeu um (o chefe pune quem se cura no meio da luta).
signal item_used(item: StringName)

## How the bag lists a tab: by quality either way, by type (then quality) or by name.
enum Order { RAREST_FIRST, COMMONEST_FIRST, BY_TYPE, BY_NAME }

const GROUP: StringName = &"player_inventory"
## Bag rules as in Zelda Tears of the Kingdom (the owner's 13/12 decision: follow the references):
## weapons and apparel take one place each and a tab holds BAG_PLACES_BY_TAB of them (TotK ends
## with 20 weapon places); materials and food stack up to STACK_LIMIT each (TotK's 999). A piece can
## be locked (Genshin's lock): a locked piece is neither dropped nor sold. Claude's numbers, based
## on TotK; the owner did not pick them.
const BAG_PLACES_BY_TAB: Dictionary[ItemCatalog.Tab, int] = {
	ItemCatalog.Tab.WEAPONS: 20, ItemCatalog.Tab.APPAREL: 20
}
const STACK_LIMIT: int = 999

static var _catalog_order: Dictionary[StringName, int] = {}

@export var starting_items: Dictionary[StringName, int] = {&"espada_curta": 1, &"broquel": 1}
@export var starting_coins: int = 50
## As barras que o consumível enche (sem elas, nada se usa).
@export var vitals: Vitals

var coins: int = 0
## The "New" marks and the locks on the cards.
var marks: ItemMarks = ItemMarks.new()

var _counts: Dictionary[StringName, int] = {}
var _worn: WornGear = WornGear.new()


func _ready() -> void:
	add_to_group(GROUP)
	marks.changed.connect(changed.emit)
	_counts.merge(starting_items)
	coins = starting_coins

	for item in starting_items:
		equip(item)

	# No corpo do jogador (irmãos CharacterModel, Vitals, UnarmedFighter), o que se veste vale.
	if get_parent().has_node(^"CharacterModel"):
		add_child(PlayerOutfit.new())


func add_item(item: StringName, count: int) -> void:
	if count_of(item) == 0:
		marks.mark_new(item)

	_counts[item] = _counts.get(item, 0) + count
	changed.emit()


## O que um bicho deixou: entra na bolsa e avisa a tela (o "+1" com som).
func pick_up(item: StringName, count: int) -> void:
	if not can_take(item, count):
		pickup_refused.emit(item)

		return

	add_item(item, count)
	item_picked_up.emit(item, count)


## O que o bicho da espécie deixa ao cair (CreatureLoot): o material, às vezes o extra raro e uma
## roupa sorteada. Os sorteios saem da semente que o bicho tira do gerador dele (a mesma semente,
## o mesmo saque); burned diz que o golpe final foi de fogo (a carne já sai assada).
func pick_up_loot(
	species: Creature.Species, seed: int, burned: bool = false, role: String = ""
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	rng.seed = seed

	for item in CreatureLoot.drops_of(species, rng, burned, role):
		pick_up(item, 1)


## Tira até count do item; o último que sai, se estava equipado, sai da mão.
func remove_item(item: StringName, count: int) -> void:
	var left: int = count_of(item) - count

	if left > 0:
		_counts[item] = left

		# one of two copies gone, both in the hands: the left hand is left empty
		if _worn.count_of(item) > left:
			unequip(item, ItemCatalog.Slot.OFF_HAND)

		changed.emit()

		return

	_counts.erase(item)
	marks.forget(item)
	unequip(item)
	changed.emit()


func count_of(item: StringName) -> int:
	return _counts.get(item, 0)


func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)


## Compra count pelo preço de cada um, se as moedas pagam o total.
func buy(item: StringName, price: int, count: int = 1) -> bool:
	if count <= 0 or price * count > coins or not can_take(item, count):
		return false

	add_coins(-price * count)
	add_item(item, count)

	return true


## Vende count pelo preço de cada um, se sobram tantos fora da mão.
func sell(item: StringName, price: int, count: int = 1) -> bool:
	if count <= 0 or sellable_count(item) < count:
		return false

	remove_item(item, count)
	add_coins(price * count)

	return true


## Quantos a loja pode levar: o equipado fica (no Genshin, a arma em uso não vai à venda).
func sellable_count(item: StringName) -> int:
	if marks.is_locked(item):
		return 0

	return count_of(item) - _worn.count_of(item)


## There is room for count more of item: a free place in its tab for a new piece, or room in the
## stack.
func can_take(item: StringName, count: int) -> bool:
	var tab: ItemCatalog.Tab = ItemCatalog.info(item)["tab"]

	if not BAG_PLACES_BY_TAB.has(tab):
		return count_of(item) + count <= STACK_LIMIT

	if count_of(item) > 0:
		return true

	var used: int = 0
	var limit: int = BAG_PLACES_BY_TAB[tab]

	for owned in _counts:
		if ItemCatalog.info(owned)["tab"] == tab:
			used += 1

			if used >= limit:
				return false

	return true


func can_use(item: StringName) -> bool:
	return vitals != null and count_of(item) > 0 and not ItemCatalog.restores_of(item).is_empty()


## Come ou bebe um: devolve as barras que o item enche e o gasta.
## seconds > 0: a barra enche aos poucos nesse tempo (o gesto de comer da roda de itens).
func use_item(item: StringName, seconds: float = 0.0) -> void:
	var restores: Dictionary = ItemCatalog.restores_of(item)

	if not can_use(item):
		return

	for pool: Vitals.Pool in restores:
		var amount: float = HeroLevel.restored(vitals, pool, restores[pool])

		if seconds > 0.0:
			_restore_over(pool, amount, seconds)
		else:
			vitals.restore(pool, amount)

	remove_item(item, 1)
	item_used.emit(item)


func _restore_over(pool: Vitals.Pool, amount: float, seconds: float) -> void:
	var given: Array[float] = [0.0]
	var fill: Callable = func(total: float) -> void:
		vitals.restore(pool, total - given[0])
		given[0] = total

	create_tween().tween_method(fill, 0.0, amount, seconds)


## Equipa o item no lugar dele, trocando o que já estava lá; uma arma também vai na mão esquerda
## (hand = OFF_HAND, WornGear). Não faz nada se não se equipa ou se o jogador não o tem.
func equip(item: StringName, hand: ItemCatalog.Slot = ItemCatalog.Slot.NONE) -> void:
	var slot: ItemCatalog.Slot = (
		hand if hand != ItemCatalog.Slot.NONE else ItemCatalog.slot_of(item)
	)

	if not can_equip(item) or not WornGear.fits(item, slot):
		return

	_worn.put(item, slot, count_of(item))
	# Putting it on is looking at it: no "New" mark on what the hero wears.
	marks.mark_seen(item)
	equipment_changed.emit()


## Tira o item: de onde estiver, ou só de uma das mãos.
func unequip(item: StringName, hand: ItemCatalog.Slot = ItemCatalog.Slot.NONE) -> void:
	var slots: Array = ItemCatalog.Slot.values() if hand == ItemCatalog.Slot.NONE else [hand]
	var worn_in: Array = slots.filter(
		func(slot: ItemCatalog.Slot) -> bool: return item != &"" and _worn.item_in(slot) == item
	)

	if worn_in.is_empty():
		return

	worn_in.map(_worn.clear)
	equipment_changed.emit()


## Equipa o item, ou o tira se já está equipado; com uma mão pedida, só nela.
func toggle_equip(item: StringName, hand: ItemCatalog.Slot = ItemCatalog.Slot.NONE) -> void:
	var is_worn: bool = (
		is_equipped(item) if hand == ItemCatalog.Slot.NONE else equipped_in(hand) == item
	)

	if is_worn:
		unequip(item, hand)
	else:
		equip(item, hand)


func can_equip(item: StringName) -> bool:
	return ItemCatalog.slot_of(item) != ItemCatalog.Slot.NONE and count_of(item) > 0


func is_equipped(item: StringName) -> bool:
	return _worn.count_of(item) > 0


## A soma de um status em tudo o que está vestido e empunhado (defesa total, peso total).
func total_stat(stat: ItemCatalog.Stat) -> float:
	var total: float = 0.0

	for item in _worn.items():
		total += ItemCatalog.stats_of(item).get(stat, 0.0)

	return total


## O item equipado no lugar, ou vazio se não há nenhum.
func equipped_in(slot: ItemCatalog.Slot) -> StringName:
	return _worn.item_in(slot)


## The tab's items in order: by quality as Genshin sorts (rarest first, or commonest first; on equal
## quality the catalog's order), or by type or name with ties by quality (rarest first).
func items_in(tab: ItemCatalog.Tab, order: Order = Order.RAREST_FIRST) -> Array[StringName]:
	var items: Array[StringName] = []
	var catalog_order: Dictionary[StringName, int] = _order_table()
	var by_item: Dictionary[StringName, Dictionary] = {}

	for item in _counts:
		var info: Dictionary = ItemCatalog.info(item)
		if info["tab"] == tab:
			items.append(item)
			by_item[item] = info

	items.sort_custom(_comes_first.bind(order != Order.COMMONEST_FIRST, catalog_order, by_item))

	if order in [Order.BY_TYPE, Order.BY_NAME]:
		var rank_by_item: Dictionary[StringName, int] = {}
		var key: StringName = &"type" if order == Order.BY_TYPE else &"name"

		for index in items.size():
			rank_by_item[items[index]] = index

		items.sort_custom(_comes_first_by.bind(key, rank_by_item, by_item))

	return items


static func _order_table() -> Dictionary[StringName, int]:
	if not _catalog_order.is_empty():
		return _catalog_order

	for item: StringName in (
		ItemCatalog.ITEMS.keys()
		+ GatheredItems.ITEMS.keys()
		+ GearRoll.KeepSets.items.keys()
		+ BossPrizes.ITEMS.keys()
		+ Jewels.ITEMS.keys()
	):
		_catalog_order[item] = _catalog_order.size()

	return _catalog_order


## Sorts by the item's words under key; equal words keep the order the list already has.
func _comes_first_by(
	first: StringName,
	second: StringName,
	key: StringName,
	rank_by_item: Dictionary[StringName, int],
	by_item: Dictionary[StringName, Dictionary],
) -> bool:
	var first_words: String = by_item[first][key]
	var second_words: String = by_item[second][key]

	if first_words == second_words:
		return rank_by_item[first] < rank_by_item[second]

	return first_words.naturalnocasecmp_to(second_words) < 0


func _comes_first(
	first: StringName,
	second: StringName,
	rarest_first: bool,
	catalog_order: Dictionary[StringName, int],
	by_item: Dictionary[StringName, Dictionary],
) -> bool:
	var first_rarity: int = by_item[first]["rarity"]
	var second_rarity: int = by_item[second]["rarity"]

	if first_rarity == second_rarity:
		return catalog_order[GearRoll.kind_of(first)] < catalog_order[GearRoll.kind_of(second)]

	return first_rarity > second_rarity if rarest_first else first_rarity < second_rarity
