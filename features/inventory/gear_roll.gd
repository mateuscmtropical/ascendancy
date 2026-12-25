class_name GearRoll
## A roupa que cai de bicho vem com a raridade sorteada, e a proteção sai da raridade, não do tipo
## da peça (pedido do dono: tudo se veste; chapéu ou sobretudo podem proteger como placa).
## Como no Diablo e no Path of Exile, cada fonte tem a tabela dela: bicho comum quase sempre deixa
## peça comum, ladrão tem chance melhor e chefe garante as estrelas altas. Dentro das estrelas, a
## defesa é sorteada numa faixa (DEFENSE_BY_TIER), como a defesa base das armaduras do Diablo II.
## A peça sorteada é um id "<tipo>~<estrelas>~<sorteio 0-100>": o inventário a guarda e empilha como
## qualquer item, e info_of monta o cartão dela a partir do tipo (ItemCatalog.ITEMS). Os números e
## as fontes estão em docs/review/equipamento_referencias.md.

## De onde a peça cai: bicho comum, ladrão (goblin, bandido) ou chefe.
enum Source { MOB, THIEF, BOSS }

const SEPARATOR: String = "~"
## Faixa da defesa sorteada para cada número de estrelas, igual em qualquer lugar do corpo.
const DEFENSE_BY_TIER: Dictionary[int, Vector2] = {
	1: Vector2(2.0, 6.0),
	2: Vector2(6.0, 12.0),
	3: Vector2(12.0, 20.0),
	4: Vector2(20.0, 30.0),
	5: Vector2(30.0, 42.0),
}
## Vida e estamina a mais da peça crescem com as estrelas (relativo às estrelas do tipo na loja).
const BONUS_SCALE_BY_TIER: Dictionary[int, float] = {1: 1.0, 2: 1.5, 3: 2.0, 4: 3.0, 5: 4.0}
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
## Chance de cair uma peça a cada morte e o peso de cada número de estrelas (1 a 5). Sem "kinds",
## cai qualquer roupa do catálogo; o chefe deixa a peça própria dele (ainda não há chefe no andar 1:
## a entrada fica pronta para ele).
const DROPS: Dictionary[Source, Dictionary] = {
	Source.MOB: {"chance": 0.08, "tiers": [60.0, 30.0, 9.0, 1.0, 0.0]},
	Source.THIEF: {"chance": 0.2, "tiers": [25.0, 35.0, 27.0, 10.0, 3.0]},
	Source.BOSS:
	{"chance": 1.0, "tiers": [0.0, 0.0, 0.0, 60.0, 40.0], "kinds": [&"sobretudo_preto"]},
}
const ROLLED_STATS: Array[ItemCatalog.Stat] = [ItemCatalog.Stat.HEALTH, ItemCatalog.Stat.STAMINA]

static var _info_by_item: Dictionary[StringName, Dictionary] = {}
static var _kind_by_item: Dictionary[StringName, StringName] = {}


## A peça que o bicho da espécie deixa, ou vazio. Todos os sorteios saem de rng.
static func drop_for(species: Creature.Species, rng: RandomNumberGenerator) -> StringName:
	return drop_from(SOURCE_BY_SPECIES[species], rng)


static func drop_from(source: Source, rng: RandomNumberGenerator) -> StringName:
	var table: Dictionary = DROPS[source]
	var kinds: Array = table.get("kinds", wearable_kinds())

	if rng.randf() >= table["chance"]:
		return &""

	var kind: StringName = kinds[rng.randi_range(0, kinds.size() - 1)]
	var tier: int = 1 + rng.rand_weighted(PackedFloat32Array(table["tiers"]))

	return rolled(kind, tier, rng.randf())


## O id da peça do tipo com tantas estrelas e o sorteio (0 a 1) dentro da faixa de defesa.
static func rolled(kind: StringName, tier: int, roll: float) -> StringName:
	return StringName(
		SEPARATOR.join([kind, str(tier), str(roundi(clampf(roll, 0.0, 1.0) * 100.0))])
	)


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
	var tier: int = parts[1].to_int() if parts.size() == 3 else 0
	var info: Dictionary = base.duplicate(true)

	if base.is_empty() or not DEFENSE_BY_TIER.has(tier):
		return {}

	var reach: Vector2 = DEFENSE_BY_TIER[tier]
	var scale: float = BONUS_SCALE_BY_TIER[tier] / BONUS_SCALE_BY_TIER[base["rarity"]]
	var stats: Dictionary = info["stats"]

	stats[ItemCatalog.Stat.DEFENSE] = roundf(lerpf(reach.x, reach.y, parts[2].to_float() / 100.0))

	for stat in ROLLED_STATS:
		if stats.has(stat):
			stats[stat] = roundf(stats[stat] * scale)

	info["rarity"] = tier
	info["value"] = VALUE_BY_TIER[tier]

	return info
