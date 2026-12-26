extends Node3D
## Vídeo da energia da espada do cavaleiro (BladeEnergy): guardada nas costas, na mão de perto,
## andando, um combo e, no fim, a espada na força do chefe em fúria. Herói de verdade com o set e a
## espada, pelos mesmos comandos do jogo. Gravar com o Movie Maker (ferramentas/colab/grava.sh);
## fecha sozinha. A tira de quadros sai do vídeo, do trecho BLADE.

enum View { BACK, BLADE, WALK, COMBO, FURY }

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BODY: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const HAIR_COLOR: Color = Color(0.29, 0.204, 0.149)
const SWORD: PackedScene = preload("res://art/weapons/espada_renegada.glb")
const FURY_SPOT: Vector3 = Vector3(30.0, 0.4, 0.0)

## segundo em que começa, câmera
const VIEWS: Array[Array] = [
	[0.0, View.BACK],
	[3.2, View.BLADE],
	[6.2, View.WALK],
	[8.6, View.COMBO],
	[12.4, View.FURY],
]
## segundo, ação, apertar ou soltar
const INPUTS: Array[Array] = [
	[1.9, &"toggle_weapon", true],
	[2.0, &"toggle_weapon", false],
	[6.2, &"move_forward", true],
	[8.5, &"move_forward", false],
	[9.1, &"attack_punch", true],
	[9.2, &"attack_punch", false],
	[9.8, &"attack_punch", true],
	[9.9, &"attack_punch", false],
	[10.6, &"attack_punch", true],
	[10.7, &"attack_punch", false],
]
const END_SECONDS: float = 14.4
## Câmera de cada vista: de onde olha, no quadro do corpo (frente +Z), e para onde.
const FRAMES: Dictionary[View, Array] = {
	View.BACK: [Vector3(-0.9, 1.5, -2.7), Vector3(0.0, 1.05, 0.0)],
	View.WALK: [Vector3(-2.4, 1.2, 2.6), Vector3(0.0, 0.95, 0.0)],
	View.COMBO: [Vector3(-1.6, 1.5, 3.6), Vector3(0.0, 1.1, 0.2)],
}

var _seconds: float = 0.0
var _next_input: int = 0
var _player: PlayerController
var _model: CharacterModel
var _fury_sword: Node3D = SWORD.instantiate()

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	var inventory: Inventory

	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	_model = _player.get_node("CharacterModel")
	_model.set_body(BODY, HAIR_COLOR)
	inventory = _player.get_node("Inventory")

	for piece: StringName in BossPrizes.KNIGHT_SET + [&"oathbreaker"]:
		inventory.add_item(piece, 1)
		inventory.equip(piece)

	_fury_sword.position = FURY_SPOT
	add_child(_fury_sword)
	BladeEnergy.of(_fury_sword).power = PowerWisps.FURY

	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false


func _process(delta: float) -> void:
	_seconds += delta

	while _next_input < INPUTS.size() and _seconds >= INPUTS[_next_input][0]:
		_press(INPUTS[_next_input][1], INPUTS[_next_input][2])
		_next_input += 1

	_frame_view(_view_now())

	if _seconds >= END_SECONDS:
		get_tree().quit()


func _view_now() -> View:
	var view: View = View.BACK

	for entry in VIEWS:
		if _seconds >= entry[0]:
			view = entry[1]

	return view


func _frame_view(view: View) -> void:
	_camera.make_current()

	if view == View.BLADE or view == View.FURY:
		_frame_blade(_hero_sword() if view == View.BLADE else _fury_sword)
		return

	var body: Transform3D = Transform3D(_model.global_basis.orthonormalized(), _player.position)

	_camera.global_position = body * FRAMES[view][0]
	_camera.look_at(body * FRAMES[view][1])


## De perto, de frente para o chato da lâmina.
func _frame_blade(sword: Node3D) -> void:
	var base: Node3D = sword.find_child("blade_base", true, false)
	var tip: Node3D = sword.find_child("blade_tip", true, false)
	var middle: Vector3 = base.global_position.lerp(tip.global_position, 0.4)
	var flat: Vector3 = sword.global_basis.z.normalized()

	flat *= signf(flat.dot(Vector3(-0.3, 0.2, 1.0)))
	_camera.global_position = middle + (flat + Vector3.UP * 0.1) * 2.2
	_camera.look_at(middle)


func _hero_sword() -> Node3D:
	return _player.find_children("*", "BladeEnergy", true, false)[-1].get_parent()


## Pelo mesmo caminho da tecla: o jogo lê o evento em _unhandled_input e o estado no Input.
func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
