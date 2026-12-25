class_name BossLedger
extends RefCounted
## Os chefes já vencidos, guardados em disco, em duas listas: os vencidos agora (defeated: não
## voltam) e os que já pagaram alguma vez (earned: o prêmio deles, com a chave do andar, volta para
## a bolsa quando o jogo abre, give_back). Isso só vale para o progresso de antes de a bolsa ser
## guardada (HeroLedger): com ela no disco, só a chave do andar é garantida (give_key_back).
## "Restaurar mundo" tira o chefe só dos vencidos (forget): ele volta e, vencido de novo, paga de
## novo (dono, 21/12).

const SECTION: String = "floor_1"
const DEFEATED: String = "defeated"
const EARNED: String = "earned"

## Os testes trocam o caminho: nunca mexem no progresso de quem joga nesta máquina.
static var path: String = "user://progress.cfg"


static func is_defeated(boss_id: StringName) -> bool:
	return String(boss_id) in defeated()


static func defeated() -> PackedStringArray:
	return _list(DEFEATED)


## Os chefes que já pagaram alguma vez. Arquivo de antes desta lista: são os vencidos.
static func earned() -> PackedStringArray:
	var file: ConfigFile = ConfigFile.new()

	if file.load(path) != OK:
		return PackedStringArray()

	return file.get_value(SECTION, EARNED, file.get_value(SECTION, DEFEATED, PackedStringArray()))


## Anota o chefe como vencido (e como já pago). Falso se já estava vencido: o prêmio sai uma vez.
static func record(boss_id: StringName) -> bool:
	var names: PackedStringArray = defeated()
	var paid: PackedStringArray = earned()

	if String(boss_id) in names:
		return false

	names.append(String(boss_id))

	if not String(boss_id) in paid:
		paid.append(String(boss_id))

	_save({DEFEATED: names, EARNED: paid})

	return true


## Tira o chefe dos vencidos ("Restaurar mundo"): ele volta a lutar e a pagar. O que ele já deu
## continua em earned.
static func forget(boss_id: StringName) -> void:
	var names: PackedStringArray = defeated()

	if not String(boss_id) in names:
		return

	names.remove_at(names.find(String(boss_id)))
	_save({DEFEATED: names, EARNED: earned()})


## Põe o prêmio do chefe na bolsa, mesmo repetido (venceu de novo depois de restaurar o mundo); a
## chave do andar é uma só e já entra trancada (não se larga nem se vende). Entra mesmo com a bolsa
## cheia: prêmio de chefe não se perde. Devolve o que entrou de fato (a barra e o aviso mostram).
static func pay(boss_id: StringName, inventory: Inventory) -> Array[StringName]:
	var given: Array[StringName] = []

	for item in BossCatalog.rewards_of(boss_id):
		if _give(item, inventory):
			given.append(item)

	return given


## Devolve à bolsa o que os chefes que já pagaram deram em outra sessão (só o que falta nela).
static func give_back(inventory: Inventory) -> void:
	for boss_id in earned():
		_give_missing(StringName(boss_id), inventory)


## A chave do andar não se perde, mesmo com o jogo morto entre a vitória e a bolsa ir para o disco.
static func give_key_back(inventory: Inventory) -> void:
	for boss_id in earned():
		if BossCatalog.FLOOR_KEY in BossCatalog.rewards_of(StringName(boss_id)):
			_give(BossCatalog.FLOOR_KEY, inventory)


static func _list(key: String) -> PackedStringArray:
	var file: ConfigFile = ConfigFile.new()

	if file.load(path) != OK:
		return PackedStringArray()

	return file.get_value(SECTION, key, PackedStringArray())


static func _save(lists: Dictionary) -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(path)

	for key: String in lists:
		file.set_value(SECTION, key, lists[key])

	# Sem disco o prêmio sai mesmo assim (a luta foi ganha); só a lembrança se perde.
	if file.save(path) != OK:
		push_error("Could not save the defeated bosses to %s" % path)


static func _give_missing(boss_id: StringName, inventory: Inventory) -> void:
	var missing: Array[StringName] = BossCatalog.rewards_of(boss_id).filter(
		func(item: StringName) -> bool: return inventory.count_of(item) == 0
	)

	for item in missing:
		_give(item, inventory)


## Põe um na bolsa; falso se não entrou (a chave do andar que ele já tem).
static func _give(item: StringName, inventory: Inventory) -> bool:
	if item == BossCatalog.FLOOR_KEY and inventory.count_of(item) > 0:
		return false

	inventory.add_item(item, 1)

	if item == BossCatalog.FLOOR_KEY:
		inventory.marks.toggle_lock(item)

	return true
