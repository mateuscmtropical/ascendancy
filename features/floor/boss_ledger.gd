class_name BossLedger
extends RefCounted
## Os chefes já vencidos, guardados em disco: chefe vencido não volta, e o prêmio dele (com a chave
## do andar) volta para a bolsa quando o jogo abre (give_back). O jogo ainda não salva o resto do
## inventário, então só o que os chefes deram é garantido de uma sessão para a outra.
# ponytail: arquivo próprio só dos chefes; quando houver jogo salvo de verdade, isto entra nele.

const SECTION: String = "floor_1"
const DEFEATED: String = "defeated"

## Os testes trocam o caminho: nunca mexem no progresso de quem joga nesta máquina.
static var path: String = "user://progress.cfg"


static func is_defeated(boss_id: StringName) -> bool:
	return String(boss_id) in defeated()


static func defeated() -> PackedStringArray:
	var file: ConfigFile = ConfigFile.new()

	if file.load(path) != OK:
		return PackedStringArray()

	return file.get_value(SECTION, DEFEATED, PackedStringArray())


## Anota o chefe como vencido. Falso se já estava: o prêmio sai uma vez só.
static func record(boss_id: StringName) -> bool:
	var file: ConfigFile = ConfigFile.new()
	var names: PackedStringArray = defeated()

	if String(boss_id) in names:
		return false

	file.load(path)
	names.append(String(boss_id))
	file.set_value(SECTION, DEFEATED, names)

	# Sem disco o prêmio sai mesmo assim (a luta foi ganha); só a lembrança se perde.
	if file.save(path) != OK:
		push_error("Could not save the defeated bosses to %s" % path)

	return true


## Põe o prêmio do chefe na bolsa; a chave do andar já entra trancada (não se larga nem se vende).
## Entra mesmo com a bolsa cheia: prêmio de chefe não se perde.
static func pay(boss_id: StringName, inventory: Inventory) -> void:
	for item in BossCatalog.rewards_of(boss_id):
		if inventory.count_of(item) > 0:
			continue

		inventory.add_item(item, 1)

		if item == BossCatalog.FLOOR_KEY:
			inventory.marks.toggle_lock(item)


## Devolve à bolsa o que os chefes já vencidos deram em outra sessão.
static func give_back(inventory: Inventory) -> void:
	for boss_id in defeated():
		pay(StringName(boss_id), inventory)
