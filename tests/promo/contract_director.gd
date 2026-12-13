extends Node
## Diretor do trailer "The Contract": toca as tomadas de ContractShots em sequência com a heroína
## jogada pelas entradas de verdade (HeroPilot) e filmada pela câmera do jogo, com a interface na
## tela. Cada tomada assenta SETTLE_SECONDS parada no lugar (hora, missões e espada já no estado
## pedido; a edição corta isso) e depois roda "seconds" de ação. No fim grava os tempos de cada
## tomada em user://contract_cues.json ({nome: {useful_start, seconds}}) e fecha.
## Gravar (uma tomada por arquivo): ferramentas/colab/grava.sh ou, local,
## env RECORD_FPS=60 bash tools_src/record.sh tests/promo/contract.tscn <saida.avi> --shots=a,b

const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SHOTS_ARGUMENT: String = "--shots="
const CUES_PATH: String = "user://contract_cues.json"
const SETTLE_SECONDS: float = 2.5
const DRAW_AT: float = 0.6
const BLOW_REACH: float = 2.4
const BLOW_EVERY: float = 0.35
const KEEP_ALIVE_SHARE: float = 0.5
const RELOCK_DELAY: float = 0.35
const CAST_REACH: float = 15.0
const RAY_REACH: float = 300.0

@export var hub: Hub

var _player: PlayerController
var _pilot: HeroPilot = HeroPilot.new()
var _rig: CineRig = CineRig.new()
var _look: CinemaLook = CinemaLook.new()
var _quest_log: QuestLog
var _dialog: QuestDialog
var _shots: Array[Dictionary] = []
var _index: int = -1
var _shot: Dictionary = {}
var _elapsed: float = 0.0
var _clock: float = 0.0
var _next_event: int = 0
var _is_hunting: bool = false
var _blow_wait: float = 0.0
var _relock_wait: float = -1.0
var _creatures: Array[Creature] = []
var _hidden_layers: Array[CanvasLayer] = []
var _cues: Dictionary = {}
var _event_by_kind: Dictionary[String, Callable] = {
	"go": _go,
	"tap": _tap,
	"hold": _hold,
	"spawn": _spawn,
	"hunt": _hunt,
	"cast": _cast,
	"accept": _accept,
	"hand_in": _hand_in,
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.start_playing(HEROINE)
	hub.get_node("FpsCounter").hide()
	_player = hub.get_node("Player") as PlayerController
	_quest_log = hub.get_node("QuestLog") as QuestLog
	_dialog = _quest_dialog()
	_pilot.setup(_player)
	add_child(_pilot)
	hub.add_child(_rig)
	_player.make_camera_current()
	add_child(_look)
	_look.setup(hub, _player, get_viewport().get_camera_3d())
	# Só os gráficos no máximo: o clareamento de noite do CinemaLook é de antes da noite legível
	# do jogo e hoje toma o dia por noite (imagem lavada).
	_look.process_mode = Node.PROCESS_MODE_DISABLED
	_shots = _wanted_shots()
	_next_shot()


func _physics_process(delta: float) -> void:
	_clock += delta
	_elapsed += delta
	_pilot.advance(delta)

	if _shot.has("rig"):
		_rig.advance(delta)

	_keep_alive()

	if _elapsed < SETTLE_SECONDS:
		_settle()

		return

	_fire_due_events(_elapsed - SETTLE_SECONDS)
	_advance_hunt(delta)

	if _elapsed > SETTLE_SECONDS + float(_shot["seconds"]):
		_next_shot()


## Altura do chão de verdade em (x, z); sem colisão ainda (mundo carregando), a dos pés dela.
func ground_at(x: float, z: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(x, RAY_REACH, z), Vector3(x, -RAY_REACH, z), Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	return (hit["position"] as Vector3).y if not hit.is_empty() else _player.global_position.y


func _next_shot() -> void:
	_end_shot()
	_index += 1

	if _index >= _shots.size():
		_save_cues()
		get_tree().quit()

		return

	_shot = _shots[_index]
	_elapsed = 0.0
	_next_event = 0
	hub.set_time_of_day(float(_shot["time"]))
	_set_quests(_shot.get("quests", {}))
	_earn_xp(float(_shot.get("xp", 0.0)))
	_set_camera(_shot)
	_set_ui_hidden(bool(_shot.get("hide_ui", false)))
	_cues[_shot["name"]] = {"useful_start": _clock + SETTLE_SECONDS, "seconds": _shot["seconds"]}
	print("SHOT %s at %.2f s" % [_shot["name"], _clock + SETTLE_SECONDS])


## Tira o que a tomada anterior deixou: bichos, teclas presas, conversa aberta, trava.
func _end_shot() -> void:
	_is_hunting = false
	_relock_wait = -1.0
	_pilot.stop()
	_pilot.release_all()
	Input.action_release(&"move_forward")

	if _dialog.visible:
		_dialog.close()

	for creature in _creatures:
		if is_instance_valid(creature):
			creature.queue_free()

	_creatures.clear()
	get_tree().paused = false


## Segura a heroína no lugar enquanto o mundo carrega; saca a espada se a tomada pede.
func _settle() -> void:
	var spot: Vector2 = _shot["place"]
	var yaw: float = deg_to_rad(float(_shot["facing_deg"]))

	_player.global_position = Vector3(spot.x, ground_at(spot.x, spot.y) + 0.1, spot.y)
	_player.velocity = Vector3.ZERO
	_player.get_node("CharacterModel").global_rotation.y = yaw
	(_player.get_node("CameraYaw") as Node3D).global_rotation.y = yaw + PI

	var hands: WeaponHands = _player.get_node("WeaponHands") as WeaponHands
	var wants_sword: bool = bool(_shot.get("armed", false))
	var is_due: bool = absf(_elapsed - DRAW_AT) < get_physics_process_delta_time()

	if is_due and wants_sword != hands.is_armed():
		_pilot.tap(&"toggle_weapon")


func _fire_due_events(seconds: float) -> void:
	var events: Array = _shot.get("events", [])

	while _next_event < events.size() and float(events[_next_event][0]) <= seconds:
		var event: Array = events[_next_event]

		_event_by_kind[event[1]].call(event.slice(2))
		_next_event += 1


func _go(arguments: Array) -> void:
	var points: Array = arguments[0].map(
		func(spot: Vector2) -> Vector3: return Vector3(spot.x, ground_at(spot.x, spot.y), spot.y)
	)

	_pilot.go_to(points, arguments[1])


func _tap(arguments: Array) -> void:
	_pilot.tap(arguments[0])


func _hold(arguments: Array) -> void:
	_pilot.hold(arguments[0], arguments[1])


## Bando de uma espécie à frente dela, em roda, já caçando a heroína.
func _spawn(arguments: Array) -> void:
	var count: int = arguments[1]
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, PI).rotated(
		Vector3.UP, deg_to_rad(float(_shot["facing_deg"]))
	)
	var center: Vector3 = _player.global_position + forward * float(arguments[2])

	for index in count:
		var creature: Creature = Creature.new()
		var angle: float = TAU * index / count
		var spot: Vector3 = center + Vector3(sin(angle), 0.0, cos(angle)) * float(arguments[3])

		creature.species = arguments[0]
		creature.ground = ground_at
		creature.prey = _player
		creature.position = Vector3(spot.x, ground_at(spot.x, spot.z), spot.z)
		creature.group = _creatures
		creature.died.connect(_on_creature_died)
		_creatures.append(creature)
		hub.add_child(creature)


func _hunt(arguments: Array) -> void:
	_is_hunting = arguments[0]


func _cast(arguments: Array) -> void:
	var target: Creature = _nearest_alive()
	var forward: Vector3 = (_player.get_node("CharacterModel") as Node3D).global_basis.z
	var aim: Vector3 = (
		target.global_position + Vector3.UP * 0.6
		if target != null
		else _player.global_position + forward * CAST_REACH
	)

	_pilot.cast(arguments[0], aim, arguments[1])


func _accept(_arguments: Array) -> void:
	_dialog.accept()


func _hand_in(_arguments: Array) -> void:
	_dialog.hand_in()


## Anda até o bicho vivo mais perto e corta quando chega; a trava vira a câmera para ele.
func _advance_hunt(delta: float) -> void:
	_blow_wait -= delta
	_advance_relock(delta)

	if not _is_hunting:
		return

	var target: Creature = _nearest_alive()

	if target == null:
		Input.action_release(&"move_forward")

		return

	if target.global_position.distance_to(_player.global_position) > BLOW_REACH:
		Input.action_press(&"move_forward")

		return

	Input.action_release(&"move_forward")

	if _blow_wait <= 0.0:
		_pilot.tap(&"attack_punch")
		_blow_wait = BLOW_EVERY


## Bicho morto solta a trava: trava de novo no próximo, como quem joga.
func _advance_relock(delta: float) -> void:
	if _relock_wait < 0.0:
		return

	_relock_wait -= delta

	var lock: TargetLock = _player.get_node("TargetLock") as TargetLock

	if _relock_wait < 0.0 and lock.target() == null and _nearest_alive() != null:
		_pilot.tap(&"lock_target")


func _on_creature_died(_creature: Creature) -> void:
	if _is_hunting:
		_relock_wait = RELOCK_DELAY


func _nearest_alive() -> Creature:
	var best: Creature = null
	var best_distance: float = INF

	for creature in _creatures:
		if not is_instance_valid(creature) or creature.vitals.is_dead():
			continue

		var distance: float = creature.global_position.distance_to(_player.global_position)

		if distance < best_distance:
			best = creature
			best_distance = distance

	return best


## Missão aceita e com os abates já contados até o número pedido.
func _set_quests(wanted: Dictionary) -> void:
	for quest in wanted:
		if _quest_log.state_of(quest) == QuestLog.State.OPEN:
			_quest_log.accept(quest)

		_count_kills(quest, int(wanted[quest]) - _quest_log.progress_of(quest))


func _count_kills(quest: QuestCatalog.Quest, missing: int) -> void:
	var species: Creature.Species = QuestCatalog.QUESTS[quest]["species"][0]

	for kill in maxi(missing, 0):
		_quest_log.count_kill(species)


func _earn_xp(amount: float) -> void:
	if amount > 0.0:
		(_player.get_node("PlayerCombat") as PlayerCombat).earn_xp(amount)


func _set_camera(shot: Dictionary) -> void:
	if not shot.has("rig"):
		_player.make_camera_current()

		return

	_rig.play(shot["rig"], _player, deg_to_rad(float(shot["facing_deg"])))
	_rig.make_current()


## Tomada de cenário: some a interface do jogo (barras, rastreador), volta na seguinte.
func _set_ui_hidden(is_hidden: bool) -> void:
	for layer in _hidden_layers:
		layer.visible = true

	_hidden_layers.clear()

	if not is_hidden:
		return

	for node in hub.find_children("*", "CanvasLayer", true, false):
		var layer: CanvasLayer = node as CanvasLayer

		if layer.visible:
			layer.visible = false
			_hidden_layers.append(layer)


func _save_cues() -> void:
	var file: FileAccess = FileAccess.open(CUES_PATH, FileAccess.WRITE)

	file.store_string(JSON.stringify(_cues, "\t"))
	print("CUES ", ProjectSettings.globalize_path(CUES_PATH))


func _wanted_shots() -> Array[Dictionary]:
	var names: PackedStringArray = []

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(SHOTS_ARGUMENT):
			names = argument.trim_prefix(SHOTS_ARGUMENT).split(",")

	var wanted: Array[Dictionary] = []

	wanted.assign(
		ContractShots.SHOTS.filter(
			func(shot: Dictionary) -> bool: return names.is_empty() or shot["name"] in names
		)
	)

	return wanted


func _quest_dialog() -> QuestDialog:
	for child in hub.get_children():
		if child is QuestDialog:
			return child

	return null


## No vídeo ela nunca cai: a barra de vida desce na luta, mas abaixo da metade volta cheia (uma
## morte no meio da tomada a mandava renascer na vila, a cena do bando de javalis acabava na praça).
func _keep_alive() -> void:
	var vitals: Vitals = (_player.get_node("PlayerCombat") as PlayerCombat).vitals

	if vitals.share(Vitals.Pool.HEALTH) < KEEP_ALIVE_SHARE:
		vitals.restore(Vitals.Pool.HEALTH, vitals.maximum(Vitals.Pool.HEALTH))
