extends Node3D
## O herói com uma arma em cada mão (P50), num chão liso: cada par de PAIRS saca, bate com as duas
## (o botão do escudo), só com a direita (o do corte) e com o golpe segurado. A câmera é nossa,
## de três quartos por trás, como no jogo. Grava com --write-movie e --fixed-fps 30; imprime "CUE" com o
## quadro de cada parte.

const OFF: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
const PAIRS: Array[Array] = [
	[&"espada_curta", &"espada_longa"], [&"adaga", &"adaga"], [&"machado", &"adaga"]
]
const CUT_ACTION: StringName = &"attack_punch"
const BLOWS: int = 3
const TAP_SECONDS: float = 0.08
const BEAT_SECONDS: float = 0.62
const HOLD_SECONDS: float = 0.9
const REST_SECONDS: float = 1.2
const CAMERA_OFFSET: Vector3 = Vector3(1.5, 1.6, -3.0)
const CAMERA_AIM: Vector3 = Vector3(0.0, 1.0, 0.0)

var _camera: Camera3D = Camera3D.new()

@onready var _player: PlayerController = $Player
@onready var _hands: WeaponHands = $Player/WeaponHands
@onready var _inventory: Inventory = $Player/Inventory


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 50.0
	_run.call_deferred()


func _process(_delta: float) -> void:
	_camera.look_at_from_position(
		_player.global_position + CAMERA_OFFSET, _player.global_position + CAMERA_AIM
	)
	_camera.make_current()


func _run() -> void:
	await _pause(1.0)
	_inventory.unequip(&"broquel")
	_inventory.unequip(&"espada_curta")

	for pair in PAIRS:
		await _show_pair(pair[0], pair[1])

	print("CUE fim %d" % Engine.get_process_frames())
	get_tree().quit()


func _show_pair(right: StringName, left: StringName) -> void:
	_inventory.add_item(right, 1)
	_inventory.equip(right)
	_inventory.add_item(left, 1)
	_inventory.equip(left, OFF)
	_hands.set_armed(true)
	await _pause(REST_SECONDS)

	for action: StringName in [WeaponHands.BLOCK_ACTION, CUT_ACTION]:
		print("CUE %s+%s %s %d" % [right, left, action, Engine.get_process_frames()])

		for blow in BLOWS:
			await _press_for(action, TAP_SECONDS)
			await _pause(BEAT_SECONDS)

		await _pause(REST_SECONDS)

	print("CUE %s+%s segurado %d" % [right, left, Engine.get_process_frames()])
	await _press_for(WeaponHands.BLOCK_ACTION, HOLD_SECONDS)
	await _pause(REST_SECONDS * 2.0)
	_hands.set_armed(false)
	_inventory.unequip(right)
	_inventory.unequip(left)
	await _pause(BEAT_SECONDS)


func _press_for(action: StringName, seconds: float) -> void:
	_send(action, true)
	await _pause(seconds)
	_send(action, false)


func _send(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_down
	_hands.take_input(event, true)


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
