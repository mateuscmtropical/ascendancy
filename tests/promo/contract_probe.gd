extends Node
## Prova do vídeo "The Contract": a heroína jogada pelas entradas de verdade, com a câmera e a
## interface do próprio jogo (rastreador de missão, barras, trava). Sai do portão leste, saca a
## espada, trava num javali, corta, esquiva e fecha. Gravar:
## env RECORD_FPS=60 bash tools_src/record.sh tests/promo/contract_probe.tscn <saida.avi>

const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const START: Vector2 = Vector2(118.0, -57.0)
const BOAR_OFFSETS: Array[Vector3] = [Vector3(10.0, 0.0, -1.5), Vector3(13.0, 0.0, 2.0)]
const SETTLE_SECONDS: float = 2.5
const END_SECONDS: float = 13.0
const BLOW_REACH: float = 2.4
const BLOW_EVERY: float = 0.5
const RAY_REACH: float = 200.0
## Teclas na linha do tempo (segundos depois de assentar).
const KEYS: Array[Array] = [
	[0.1, &"toggle_weapon"],
	[0.9, &"lock_target"],
	[4.2, &"dodge"],
	[7.0, &"lock_target"],
	[7.3, &"lock_target"],
]

@export var hub: Hub

var _player: PlayerController
var _pilot: HeroPilot = HeroPilot.new()
var _seconds: float = 0.0
var _next_key: int = 0
var _blow_wait: float = 0.0
var _boars: Array[Creature] = []


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.start_playing(HEROINE)
	hub.get_node("FpsCounter").hide()
	hub.set_time_of_day(0.12)
	_player = hub.get_node("Player") as PlayerController
	_pilot.setup(_player)
	add_child(_pilot)


func _physics_process(delta: float) -> void:
	_seconds += delta
	_pilot.advance(delta)

	if _seconds < SETTLE_SECONDS:
		_hold_at_start()

		return

	if _boars.is_empty():
		_spawn_boars()

	_press_due_keys(_seconds - SETTLE_SECONDS)
	_chase(delta)

	if _seconds > SETTLE_SECONDS + END_SECONDS:
		get_tree().quit()


func ground_at(x: float, z: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(x, RAY_REACH, z), Vector3(x, -RAY_REACH, z), Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0


func _hold_at_start() -> void:
	_player.global_position = Vector3(START.x, ground_at(START.x, START.y) + 0.1, START.y)
	_player.velocity = Vector3.ZERO
	_player.get_node("CharacterModel").global_rotation.y = PI / 2.0
	(_player.get_node("CameraYaw") as Node3D).global_rotation.y = PI / 2.0 + PI


func _spawn_boars() -> void:
	for offset in BOAR_OFFSETS:
		var boar: Creature = Creature.new()
		var spot: Vector3 = Vector3(START.x, 0.0, START.y) + offset

		boar.species = Creature.Species.BOAR
		boar.ground = ground_at
		boar.prey = _player
		boar.position = Vector3(spot.x, ground_at(spot.x, spot.z), spot.z)
		boar.group = _boars
		_boars.append(boar)
		hub.add_child(boar)


func _press_due_keys(seconds: float) -> void:
	while _next_key < KEYS.size() and KEYS[_next_key][0] <= seconds:
		_pilot.tap(KEYS[_next_key][1])
		_next_key += 1


## Anda para o javali vivo mais perto e corta quando chega; a trava vira a câmera para ele.
func _chase(delta: float) -> void:
	var target: Creature = _nearest_boar()

	_blow_wait -= delta

	if target == null:
		Input.action_release(&"move_forward")

		return

	var distance: float = target.global_position.distance_to(_player.global_position)

	if distance > BLOW_REACH:
		Input.action_press(&"move_forward")

		return

	Input.action_release(&"move_forward")

	if _blow_wait <= 0.0:
		_pilot.tap(&"attack_punch")
		_blow_wait = BLOW_EVERY


func _nearest_boar() -> Creature:
	var best: Creature = null
	var best_distance: float = INF

	for boar in _boars:
		if not is_instance_valid(boar) or boar.vitals.is_dead():
			continue

		var distance: float = boar.global_position.distance_to(_player.global_position)

		if distance < best_distance:
			best = boar
			best_distance = distance

	return best
