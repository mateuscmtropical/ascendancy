class_name Inventory
extends Node
## O que o jogador carrega: quantos de cada item (ItemCatalog), o que está equipado em cada lugar
## do corpo (as duas mãos, cabeça, corpo, capa, mãos e pernas) e as moedas. Os bichos mortos pelo
## jogador chamam pick_up_loot pelo grupo, como o XP (o aviso de coleta ouve item_picked_up).
## WeaponHands e PlayerOutfit só mostram no corpo o que está equipado aqui; o jogador começa com
## a espada e o broquel equipados e sem roupa por cima (o dano de antes). Comprar e vender só
## mexem aqui (ShopScreen pede); usar um consumível devolve as barras pelo Vitals.

signal changed
signal equipment_changed
signal item_picked_up(item: StringName, count: int)
signal coins_changed(coins: int)
## A pick-up that did not fit in the bag (the toast says so).
signal pickup_refused(item: StringName)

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

## How the bag lists a tab: by quality either way, by type (then quality) or by name.
enum Order { RAREST_FIRST, COMMONEST_FIRST, BY_TYPE, BY_NAME }

@export var starting_items: Dictionary[StringName, int] = {&"espada_curta": 1, &"broquel": 1}
@export var starting_coins: int = 50
## As barras que o consumível enche (sem elas, nada se usa).
@export var vitals: Vitals

var coins: int = 0

var _counts: Dictionary[StringName, int] = {}
var _equipped: Dictionary[ItemCatalog.Slot, StringName] = {}
## Items that came into the bag and were not looked at yet (the "New" mark on the card).
var _unseen: Dictionary[StringName, bool] = {}
var _locked: Dictionary[StringName, bool] = {}


func _ready() -> void:
	add_to_group(GROUP)
	_counts.merge(starting_items)
	coins = starting_coins

	for item in starting_items:
		equip(item)

	# No corpo do jogador (irmãos CharacterModel, Vitals, UnarmedFighter), o que se veste vale.
	if get_parent().has_node(^"CharacterModel"):
		add_child(PlayerOutfit.new())


func add_item(item: StringName, count: int) -> void:
	if count_of(item) == 0:
		_unseen[item] = true

	_counts[item] = _counts.get(item, 0) + count
	changed.emit()


## The item came in and was not looked at in the bag yet.
func is_new(item: StringName) -> bool:
	return _unseen.has(item)


## The player looked at the item: its "New" mark goes (no changed signal: nothing else moves).
func mark_seen(item: StringName) -> void:
	_unseen.erase(item)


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
func pick_up_loot(species: Creature.Species, seed: int, burned: bool = false) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	rng.seed = seed

	for item in CreatureLoot.drops_of(species, rng, burned):
		pick_up(item, 1)


## Tira até count do item; o último que sai, se estava equipado, sai da mão.
func remove_item(item: StringName, count: int) -> void:
	var left: int = count_of(item) - count

	if left > 0:
		_counts[item] = left
		changed.emit()

		return

	_counts.erase(item)
	_unseen.erase(item)
	_locked.erase(item)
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
	if is_locked(item):
		return 0

	return count_of(item) - (1 if is_equipped(item) else 0)


## There is room for count more of item: a free place in its tab for a new piece, or room in the
## stack.
func can_take(item: StringName, count: int) -> bool:
	var tab: ItemCatalog.Tab = ItemCatalog.info(item)["tab"]

	if not BAG_PLACES_BY_TAB.has(tab):
		return count_of(item) + count <= STACK_LIMIT

	return count_of(item) > 0 or places_used(tab) < BAG_PLACES_BY_TAB[tab]


## How many places of tab are taken (one per kind of item in it).
func places_used(tab: ItemCatalog.Tab) -> int:
	return items_in(tab).size()


## The tab's limit ("6 / 20" in the screen); 0 for a tab without places (stacks only).
static func places_of(tab: ItemCatalog.Tab) -> int:
	return BAG_PLACES_BY_TAB.get(tab, 0)


func is_locked(item: StringName) -> bool:
	return _locked.has(item)


## Locks the item, or frees it.
func toggle_lock(item: StringName) -> void:
	if is_locked(item):
		_locked.erase(item)
	elif count_of(item) > 0:
		_locked[item] = true

	changed.emit()


## Throws one away (TotK drops it, Elden Ring discards it); never a locked one. True if it went.
func discard(item: StringName) -> bool:
	if is_locked(item) or count_of(item) <= 0:
		return false

	remove_item(item, 1)

	return true


func can_use(item: StringName) -> bool:
	return vitals != null and count_of(item) > 0 and not ItemCatalog.restores_of(item).is_empty()


## Come ou bebe um: devolve as barras que o item enche e o gasta.
## seconds > 0: a barra enche aos poucos nesse tempo (o gesto de comer da roda de itens).
func use_item(item: StringName, seconds: float = 0.0) -> void:
	var restores: Dictionary = ItemCatalog.restores_of(item)

	if not can_use(item):
		return

	for pool in restores:
		if seconds > 0.0:
			_restore_over(pool, restores[pool], seconds)
		else:
			vitals.restore(pool, restores[pool])

	remove_item(item, 1)


func _restore_over(pool: Vitals.Pool, amount: float, seconds: float) -> void:
	var given: Array[float] = [0.0]
	var fill: Callable = func(total: float) -> void:
		vitals.restore(pool, total - given[0])
		given[0] = total

	create_tween().tween_method(fill, 0.0, amount, seconds)


## Equipa o item no lugar dele, trocando o que já estava lá. Não faz nada se não se equipa ou se
## o jogador não o tem.
func equip(item: StringName) -> void:
	if not can_equip(item):
		return

	_equipped[ItemCatalog.slot_of(item)] = item
	# Putting it on is looking at it: no "New" mark on what the hero wears.
	_unseen.erase(item)
	equipment_changed.emit()


func unequip(item: StringName) -> void:
	if not is_equipped(item):
		return

	_equipped.erase(ItemCatalog.slot_of(item))
	equipment_changed.emit()


## Equipa o item, ou o tira se já está equipado.
func toggle_equip(item: StringName) -> void:
	if is_equipped(item):
		unequip(item)
	else:
		equip(item)


func can_equip(item: StringName) -> bool:
	return ItemCatalog.slot_of(item) != ItemCatalog.Slot.NONE and count_of(item) > 0


func is_equipped(item: StringName) -> bool:
	return item != &"" and _equipped.get(ItemCatalog.slot_of(item), &"") == item


## A soma de um status em tudo o que está vestido e empunhado (defesa total, peso total).
func total_stat(stat: ItemCatalog.Stat) -> float:
	var total: float = 0.0

	for item in _equipped.values():
		total += ItemCatalog.stats_of(item).get(stat, 0.0)

	return total


## O item equipado no lugar, ou vazio se não há nenhum.
func equipped_in(slot: ItemCatalog.Slot) -> StringName:
	return _equipped.get(slot, &"")


## Os itens da aba pela qualidade, como o Genshin ordena: a raridade maior primeiro (ou a menor, com
## rarest_first falso); na mesma raridade vale a ordem do catálogo.
func items_in(tab: ItemCatalog.Tab, rarest_first: bool = true) -> Array[StringName]:
	return items_ordered(tab, Order.RAREST_FIRST if rarest_first else Order.COMMONEST_FIRST)


## The tab's items in order: type and name sort by their words, ties by quality (rarest first).
func items_ordered(tab: ItemCatalog.Tab, order: Order) -> Array[StringName]:
	var items: Array[StringName] = []
	var catalog_order: Dictionary[StringName, int] = {}

	for item in ItemCatalog.ITEMS:
		catalog_order[item] = catalog_order.size()

	for item in GatheredItems.ITEMS:
		catalog_order[item] = catalog_order.size()

	for item in _counts:
		if ItemCatalog.info(item)["tab"] == tab:
			items.append(item)

	items.sort_custom(_comes_first.bind(order != Order.COMMONEST_FIRST, catalog_order))

	if order in [Order.BY_TYPE, Order.BY_NAME]:
		var by_quality: Array[StringName] = items.duplicate()
		var key: StringName = &"type" if order == Order.BY_TYPE else &"name"

		items.sort_custom(_comes_first_by.bind(key, by_quality))

	return items


## Sorts by the item's words under key; equal words keep the order the list already has.
func _comes_first_by(
	first: StringName, second: StringName, key: StringName, before: Array[StringName]
) -> bool:
	var first_words: String = ItemCatalog.info(first)[key]
	var second_words: String = ItemCatalog.info(second)[key]

	if first_words == second_words:
		return before.find(first) < before.find(second)

	return first_words.naturalnocasecmp_to(second_words) < 0


func _comes_first(
	first: StringName,
	second: StringName,
	rarest_first: bool,
	catalog_order: Dictionary[StringName, int],
) -> bool:
	var first_rarity: int = ItemCatalog.info(first)["rarity"]
	var second_rarity: int = ItemCatalog.info(second)["rarity"]

	if first_rarity == second_rarity:
		return catalog_order[GearRoll.kind_of(first)] < catalog_order[GearRoll.kind_of(second)]

	return first_rarity > second_rarity if rarest_first else first_rarity < second_rarity
