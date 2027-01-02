class_name GearRoll
## Cada roupa tem a raridade do catálogo. A origem pesa a escolha entre tipos
## disponíveis, e o último campo do id guarda a defesa dentro da faixa.
## O formato tipo~estrelas~sorteio continua legível para partidas antigas.

## De onde a peça cai: bicho comum, ladrão (goblin, bandido) ou chefe.
enum Source { MOB, THIEF, BOSS }

const KeepSets = preload("res://features/inventory/keep_sets.gd")
const SEPARATOR: String = "~"
## Faixa da defesa sorteada para cada número de estrelas, igual em qualquer lugar do corpo.
const DEFENSE_BY_TIER: Dictionary[int, Vector2] = {
	1: Vector2(2.0, 6.0),
	2: Vector2(6.0, 12.0),
	3: Vector2(12.0, 20.0),
	4: Vector2(20.0, 30.0),
	5: Vector2(30.0, 42.0),
}
## Valor em moedas da peça sorteada (a loja paga a metade).
const VALUE_BY_TIER: Dictionary[int, int] = {1: 40, 2: 100, 3: 220, 4: 400, 5: 650}
const SOURCE_BY_SPECIES: Dictionary[Creature.Species, Source] = {
	Creature.Species.BOAR: Source.MOB,
	Creature.Species.SLIME: Source.MOB,
	Creature.Species.SLIME_BRUTE: Source.MOB,
	Creature.Species.WOLF: Source.MOB,
	Creature.Species.GOBLIN_RAGGED: Source.THIEF,
	Creature.Species.GOBLIN: Source.THIEF,
	Creature.Species.BANDIT: Source.THIEF,
	Creature.Species.COW: Source.MOB,
	Creature.Species.HORSE: Source.MOB,
	Creature.Species.PIG: Source.MOB,
	Creature.Species.ZEBRA: Source.MOB,
	Creature.Species.LIVING_ARMOR: Source.THIEF,
	Creature.Species.THRESHER: Source.THIEF,
	Creature.Species.LINKMITE: Source.MOB,
	Creature.Species.SHELLTICK: Source.MOB,
	Creature.Species.LOCKJAW: Source.THIEF,
	Creature.Species.GLOAMWING: Source.MOB,
	Creature.Species.BRINEBELL: Source.MOB,
	Creature.Species.DELVEMAW: Source.MOB,
	Creature.Species.HOARSKULL: Source.MOB,
	Creature.Species.MURKCAP: Source.MOB,
	Creature.Species.BANDIT_CHIEF: Source.THIEF,
}
## Chance de roupa e pesos por faixa (só entram faixas com peças).
const DROPS: Dictionary[Source, Dictionary] = {
	Source.MOB: {"chance": 0.08, "tiers": [60.0, 30.0, 9.0, 1.0, 0.0]},
	Source.THIEF: {"chance": 0.2, "tiers": [25.0, 35.0, 27.0, 10.0, 3.0]},
	Source.BOSS:
	{"chance": 1.0, "tiers": [0.0, 0.0, 0.0, 60.0, 40.0], "kinds": [&"sobretudo_preto"]},
}

static var _info_by_item: Dictionary[StringName, Dictionary] = {}
static var _kind_by_item: Dictionary[StringName, StringName] = {}


## A peça que o bicho da espécie deixa, ou vazio. Todos os sorteios saem de rng.
static func drop_for(species: Creature.Species, rng: RandomNumberGenerator) -> StringName:
	return drop_from(SOURCE_BY_SPECIES[species], rng)


static func drop_from(source: Source, rng: RandomNumberGenerator) -> StringName:
	var table: Dictionary = DROPS[source]
	if rng.randf() >= table["chance"]:
		return &""

	var kinds: Array = table.get("kinds", wearable_kinds())
	var weights := PackedFloat32Array(table["tiers"])
	var by_tier := {}
	for kind: StringName in kinds:
		var tier: int = ItemCatalog.ITEMS[kind]["rarity"]
		if not by_tier.has(tier):
			by_tier[tier] = []
		by_tier[tier].append(kind)
	for i in weights.size():
		if not by_tier.has(i + 1):
			weights[i] = 0
	var tier := 1 + rng.rand_weighted(weights)
	var pool: Array = by_tier[tier]
	return rolled(pool[rng.randi_range(0, pool.size() - 1)], tier, rng.randf())


## O segundo argumento continua aceito pelos baús antigos. Não muda o tipo.
static func rolled(kind: StringName, _tier: int, roll: float) -> StringName:
	if not ItemCatalog.ITEMS.has(kind) or ItemCatalog.ITEMS[kind]["tab"] != ItemCatalog.Tab.APPAREL:
		return kind
	var tier: int = ItemCatalog.ITEMS[kind]["rarity"]
	return StringName(
		SEPARATOR.join([kind, str(tier), str(roundi(clampf(roll, 0.0, 1.0) * 100.0))])
	)


## Preserva o percentil da defesa. A mesma peça nunca ocupa duas pilhas
## por causa de uma raridade antiga.
static func canonical(item: StringName) -> StringName:
	if not String(item).contains(SEPARATOR):
		return item
	var parts := String(item).split(SEPARATOR)
	if parts.size() != 3 or not parts[2].is_valid_int():
		return item
	var kind := StringName(parts[0])
	if ItemCatalog.ITEMS.get(kind, {}).get("tab") != ItemCatalog.Tab.APPAREL:
		return item
	return rolled(kind, 0, parts[2].to_int() / 100.0)


## Todas as roupas do catálogo.
static func wearable_kinds() -> Array[StringName]:
	return ItemCatalog.ITEMS.keys().filter(
		func(item: StringName) -> bool:
			return ItemCatalog.ITEMS[item]["tab"] == ItemCatalog.Tab.APPAREL
	)


## O tipo da peça (o próprio id, se não foi sorteada nem reforçada).
static func kind_of(item: StringName) -> StringName:
	if _kind_by_item.has(item):
		return _kind_by_item[item]

	var plain: StringName = Temper.plain(item)
	var text: String = String(plain)
	var split_at: int = text.find(SEPARATOR)
	var kind: StringName = plain if split_at < 0 else StringName(text.left(split_at))

	_kind_by_item[item] = kind

	return kind


## O cartão do item: o do catálogo, ou o da peça sorteada montado sobre o do tipo (vazio se não
## existe). Fica guardado: cada peça é montada uma vez só.
static func info_of(item: StringName) -> Dictionary:
	if ItemCatalog.ITEMS.has(item):
		return ItemCatalog.ITEMS[item]

	if GatheredItems.ITEMS.has(item):
		return GatheredItems.ITEMS[item]

	if Jewels.ITEMS.has(item):
		return Jewels.ITEMS[item]

	if KeepSets.items.has(item):
		return KeepSets.items[item]

	if BossPrizes.ITEMS.has(item):
		return BossPrizes.ITEMS[item]

	if not _info_by_item.has(item):
		_info_by_item[item] = (
			Temper.info_of(item) if Temper.level_of(item) > 0 else _rolled_info(item)
		)

	return _info_by_item[item]


static func _rolled_info(item: StringName) -> Dictionary:
	var parts: PackedStringArray = String(item).split(SEPARATOR)
	var base: Dictionary = ItemCatalog.ITEMS.get(StringName(parts[0]), {})
	if parts.size() != 3 or base.get("tab") != ItemCatalog.Tab.APPAREL:
		return {}
	if not DEFENSE_BY_TIER.has(parts[1].to_int()) or not parts[2].is_valid_int():
		return {}
	var info := base.duplicate(true)
	var tier: int = base["rarity"]
	var reach: Vector2 = DEFENSE_BY_TIER[tier]
	var roll := clampf(parts[2].to_float() / 100.0, 0.0, 1.0)
	info["stats"][ItemCatalog.Stat.DEFENSE] = roundf(lerpf(reach.x, reach.y, roll))
	info["value"] = VALUE_BY_TIER[tier]
	return info
