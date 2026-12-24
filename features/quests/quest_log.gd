class_name QuestLog
extends Node
## O caderno de missões do jogador: o estado de cada missão de QuestCatalog e quantos bichos já
## caíram. Creature._die chama count_kill (pelo grupo) quando o jogador derruba um bicho; quem pede
## (QuestGiver) aceita e recebe pela QuestDialog; o rastreador (QuestTracker) segue changed.

signal changed(quest: QuestCatalog.Quest)

enum State { OPEN, ACTIVE, READY, DONE }

const GROUP: StringName = &"quest_log"

var _state: Dictionary[QuestCatalog.Quest, State] = {}
var _progress: Dictionary[QuestCatalog.Quest, int] = {}
## As missões de fazer: quantas vezes já se fez o que cada uma pede (achieve).
var _deeds: Dictionary[QuestCatalog.Quest, int] = {}


func _ready() -> void:
	add_to_group(GROUP)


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

	_state[quest] = State.ACTIVE
	_progress[quest] = 0
	changed.emit(quest)

	for deed: int in _deeds.get(quest, 0):
		if state_of(quest) == State.ACTIVE:
			_advance(quest)


## O que a missão pede foi feito no mundo (acender o Pavio, um farol), aceita ou não: quem fez antes
## de pedirem volta com ela pronta.
func achieve(quest: QuestCatalog.Quest) -> void:
	if state_of(quest) == State.ACTIVE:
		_advance(quest)

	_deeds[quest] = _deeds.get(quest, 0) + 1


## Um bicho da espécie caiu pelas mãos do jogador: conta para toda missão aceita que o pede. fallen
## é o próprio bicho, para a missão que só vale um bando (QuestCatalog, "band").
func count_kill(species: Creature.Species, fallen: Node = null) -> void:
	for quest in running():
		if state_of(quest) == State.ACTIVE and QuestCatalog.counts(quest, species, fallen):
			_advance(quest)


## Entrega a missão pronta: moedas no bolso (Inventory) e XP (PlayerCombat).
func turn_in(quest: QuestCatalog.Quest) -> void:
	var data: Dictionary = QuestCatalog.QUESTS[quest]

	if state_of(quest) != State.READY:
		return

	_state[quest] = State.DONE
	get_tree().call_group(Inventory.GROUP, &"add_coins", int(data["coins"]))
	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", float(data["xp"]))
	changed.emit(quest)


func _advance(quest: QuestCatalog.Quest) -> void:
	_progress[quest] = progress_of(quest) + 1

	if progress_of(quest) >= int(QuestCatalog.QUESTS[quest]["count"]):
		_state[quest] = State.READY

	changed.emit(quest)


func _is_running(quest: QuestCatalog.Quest) -> bool:
	return state_of(quest) in [State.ACTIVE, State.READY]
