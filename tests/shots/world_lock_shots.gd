extends Node
## Vídeo de revisão no mundo de verdade (a vila e os campos, com o chão, a luz e o céu do jogo): o
## jogador para num lugar, um bando chega, a trava de mira pega o bicho do meio, troca para os lados
## com empurrões do mouse, e o jogador corta parado (o corpo vira para o alvo travado). Mostra as
## barras do jogador no canto de cima, a cor da vida dos bichos caindo e o sumiço deles. A vida do
## jogador se reenche a cada segundo (só no vídeo: o roteiro corta parado e não pode cair). Grave
## com --write-movie (janela fora da tela). Argumentos (depois de --): [--start=x,z]
## [--heading=graus] [--species=slime,bandit,...] (um bando de cada, lado a lado) [--seconds=30]
## [--time-of-day=0.35] [--inventory-at=segundos] (abre o inventário, troca de aba e fecha).
## [--die] o jogador fica parado com 1 de vida, sem reencher, e o bando o derruba (a sequência de
## morte e o acordar na praça). [--level-at=segundos] ganha um nível nessa hora (a subida de nível).
## [--give=item,item:3,...] põe itens na bolsa antes de começar (o inventário cheio do vídeo);
## [--wear=item,...] põe e veste. [--open-level-at=segundos] abre o quadro do nível (tecla L).

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const PROBE_HEIGHT: float = 400.0
const SETTLE_LIMIT_MSEC: int = 45000
const SPECIES_BY_NAME: Dictionary[String, Creature.Species] = CreatureFight.SPECIES_BY_NAME
## O bando chega desta distância à frente, com este espaço entre os bichos e entre os bandos.
const PACK_DISTANCE: float = 9.0
const PACK_SPREAD: float = 2.2
const PACK_GAP: float = 5.0
const PACK_SIZE: int = 3
## Roteiro: segundos depois do começo -> empurrão do mouse (pixels) na trava.
const PUSHES: Dictionary[float, Vector2] = {
	5.0: Vector2(200.0, 0.0),
	7.0: Vector2(200.0, 0.0),
	9.0: Vector2(-200.0, 0.0),
}
const LOCK_AT_SECONDS: float = 3.0
const SLASH_FROM_SECONDS: float = 4.0
const SLASH_EVERY_SECONDS: float = 0.45
const SLASH_ACTION: StringName = &"attack_punch"
## Roteiro do inventário: segundos depois de --inventory-at -> ação apertada.
## Every tab gets three seconds, then it closes.
const INVENTORY_STEPS: Dictionary[float, StringName] = {
	0.0: InventoryScreen.TOGGLE_ACTION,
	3.0: InventoryScreen.NEXT_TAB_ACTION,
	6.0: InventoryScreen.NEXT_TAB_ACTION,
	9.0: InventoryScreen.NEXT_TAB_ACTION,
	12.0: InventoryScreen.NEXT_TAB_ACTION,
	15.0: InventoryScreen.TOGGLE_ACTION,
}

var _arguments: Dictionary = {}
var _hub: Node3D
var _player: PlayerController
var _lock: TargetLock
var _seconds: float = -1.0
var _slash_wait: float = 0.0
var _pushes_done: Dictionary[float, bool] = {}
var _is_locked: bool = false
var _inventory_steps_done: Dictionary[float, bool] = {}


func _ready() -> void:
	# O inventário pausa o jogo: o roteiro segue para trocar de aba e fechar.
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	_run()


func _process(delta: float) -> void:
	if _seconds < 0.0:
		return

	_seconds += delta
	_slash_wait = maxf(_slash_wait - delta, 0.0)

	_step_level()
	_step_inventory()

	# Dying or levelling up alone: no lock, no cuts, no refill.
	if _arguments.has("--die") or _arguments.get("--species", "") == "none":
		return

	if fmod(_seconds, 1.0) < delta:
		(_player.get_node("Vitals") as Vitals).refill()

	if not _is_locked and _seconds >= LOCK_AT_SECONDS:
		_is_locked = true
		_lock.toggle()

	for at_seconds in PUSHES:
		if _seconds >= at_seconds and not _pushes_done.has(at_seconds):
			_pushes_done[at_seconds] = true
			_lock.push(PUSHES[at_seconds])

	if _lock.target() == null and _is_locked and _seconds > SLASH_FROM_SECONDS:
		_lock.toggle()

	if _seconds >= SLASH_FROM_SECONDS and _slash_wait <= 0.0 and _is_target_close():
		_slash_wait = SLASH_EVERY_SECONDS
		_press(SLASH_ACTION)


func _run() -> void:
	var start: PackedStringArray = _arguments.get("--start", "-110,-57").split(",")
	var spot: Vector2 = Vector2(start[0].to_float(), start[1].to_float())
	var heading: float = deg_to_rad(_arguments.get("--heading", "90").to_float())

	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	_hub.start_playing(CharacterSelect.Choice.MALE)
	_hub.set_time_of_day(_arguments.get("--time-of-day", "0.35").to_float())
	_player = _hub.get_node("Player") as PlayerController
	_lock = _player.get_node("TargetLock") as TargetLock
	_player.set_physics_process(false)
	_player.global_position = Vector3(spot.x, PROBE_HEIGHT, spot.y)
	await _wait_until_settled()
	_place_player(spot)
	_player.set_physics_process(true)
	_player.get_node("CameraYaw").global_rotation.y = heading
	_press(&"toggle_weapon")
	_spawn_packs(heading)
	_give_items()
	_ready_to_die()
	_seconds = 0.0
	# O vídeo começa no carregamento do mundo: o quadro daqui é onde cortar (tools grava_mundo).
	print("SHOT_START %d" % Engine.get_frames_drawn())
	await get_tree().create_timer(_arguments.get("--seconds", "30").to_float()).timeout
	get_tree().quit()


func _spawn_packs(heading: float) -> void:
	# --species=none: no pack (the level-up video).
	var names: PackedStringArray = _arguments.get("--species", "slime,bandit").split(",", false)

	if names.has("none"):
		return

	var ahead: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, heading)
	var side: Vector3 = Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, heading)
	var rings: CreatureRings = _hub.get_node("OpenWorld/Creatures") as CreatureRings

	for pack_index in names.size():
		var shift: float = (pack_index - (names.size() - 1) * 0.5) * PACK_GAP
		var center: Vector3 = _player.global_position + ahead * PACK_DISTANCE + side * shift

		_spawn_pack(SPECIES_BY_NAME[names[pack_index]], center, side, rings)


func _spawn_pack(
	species: Creature.Species, center: Vector3, side: Vector3, rings: CreatureRings
) -> void:
	var pack: Array[Creature] = []

	for index in PACK_SIZE:
		var creature: Creature = Creature.new()
		var spot: Vector3 = center + side * (index - (PACK_SIZE - 1) * 0.5) * PACK_SPREAD

		creature.species = species
		creature.ground = rings.ground
		creature.is_water = rings.is_water
		creature.prey = _player
		creature.group = pack
		creature.position = Vector3(spot.x, rings.ground.call(spot.x, spot.z), spot.z)
		pack.append(creature)
		_hub.add_child(creature)


func _give_items() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	for entry in _arguments.get("--give", "").split(",", false):
		var parts: PackedStringArray = entry.split(":")

		inventory.add_item(StringName(parts[0]), parts[1].to_int() if parts.size() > 1 else 1)

	for item in _arguments.get("--wear", "").split(",", false):
		inventory.add_item(StringName(item), 1)
		inventory.equip(StringName(item))


func _ready_to_die() -> void:
	if not _arguments.has("--die"):
		return

	var vitals: Vitals = _player.get_node("Vitals")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	vitals.take_damage(vitals.value(Vitals.Pool.HEALTH) - 1.0)
	# has_method: the same script records the "before" video on code without the wake line.
	vitals.died.connect(
		func() -> void:
			var wake: String = combat.call(&"woke_line") if combat.has_method(&"woke_line") else ""

			print("DIED frame=%d wake=%s" % [Engine.get_frames_drawn(), wake])
	)


func _step_level() -> void:
	var at_seconds: float = _arguments.get("--level-at", "-1").to_float()

	if at_seconds < 0.0 or _seconds < at_seconds or _arguments.has("_leveled"):
		return

	_arguments["_leveled"] = ""
	(_player.get_node("PlayerCombat") as PlayerCombat).earn_xp(PlayerCombat.XP_PER_LEVEL)
	print("LEVEL frame=%d" % Engine.get_frames_drawn())
	(
		get_tree()
		. create_timer(_arguments.get("--open-level-at", "-1").to_float() - at_seconds)
		. timeout
		. connect(_open_level_panel)
	)


func _open_level_panel() -> void:
	if _arguments.get("--open-level-at", "-1").to_float() < 0.0:
		return

	_press(LevelUpNotice.TOGGLE_ACTION)
	print("PANEL frame=%d" % Engine.get_frames_drawn())


func _step_inventory() -> void:
	var opens_at: float = _arguments.get("--inventory-at", "-1").to_float()

	if opens_at < 0.0:
		return

	for after in INVENTORY_STEPS:
		if _seconds >= opens_at + after and not _inventory_steps_done.has(after):
			_inventory_steps_done[after] = true
			_press(INVENTORY_STEPS[after])


## O jogo lê as ações por evento (_unhandled_input): Input.action_press não chega lá.
func _press(action: StringName) -> void:
	var press: InputEventAction = InputEventAction.new()
	var release: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true
	release.action = action
	Input.parse_input_event(press)
	Input.parse_input_event.call_deferred(release)


func _is_target_close() -> bool:
	var target: CreatureBody = _lock.target()

	if target == null:
		return false

	return target.global_position.distance_to(_player.global_position) < 2.6


func _place_player(spot: Vector2) -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var from: Vector3 = Vector3(spot.x, PROBE_HEIGHT, spot.y)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * PROBE_HEIGHT * 2.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = space.intersect_ray(query)
	var ground: Vector3 = hit.get("position", Vector3(spot.x, 0.0, spot.y))

	_player.global_position = ground + Vector3.UP * 0.5
	_player.velocity = Vector3.ZERO


func _wait_until_settled() -> void:
	var waited_msec: int = Time.get_ticks_msec()

	await get_tree().create_timer(1.0).timeout

	while not _hub.is_settled() and Time.get_ticks_msec() - waited_msec < SETTLE_LIMIT_MSEC:
		await get_tree().process_frame
