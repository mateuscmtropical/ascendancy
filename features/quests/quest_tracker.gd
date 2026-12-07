class_name QuestTracker
extends CanvasLayer
## O rastreador no canto de cima à direita, como o de Witcher 3 e Skyrim: cada missão aceita com o
## objetivo e o placar; pronta, diz a quem voltar. Some sem missão em andamento. Só muda quando o
## caderno (QuestLog) avisa, nada por quadro.

const TOP_RIGHT_MARGIN: Vector2 = Vector2(40.0, 120.0)
const WIDTH: float = 460.0
const TITLE_GOLD: Color = Color("ffc93c")
const READY_GREEN: Color = Color("8fe07a")

var quest_log: QuestLog

var _list: VBoxContainer = VBoxContainer.new()


func _init(log_of_quests: QuestLog) -> void:
	quest_log = log_of_quests


func _ready() -> void:
	layer = 5
	_list.add_theme_constant_override(&"separation", 10)
	_list.custom_minimum_size = Vector2(WIDTH, 0.0)
	add_child(_list)
	quest_log.changed.connect(_on_changed)
	get_viewport().size_changed.connect(_fit)
	refresh()


## Uma linha de texto por missão em andamento (para os testes).
func lines() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()

	for label in _list.get_children():
		texts.append((label as Label).text)

	return texts


func refresh() -> void:
	for label in _list.get_children():
		_list.remove_child(label)
		label.queue_free()

	for quest in quest_log.running():
		_list.add_child(_title_of(quest))
		_list.add_child(_goal_of(quest))

	_list.visible = _list.get_child_count() > 0
	_fit()


func _title_of(quest: QuestCatalog.Quest) -> Label:
	var label: Label = InventoryStyle.label(
		QuestCatalog.QUESTS[quest]["title"], 26, TITLE_GOLD, 900
	)

	label.add_theme_constant_override(&"outline_size", 8)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))

	return label


func _goal_of(quest: QuestCatalog.Quest) -> Label:
	var data: Dictionary = QuestCatalog.QUESTS[quest]
	var is_ready: bool = quest_log.state_of(quest) == QuestLog.State.READY
	var text: String = (
		"Return to %s" % data["giver"]
		if is_ready
		else "%s  %d/%d" % [data["goal"], quest_log.progress_of(quest), int(data["count"])]
	)
	var label: Label = InventoryStyle.label(
		text, 22, READY_GREEN if is_ready else InventoryStyle.BEIGE, 600
	)

	label.add_theme_constant_override(&"outline_size", 6)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))

	return label


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size

	_list.position = Vector2(screen.x - WIDTH - TOP_RIGHT_MARGIN.x, TOP_RIGHT_MARGIN.y)


func _on_changed(_quest: QuestCatalog.Quest) -> void:
	refresh()
