class_name DungeonSwitch
extends Area3D
## Um ponto de uso único da masmorra (alavanca, baú): com o herói perto mostra o aviso, e a tecla de
## interagir o usa. Usado, cala.

signal used

const PLAYER_LAYER: int = 2
const PROMPT_PIXEL: float = 0.003
## De mais perto que isto (m, vezes prompt_size) o aviso não se mostra: com a câmera entre ele e o
## herói, na luta à porta do castelo, a letra tomava a tela.
const PROMPT_NEAREST: float = 1.5

var is_used: bool = false

var _heroes_near: int = 0
var _what: String = ""
var _prompt: Label3D = Label3D.new()


## prompt_size: quantas vezes maior que o comum é a letra do aviso.
static func make(
	what: String, reach: float, prompt_height: float, prompt_size: float = 1.0
) -> DungeonSwitch:
	var switch: DungeonSwitch = DungeonSwitch.new()

	switch._set_up(what, reach, prompt_height)
	switch._prompt.pixel_size = PROMPT_PIXEL * prompt_size
	switch._prompt.visibility_range_begin = PROMPT_NEAREST * prompt_size

	return switch


func _ready() -> void:
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 40
	_prompt.outline_size = 10
	_prompt.visible = false
	_say_what()
	add_child(_prompt)
	body_entered.connect(_count.bind(1))
	body_exited.connect(_count.bind(-1))


func _unhandled_input(event: InputEvent) -> void:
	if is_in_reach() and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		use()


## O herói alcança e ainda há o que usar.
func is_in_reach() -> bool:
	return _heroes_near > 0 and not is_used


func use() -> void:
	if is_used:
		return

	is_used = true
	_prompt.visible = false
	used.emit()


## Pronto para usar de novo (o "Restore world" do painel admin).
func say(what: String) -> void:
	_prompt.text = what


## Cala por enquanto, sem ter sido usado (reset volta a oferecer).
func hush() -> void:
	is_used = true
	_prompt.visible = false


func reset() -> void:
	is_used = false
	_prompt.visible = is_in_reach()


## It did not work yet: the prompt says why for `seconds`, and it can be tried again.
func refuse(why: String, seconds: float) -> void:
	reset()
	_prompt.text = why
	get_tree().create_timer(seconds).timeout.connect(_say_what)


func _set_up(what: String, reach: float, prompt_height: float) -> void:
	var solid: CollisionShape3D = CollisionShape3D.new()
	var ball: SphereShape3D = SphereShape3D.new()

	ball.radius = reach
	solid.shape = ball
	solid.position.y = 1.0
	_what = what
	_prompt.position.y = prompt_height
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	add_child(solid)


func _say_what() -> void:
	_prompt.text = InputHints.prompt(&"interact", _what)


func _count(_hero: Node3D, change: int) -> void:
	_heroes_near = maxi(_heroes_near + change, 0)
	_prompt.visible = is_in_reach()
