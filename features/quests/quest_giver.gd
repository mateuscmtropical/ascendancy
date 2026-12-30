class_name QuestGiver
extends Area3D
## Quem pede uma missão: com o jogador perto aparece "F: Talk" e a tecla interact abre a conversa
## (QuestDialog), como o balcão das lojas (ShopCounter). Sobre a cabeça, o sinal de sempre dos RPGs:
## "!" dourado com missão para oferecer, "?" dourado quando o jogador volta com ela pronta.

const PROMPT_ACTION: StringName = &"interact"
const REACH_RADIUS: float = 3.0
const PROMPT_HEIGHT: float = 2.25
const MARK_HEIGHT: float = 2.65
const MARK_GOLD: Color = Color("ffc93c")
## Só o corpo do jogador (camada 2) acende o aviso.
const PLAYER_LAYER: int = 2
const MARK_BY_STATE: Dictionary[QuestLog.State, String] = {
	QuestLog.State.OPEN: "!",
	QuestLog.State.ACTIVE: "",
	QuestLog.State.READY: "?",
	QuestLog.State.DONE: "",
}

var quest: QuestCatalog.Quest
var quest_log: QuestLog
var dialog: QuestDialog

var _players_near: int = 0
var _prompt: Label3D = Label3D.new()
var _mark: Label3D = Label3D.new()


func _init(given: QuestCatalog.Quest, log_of_quests: QuestLog, quest_dialog: QuestDialog) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()

	quest = given
	quest_log = log_of_quests
	dialog = quest_dialog
	name = &"QuestGiver"
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	monitorable = false
	sphere.radius = REACH_RADIUS
	shape.shape = sphere
	shape.position = Vector3.UP
	add_child(shape)
	_style(_prompt, 40, Color.WHITE, PROMPT_HEIGHT)
	_prompt.visible = false
	_style(_mark, 150, MARK_GOLD, MARK_HEIGHT)
	_mark.outline_modulate = Color("4a2f0c")


func _ready() -> void:
	set_process_unhandled_input(_players_near > 0)
	_prompt.text = (
		"%s\n%s" % [QuestCatalog.QUESTS[quest]["giver"], InputHints.prompt(PROMPT_ACTION, "Talk")]
	)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	quest_log.changed.connect(_on_quest_changed)
	_refresh_mark()


func _unhandled_input(event: InputEvent) -> void:
	if _players_near == 0 or dialog.visible or not event.is_action_pressed(PROMPT_ACTION):
		return

	get_viewport().set_input_as_handled()
	dialog.open_for(quest)


func mark() -> String:
	return _mark.text


func is_prompt_shown() -> bool:
	return _prompt.visible


func _style(label: Label3D, size: int, color: Color, height: float) -> void:
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = size
	label.outline_size = 12
	label.modulate = color
	label.pixel_size = 0.003
	label.position = Vector3.UP * height
	add_child(label)


func _refresh_mark() -> void:
	_mark.text = MARK_BY_STATE[quest_log.state_of(quest)]


func _on_quest_changed(changed_quest: QuestCatalog.Quest) -> void:
	if changed_quest == quest:
		_refresh_mark()


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_players_near += 1
		set_process_unhandled_input(true)
		_prompt.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		_players_near = maxi(_players_near - 1, 0)
		set_process_unhandled_input(_players_near > 0)
		_prompt.visible = _players_near > 0
