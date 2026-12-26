class_name QuestLog
extends Node
## O caderno de missões do jogador: o estado de cada missão de QuestCatalog e quantos bichos já
## caíram. Creature._die chama count_kill (pelo grupo) quando o jogador derruba um bicho; quem pede
## (QuestGiver) aceita e recebe pela QuestDialog; o rastreador (QuestTracker) segue changed.
## Aberto (open_book), ele começa de onde a última sessão parou e se guarda a cada mudança
## (QuestLedger); sem abrir, nada vai para o disco (testes, filmes, medições).

signal changed(quest: QuestCatalog.Quest)

enum State { OPEN, ACTIVE, READY, DONE }

const GROUP: StringName = &"quest_log"

var _state: Dictionary[QuestCatalog.Quest, State] = {}
var _progress: Dictionary[QuestCatalog.Quest, int] = {}
## As missões de fazer: quantas vezes já se fez o que cada uma pede (achieve).
var _deeds: Dictionary[QuestCatalog.Quest, int] = {}
var _bag: Inventory
var _is_kept: bool = false
var _is_batching_save: bool = false
var _has_pending_save: bool = false


func _ready() -> void:
	add_to_group(GROUP)


## Põe no caderno o que ficou guardado e passa a guardar. O que se fez no mundo é contado de novo a
## cada sessão por quem o lembra (achieve), antes ou depois disto: vale o maior dos dois, nunca a
## soma.
func open_book() -> void:
	var book: Dictionary[QuestCatalog.Quest, QuestLedger.Entry] = QuestLedger.read()
	var changed_on_open: bool = false

	if _is_kept:
		return

	for quest in book:
		_state[quest] = book[quest].state
		_progress[quest] = mini(book[quest].progress, int(QuestCatalog.QUESTS[quest]["count"]))

	for quest in running():
		var before_state: State = _state[quest]
		var before_progress: int = progress_of(quest)

		_count_deeds(quest)
		_count_gathered(quest)

		if _state[quest] != before_state or progress_of(quest) != before_progress:
			changed_on_open = true

	for quest in book:
		changed.emit(quest)

	_is_kept = true
	changed.connect(_keep.unbind(1))

	if changed_on_open:
		_keep()


func state_of(quest: QuestCatalog.Quest) -> State:
	return _state.get(quest, State.OPEN)


func progress_of(quest: QuestCatalog.Quest) -> int:
	return _progress.get(quest, 0)


## As missões aceitas e ainda não entregues, na ordem do catálogo.
func running() -> Array[QuestCatalog.Quest]:
	var quests: Array[QuestCatalog.Quest] = []

	quests.assign(QuestCatalog.QUESTS.keys().filter(_is_running))

	return quests


func accept(quest: QuestCatalog.Quest) -> void:
	if state_of(quest) != State.OPEN:
		return

	_is_batching_save = true
	_has_pending_save = false
	_state[quest] = State.ACTIVE
	_progress[quest] = 0
	changed.emit(quest)

	_count_gathered(quest)
	_count_deeds(quest)
	_is_batching_save = false

	if _has_pending_save:
		_has_pending_save = false
		_keep()


## O que a missão pede foi feito no mundo (acender o Pavio, um farol), aceita ou não: quem fez antes
## de pedirem volta com ela pronta.
func achieve(quest: QuestCatalog.Quest) -> void:
	_deeds[quest] = _deeds.get(quest, 0) + 1

	if state_of(quest) == State.ACTIVE:
		_count_deeds(quest)


## Um bicho da espécie caiu pelas mãos do jogador: conta para toda missão aceita que o pede. fallen
## é o próprio bicho, para a missão que só vale um bando (QuestCatalog, "band").
func count_kill(species: Creature.Species, fallen: Node = null) -> void:
	for quest in running():
		if state_of(quest) == State.ACTIVE and QuestCatalog.counts(quest, species, fallen):
			_advance(quest)


## A bolsa que as missões de juntar olham.
func watch(bag: Inventory) -> void:
	_bag = bag
	bag.changed.connect(_on_bag_changed)


func _on_bag_changed() -> void:
	for quest in running():
		_count_gathered(quest)


## O que se junta pode também se gastar: a missão pronta volta a aberta se o item saiu da bolsa.
func _count_gathered(quest: QuestCatalog.Quest) -> void:
	var data: Dictionary = QuestCatalog.QUESTS[quest]
	var held: int

	if _bag == null or not data.has("item"):
		return

	held = mini(_bag.count_of(data["item"]), int(data["count"]))

	if held == progress_of(quest):
		return

	_progress[quest] = held
	_state[quest] = State.READY if held >= int(data["count"]) else State.ACTIVE
	changed.emit(quest)


## Entrega a missão pronta: moedas no bolso (Inventory) e XP (PlayerCombat).
func turn_in(quest: QuestCatalog.Quest) -> void:
	var data: Dictionary = QuestCatalog.QUESTS[quest]

	if state_of(quest) != State.READY:
		return

	_state[quest] = State.DONE

	if data.has("item") and not data.has("keep") and _bag != null:
		_bag.remove_item(data["item"], int(data["count"]))

	if data.has("craft"):
		Temper.learn()

	get_tree().call_group(Inventory.GROUP, &"add_coins", int(data["coins"]))
	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", float(data["xp"]))
	changed.emit(quest)


func _advance(quest: QuestCatalog.Quest) -> void:
	_reach(quest, progress_of(quest) + 1)


func _count_deeds(quest: QuestCatalog.Quest) -> void:
	if _deeds.get(quest, 0) > progress_of(quest):
		_reach(quest, _deeds[quest])


func _reach(quest: QuestCatalog.Quest, count: int) -> void:
	var goal: int = int(QuestCatalog.QUESTS[quest]["count"])

	_progress[quest] = mini(count, goal)

	if count >= goal:
		_state[quest] = State.READY

	changed.emit(quest)


func _keep() -> void:
	if _is_batching_save:
		_has_pending_save = true

		return

	var book: Dictionary[QuestCatalog.Quest, QuestLedger.Entry] = {}

	for quest in _state:
		book[quest] = QuestLedger.Entry.new(_state[quest], progress_of(quest))

	QuestLedger.save(book)


func _is_running(quest: QuestCatalog.Quest) -> bool:
	return state_of(quest) in [State.ACTIVE, State.READY]
