extends Node3D
## Espada curta e broquel no jogo de verdade (mundo gerado): o jogador saca as armas e faz a
## sequência de três cortes ou ergue o escudo, pelos mesmos eventos de entrada do jogo, e a cena
## tira prints em instantes da ação, de uma câmera de lado-frente perto do corpo.
## Argumentos (depois de --): [--shot-out=<png>] [--shot-times=s,s,...] (segundos desde o primeiro
## golpe; vários: _<índice> antes da extensão)
## [--action=combo|block|dodge|inventory|sheathed|drawn|draw|sheathe]
## [--dodge-side=graus] [--tab=weapons|materials] [--loot=0] (inventário sem o que os bichos
## deixam, para ver a aba vazia) [--yaw=graus] (para onde o corpo olha)
## [--side=<-1..1>] (de que lado a câmera fica) [--front=<-1..1>] (negativo: por trás, para ver a
## mão por dentro do escudo). [--walk=1] (andando para a frente durante a ação). [--shield=0]
## (sem escudo) [--grip=1] (sem escudo, espada nas duas mãos).

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const HEADLESS_DISPLAY: String = "headless"
const SETTLE_SECONDS: float = 1.0
## Tempo com a espada sacada, em guarda, antes do primeiro golpe.
const DRAWN_SECONDS: float = 0.8
## Os três pedidos de corte do combo, em segundos desde o primeiro (o segundo e o terceiro
## chegam cedo e ficam guardados até o corte atual permitir).
const COMBO_PRESS_SECONDS: Array[float] = [0.0, 0.15, 0.5]
## Acima do capim alto e das flores, olhando o peito de cima para baixo.
const CAMERA_DISTANCE: float = 2.7
const CAMERA_HEIGHT: float = 2.0
const LOOK_HEIGHT: float = 1.15

var _arguments: Dictionary[String, String] = {}

@onready var _wilds: Wilds = $Wilds
@onready var _player: PlayerController = $Wilds/Player
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	_player.is_input_enabled = false
	_run.call_deferred()


func _run() -> void:
	var times: PackedFloat64Array = _arguments.get("--shot-times", "0.3").split_floats(",")
	var hands: WeaponHands = _player.get_node("WeaponHands")
	var started: int

	while not _wilds.is_settled():
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout

	_face_player()
	_hide_interface()
	_drop_shield()
	hands.set_armed(not ["sheathed", "draw"].has(_arguments.get("--action", "combo")))

	# O corpo parado só pede a postura (guarda de duas mãos) com a entrada ligada.
	if _arguments.get("--grip", "0") == "1":
		_player.is_input_enabled = true
		hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)
	await get_tree().create_timer(DRAWN_SECONDS).timeout

	if _arguments.get("--walk", "0") == "1":
		_player.is_input_enabled = true
		Input.action_press(&"move_forward")

	started = Time.get_ticks_usec()
	_act(hands)

	if DisplayServer.get_name() == HEADLESS_DISPLAY or not _arguments.has("--shot-out"):
		await get_tree().create_timer(times[times.size() - 1]).timeout
		print("SHOT skipped (headless)")
		get_tree().quit()

		return

	for index in times.size():
		var elapsed: float = (Time.get_ticks_usec() - started) / 1000000.0

		await get_tree().create_timer(maxf(times[index] - elapsed, 0.0), true, false, true).timeout

		_place_camera()
		await RenderingServer.frame_post_draw

		_save(index, times.size())

	get_tree().quit()


## --shield=0: tira o escudo equipado (a pose de uma mão só, ou de duas com --grip=1).
func _drop_shield() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	if _arguments.get("--shield", "1") == "0":
		inventory.unequip(inventory.equipped_in(ItemCatalog.Slot.OFF_HAND))


## Combo: três toques no botão do golpe; escudo: o botão do chute segurado; esquiva: uma rolagem
## para o lado de --dodge-side (graus a partir da frente do corpo, 90 = direita).
func _act(hands: WeaponHands) -> void:
	var action: String = _arguments.get("--action", "combo")

	if action == "block":
		hands.take_input(_press(WeaponHands.BLOCK_ACTION), true)

		return

	if action == "dodge":
		_roll()

		return

	if action == "inventory":
		_open_inventory()

		return

	if action == "draw" or action == "sheathe":
		hands.toggle_drawn()

		return

	if action == "sheathed" or action == "drawn":
		return

	for at_seconds in COMBO_PRESS_SECONDS:
		get_tree().create_timer(at_seconds).timeout.connect(
			hands.take_input.bind(_press(&"attack_punch"), true)
		)


## Um de cada coisa que os bichos deixam, e o inventário aberto na aba pedida.
func _open_inventory() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var screen: InventoryScreen = _player.get_node("InventoryScreen")
	var shown_tab: ItemCatalog.Tab = (
		ItemCatalog.Tab.MATERIALS
		if _arguments.get("--tab", "weapons") == "materials"
		else ItemCatalog.Tab.WEAPONS
	)

	for species in CreatureLoot.LOOT_BY_SPECIES:
		if _arguments.get("--loot", "1") == "0":
			break

		inventory.add_item(CreatureLoot.LOOT_BY_SPECIES[species], 3 + species * 4)

	screen.set_open(true)
	screen.show_tab(shown_tab)


func _roll() -> void:
	var dodge: PlayerDodge = _player.get_node("PlayerDodge")
	var model: Node3D = _player.get_node("CharacterModel")
	var turn: float = deg_to_rad(-_arguments.get("--dodge-side", "90").to_float())
	var forward: Vector3 = model.global_basis.z

	dodge.start(forward.rotated(Vector3.UP, turn))


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press


## Só o mundo no print: sem contador de fps nem menus.
func _hide_interface() -> void:
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false


func _face_player() -> void:
	var model: Node3D = _player.get_node("CharacterModel")

	model.rotation.y = deg_to_rad(_arguments.get("--yaw", "0").to_float())


## De frente e um pouco de lado do corpo, na altura do peito.
func _place_camera() -> void:
	var model: Node3D = _player.get_node("CharacterModel")
	var forward: Vector3 = model.global_basis.z
	var side: Vector3 = forward.cross(Vector3.UP) * _arguments.get("--side", "0.7").to_float()
	var front: float = _arguments.get("--front", "1").to_float()
	var away: Vector3 = (forward * front + side).normalized()
	var look_at_point: Vector3 = _player.global_position + Vector3.UP * LOOK_HEIGHT

	_camera.global_position = look_at_point + away * CAMERA_DISTANCE
	_camera.global_position.y = _player.global_position.y + CAMERA_HEIGHT
	_camera.look_at(look_at_point)
	_camera.make_current()


func _save(index: int, count: int) -> void:
	var output: String = _arguments["--shot-out"]
	var path: String = output
	var image: Image = get_viewport().get_texture().get_image()

	if count > 1:
		path = "%s_%d.%s" % [output.get_basename(), index, output.get_extension()]

	image.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second())
