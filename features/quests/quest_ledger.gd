class_name QuestLedger
extends RefCounted
## As missões em disco, no mesmo arquivo dos chefes (BossLedger.path): de cada uma, o estado e
## quanto já se contou. Vão pelo nome, não pelo número: a ordem do catálogo pode mudar sem trocar as
## missões de quem já joga. Arquivo de antes desta seção: as missões começam abertas, menos as duas
## que deixaram prova de já entregues (o ferreiro que aprendeu, a pipa de ave).

const SECTION: String = "quests"
const STATE: String = "state"
const PROGRESS: String = "progress"


## Uma missão guardada.
class Entry:
	var state: QuestLog.State
	var progress: int

	func _init(of_state: QuestLog.State, counted: int) -> void:
		state = of_state
		progress = counted


static func save(book: Dictionary[QuestCatalog.Quest, Entry]) -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)

	for quest in book:
		(
			file
			. set_value(
				SECTION,
				QuestCatalog.Quest.find_key(quest),
				{
					STATE: QuestLog.State.find_key(book[quest].state),
					PROGRESS: book[quest].progress,
				}
			)
		)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the quests to %s" % BossLedger.path)


## O que está guardado. Missão que o jogo não conhece (mais) ou escrita errada fica de fora.
static func read() -> Dictionary[QuestCatalog.Quest, Entry]:
	var file: ConfigFile = ConfigFile.new()
	var book: Dictionary[QuestCatalog.Quest, Entry] = {}

	if file.load(BossLedger.path) != OK:
		return book

	if not file.has_section(SECTION):
		return _handed_in_before()

	for key in file.get_section_keys(SECTION):
		var kept: Variant = file.get_value(SECTION, key)

		if not QuestCatalog.Quest.has(key) or not kept is Dictionary:
			continue

		if QuestLog.State.has(kept.get(STATE)) and kept.get(PROGRESS) is int:
			book[QuestCatalog.Quest[key]] = Entry.new(
				QuestLog.State[kept[STATE]], maxi(kept[PROGRESS], 0)
			)

	return book


static func _handed_in_before() -> Dictionary[QuestCatalog.Quest, Entry]:
	var book: Dictionary[QuestCatalog.Quest, Entry] = {}

	if Temper.is_known():
		book[QuestCatalog.Quest.IRON] = _done(QuestCatalog.Quest.IRON)

	if GlasshavenKite.was_sewn():
		book[QuestCatalog.Quest.EGG] = _done(QuestCatalog.Quest.EGG)

	return book


static func _done(quest: QuestCatalog.Quest) -> Entry:
	return Entry.new(QuestLog.State.DONE, int(QuestCatalog.QUESTS[quest]["count"]))
