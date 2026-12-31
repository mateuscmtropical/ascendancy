class_name ShopCounter
extends Area3D
## O balcão de um lojista: com o jogador perto, o aviso "F: Talk" aparece em cima da cabeça dele
## e a tecla interact abre a loja (ShopScreen), como a mula e a passagem secreta. Vai como filho do
## lojista, posto pelo hub (ShopCatalog diz quem atende cada loja).

const PROMPT_ACTION: StringName = &"interact"
## O lojista fica atrás do balcão: o alcance cobre o balcão e a frente dele.
const REACH_RADIUS: float = 3.2
const PROMPT_HEIGHT: float = 2.3
## Só o corpo do jogador (camada 2) acende o aviso.
const PLAYER_LAYER: int = 2

var shop: ShopCatalog.Shop
var screen: ShopScreen

var _players_near: int = 0
var _prompt: Label3D = Label3D.new()


func _init(counter_shop: ShopCatalog.Shop, shop_screen: ShopScreen) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()

	shop = counter_shop
	screen = shop_screen
	name = &"ShopCounter"
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	monitorable = false
	sphere.radius = REACH_RADIUS
	shape.shape = sphere
	shape.position = Vector3.UP
	add_child(shape)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 40
	_prompt.outline_size = 10
	_prompt.pixel_size = 0.003
	_prompt.position = Vector3.UP * PROMPT_HEIGHT
	_prompt.visible = false
	add_child(_prompt)


func _ready() -> void:
	var shop_name: String = ShopCatalog.SHOPS[shop]["name"]

	_prompt.text = "%s\n%s" % [shop_name, InputHints.prompt(PROMPT_ACTION, "Talk")]
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if _players_near == 0 or screen.visible or not event.is_action_pressed(PROMPT_ACTION):
		return

	get_viewport().set_input_as_handled()
	screen.open_shop(shop)


func is_prompt_shown() -> bool:
	return _prompt.visible


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_players_near += 1
		if _players_near == 1 and get_parent() is WalkingNpc:
			(get_parent() as WalkingNpc).greet(&"welcome")
		_prompt.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		_players_near = maxi(_players_near - 1, 0)
		_prompt.visible = _players_near > 0
