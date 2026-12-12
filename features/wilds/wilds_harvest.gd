class_name WildsHarvest
extends RefCounted
## O que a destruição do jogador rende: a árvore que tomba dá madeira, a pedra que estoura dá pedra
## (itens em GatheredItems). Só conta o golpe dele (WildsFloraHit.is_by_player). O que um golpe
## rende vai somando e entra na bolsa de uma vez (flush), um aviso "+N" por item e não um por
## árvore, com teto de MAX_PER_STRIKE de cada item por golpe (a explosão derruba centenas).

const MAX_PER_STRIKE: int = 20
const ITEM_BY_SORT: Dictionary[WildsFloraBreaker.Sort, StringName] = {
	WildsFloraBreaker.Sort.TREE: &"wood",
	WildsFloraBreaker.Sort.STONE: &"stone",
}
## Tamanho (m) que vale uma unidade: a árvore de 8 m rende 2 de madeira, a de 16 m ou mais, 4.
const METERS_PER_UNIT_BY_SORT: Dictionary[WildsFloraBreaker.Sort, float] = {
	WildsFloraBreaker.Sort.TREE: 4.0,
	WildsFloraBreaker.Sort.STONE: 1.0,
}
const LIMITS_BY_SORT: Dictionary[WildsFloraBreaker.Sort, Vector2i] = {
	WildsFloraBreaker.Sort.TREE: Vector2i(2, 4),
	WildsFloraBreaker.Sort.STONE: Vector2i(1, 3),
}
## O pináculo de pedra rende mais que o matacão.
const BONUS_BY_KIND: Dictionary[WildsFlora.Kind, int] = {
	WildsFlora.Kind.SPIRE_TALL: 2,
	WildsFlora.Kind.SPIRE_TWIN: 2,
	WildsFlora.Kind.SPIRE_STUB: 1,
}

## Golpe -> item -> quanto já rendeu.
var _taken_by_hit: Dictionary[WildsFloraHit, Dictionary] = {}


## Quanto a planta rende (0 para as que não rendem nada: moita, relva, flor).
static func yield_of(kind: WildsFlora.Kind, placed: Transform3D) -> int:
	var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(kind)
	var limits: Vector2i = LIMITS_BY_SORT.get(sort, Vector2i.ZERO)
	var meters: float = WildsFloraDebris.height_of(kind, placed)
	var units: int = roundi(meters / METERS_PER_UNIT_BY_SORT.get(sort, 1.0))

	if limits == Vector2i.ZERO:
		return 0

	return clampi(units, limits.x, limits.y) + BONUS_BY_KIND.get(kind, 0)


## A planta em placed (no mundo) quebrou com hit: guarda o que ela rende.
func add(kind: WildsFlora.Kind, placed: Transform3D, hit: WildsFloraHit) -> void:
	var item: StringName = ITEM_BY_SORT.get(WildsFloraBreaker.sort_of(kind), &"")
	var taken: Dictionary

	if not hit.is_by_player or item == &"":
		return

	taken = _taken_by_hit.get_or_add(hit, {})
	taken[item] = mini(taken.get(item, 0) + yield_of(kind, placed), MAX_PER_STRIKE)


## O que já rendeu entra na bolsa do jogador.
func flush(tree: SceneTree) -> void:
	var taken: Array = _taken_by_hit.values()

	_taken_by_hit = {}
	taken.map(_give_all.bind(tree))


func is_empty() -> bool:
	return _taken_by_hit.is_empty()


func clear() -> void:
	_taken_by_hit.clear()


## Põe count de item na bolsa do jogador (sem bolsa na cena, não faz nada).
static func give(tree: SceneTree, item: StringName, count: int) -> void:
	var inventory: Inventory = tree.get_first_node_in_group(Inventory.GROUP) as Inventory

	if inventory != null and count > 0:
		inventory.pick_up(item, count)


static func _give_all(taken: Dictionary, tree: SceneTree) -> void:
	for item: StringName in taken:
		give(tree, item, taken[item])
