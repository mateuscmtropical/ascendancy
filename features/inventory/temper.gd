class_name Temper
extends RefCounted
## O reforço de arma do ferreiro com o ferro da Corrente (docs/review/andar1_completo.md, §11, Iron
## from the Sky). A arma reforçada é o id dela com "+N" ("espada_curta+2"): o inventário a guarda
## como qualquer item, e info_of monta o cartão a partir da arma lisa, como GearRoll faz com a roupa
## sorteada. Só bate mais forte: alcance, ritmo e peso ficam. O ferreiro só sabe temperar depois da
## missão; fica no arquivo do progresso. Preços e números: do Claude, dono não escolheu.

const MARK: String = "+"
const IRON: StringName = &"chain_iron"
const MOST: int = 3
const POWER_PER_LEVEL: float = 0.08
## Ferro e moedas para chegar a cada nível.
const COST: Dictionary[int, Vector2i] = {
	1: Vector2i(2, 60), 2: Vector2i(3, 140), 3: Vector2i(5, 280)
}
const VALUE_PER_LEVEL: int = 90
const SECTION: String = "smith"
const KEY: String = "temper"
const TEXT: String = " Chain iron runs along its edge."
const PLUS_CODE: int = 43
const ZERO_CODE: int = 48


static func is_known() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


static func learn() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the smith's craft to %s" % BossLedger.path)


static func level_of(item: StringName) -> int:
	var text: String = String(item)
	var length: int = text.length()

	if length < 3 or text.unicode_at(length - 2) != PLUS_CODE:
		return 0

	var digit: int = text.unicode_at(length - 1) - ZERO_CODE

	return digit if digit >= 1 and digit <= 9 else 0


## A arma lisa por baixo do reforço (o próprio id, se não tem).
static func plain(item: StringName) -> StringName:
	if level_of(item) == 0:
		return item

	return StringName(String(item).left(-2))


## A mesma arma um nível acima, ou vazio se não se reforça mais (ou nunca).
static func next(item: StringName) -> StringName:
	var level: int = level_of(item) + 1

	if level > MOST or not ItemCatalog.stats_of(item).has(ItemCatalog.Stat.POWER):
		return &""

	return StringName("%s%s%d" % [plain(item), MARK, level])


## Ferro (x) e moedas (y) do próximo nível.
static func cost_of(item: StringName) -> Vector2i:
	return COST.get(level_of(item) + 1, Vector2i.ZERO)


static func can_pay(inventory: Inventory, item: StringName) -> bool:
	var cost: Vector2i = cost_of(item)

	return (
		next(item) != &""
		and inventory.count_of(item) > 0
		and inventory.count_of(IRON) >= cost.x
		and inventory.coins >= cost.y
	)


## Troca a arma pela reforçada, na mesma mão em que estava. Falso se falta ferro ou moeda.
static func work(inventory: Inventory, item: StringName) -> bool:
	var better: StringName = next(item)
	var cost: Vector2i = cost_of(item)
	var hands: Array[ItemCatalog.Slot] = []

	if not can_pay(inventory, item):
		return false

	for hand: ItemCatalog.Slot in [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND]:
		if inventory.equipped_in(hand) == item:
			hands.append(hand)

	inventory.remove_item(IRON, cost.x)
	inventory.add_coins(-cost.y)
	inventory.add_item(better, 1)

	# Com uma cópia em cada mão, só a da direita vai à forja.
	if not hands.is_empty():
		inventory.equip(better, hands[0])

	inventory.remove_item(item, 1)

	return true


static func info_of(item: StringName) -> Dictionary:
	var level: int = level_of(item)
	var info: Dictionary = GearRoll.info_of(plain(item)).duplicate(true)

	if info.is_empty() or level > MOST or not info.get("stats", {}).has(ItemCatalog.Stat.POWER):
		return {}

	info["name"] = "%s %s%d" % [info["name"], MARK, level]
	info["text"] = String(info.get("text", "")) + TEXT
	info["value"] = int(info.get("value", 0)) + VALUE_PER_LEVEL * level
	info["stats"][ItemCatalog.Stat.POWER] *= 1.0 + POWER_PER_LEVEL * level

	return info
