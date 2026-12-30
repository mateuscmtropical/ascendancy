class_name RocTrust
extends RefCounted
## O que a Tower Roc lembra do herói: quantas vezes ele lhe deu carne crua. Fica no arquivo do
## progresso (BossLedger.path). Números do Claude; as três vezes são do plano do andar.

const SECTION: String = "tower_roc"
const MEALS: String = "meals"
const PRIZE: String = "nest_prize"
const ENOUGH: int = 3
const RAW: Array[StringName] = [&"boar_meat", &"raw_beef", &"raw_pork"]


static func meals() -> int:
	return _read(MEALS, 0)


static func is_friend() -> bool:
	return meals() >= ENOUGH


static func feed() -> void:
	_write(MEALS, mini(meals() + 1, ENOUGH))


## Quem mexe no ninho ou bate nela volta ao começo.
static func lose() -> void:
	_write(MEALS, 0)


static func took_prize() -> bool:
	return _read(PRIZE, false)


static func take_prize() -> void:
	_write(PRIZE, true)


## A primeira carne crua da bolsa, ou &"" se não há.
static func meat_in(inventory: Inventory) -> StringName:
	for item in RAW:
		if inventory != null and inventory.count_of(item) > 0:
			return item

	return &""


static func _read(key: String, missing: Variant) -> Variant:
	var file: ConfigFile = ConfigFile.new()

	return file.get_value(SECTION, key, missing) if file.load(BossLedger.path) == OK else missing


static func _write(key: String, value: Variant) -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, key, value)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_warning("o progresso da Tower Roc não foi gravado")
