extends Node
## Diretor do trailer "Ascend": toca as tomadas de Trailer4Shots uma a uma com a heroína
## jogada pelas entradas de verdade (HeroPilot), filmada atrás dela (CineRig ou a câmera do
## jogo), sem interface na tela e com os gráficos no máximo. Cada tomada assenta até o mundo
## carregar (pelo menos SETTLE_SECONDS, parada no lugar, já na hora e com a espada pedidas) e só
## então roda "seconds" de ação. No fim junta os tempos de cada tomada em
## user://trailer4_cues.json ({nome: {useful_start, seconds, file}}; um arquivo por tomada, com o
## nome dela) e fecha.
## Gravar uma tomada: RECORD_FPS=60 bash tools_src/record.sh res://tests/promo/trailer4.tscn
## <nome>.avi --shots=<nome>; a lista de comandos está em docs/trailer4_plano.md.

const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SHOTS_ARGUMENT: String = "--shots="
const CUES_PATH: String = "user://trailer4_cues.json"
const SETTLE_SECONDS: float = 2.5
const MAX_SETTLE_SECONDS: float = 25.0
const DRAW_AT: float = 0.6
const BLOW_REACH: float = 2.4
const BLOW_EVERY: float = 0.35
const KEEP_ALIVE_SHARE: float = 0.5
const RELOCK_DELAY: float = 0.35
const CAST_REACH: float = 15.0
const RAY_REACH: float = 300.0
## Camadas de tela que são efeito de cena e não interface: ficam visíveis.
const SCENE_LAYERS: PackedStringArray = ["SpellGrade", "ImpactFrame", "CleaveFrame"]
const RECORDING_QUALITY: Dictionary[GameSettings.Setting, int] = {
	GameSettings.Setting.MSAA: 3,
	GameSettings.Setting.SCREEN_SPACE_AA: 2,
	GameSettings.Setting.SHADOWS: 3,
	GameSettings.Setting.AMBIENT_OCCLUSION: 1,
	GameSettings.Setting.INDIRECT_LIGHT: 1,
	GameSettings.Setting.GLOW: 1,
}

@export var hub: Hub

var _player: PlayerController
var _pilot: HeroPilot = HeroPilot.new()
var _rig: CineRig = CineRig.new()
var _shots: Array[Dictionary] = []
var _index: int = -1
var _shot: Dictionary = {}
var _elapsed: float = 0.0
var _clock: float = 0.0
var _action_started_at: float = -1.0
var _next_event: int = 0
var _is_hunting: bool = false
var _blow_wait: float = 0.0
var _relock_wait: float = -1.0
var _creatures: Array[Creature] = []
var _hud_layers: Array[CanvasLayer] = []
var _cues: Dictionary = {}
var _event_by_kind: Dictionary[String, Callable] = {
	"ahead": _ahead,
	"go": _go,
	"tap": _tap,
	"hold": _hold,
	"spawn": _spawn,
	"hunt": _hunt,
	"cast": _cast,
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.start_playing(HEROINE)
	hub.get_node("FpsCounter").hide()
	_player = hub.get_node("Player") as PlayerController
	_pilot.setup(_player)
	add_child(_pilot)
	hub.add_child(_rig)
	_player.make_camera_current()

	GameSettings._is_saving_enabled = false  # a gravação não mexe nas configurações de quem joga

	for setting in RECORDING_QUALITY:
		GameSettings.choose(setting, RECORDING_QUALITY[setting])

	_teach_spells()
	_collect_hud_layers()
	_shots = _wanted_shots()
	_cues = _load_cues()
	_next_shot()


## Nível e inteligência para todas as magias da roda.
func _teach_spells() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat") as PlayerCombat

	for past_level in range(1, 12):
		combat.earn_xp(PlayerCombat.XP_PER_LEVEL * past_level)

	combat.spend_points({HeroAttributes.Stat.INTELLIGENCE: 8})


func _physics_process(delta: float) -> void:
	_clock += delta
	_elapsed += delta
	_pilot.advance(delta)
	_hide_hud()
	_keep_alive()

	if _shot.has("rig"):
		_rig.advance(delta)

	if not _is_ready_to_act():
		_settle()

		return

	if _action_started_at < 0.0:
		_begin_action()

	var seconds: float = _clock - _action_started_at

	_fire_due_events(seconds)
	_advance_hunt(delta)

	if seconds > float(_shot["seconds"]):
		_next_shot()


## Altura do chão de verdade em (x, z); sem colisão ainda (mundo carregando), a dos pés dela.
func ground_at(x: float, z: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(x, RAY_REACH, z), Vector3(x, -RAY_REACH, z), Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	return (hit["position"] as Vector3).y if not hit.is_empty() else _player.global_position.y


func _is_ready_to_act() -> bool:
	if _action_started_at >= 0.0:
		return true

	var is_loaded: bool = hub.is_settled() or _elapsed > MAX_SETTLE_SECONDS

	return _elapsed >= SETTLE_SECONDS and is_loaded


func _begin_action() -> void:
	_action_started_at = _clock
	_next_event = 0
	_cues[_shot["name"]] = {
		"useful_start": _clock, "seconds": _shot["seconds"], "file": "%s.avi" % _shot["name"]
	}
	print("SHOT %s at %.2f s" % [_shot["name"], _clock])


func _next_shot() -> void:
	_end_shot()
	_index += 1

	if _index >= _shots.size():
		_save_cues()
		get_tree().quit()

		return

	_shot = _shots[_index]
	_elapsed = 0.0
	_action_started_at = -1.0
	(_player.get_node("PlayerCombat") as PlayerCombat).vitals.refill()
	hub.set_time_of_day(float(_shot["time"]))

	if _shot.has("weapon"):
		var inventory: Inventory = _player.get_node(^"Inventory") as Inventory

		inventory.add_item(_shot["weapon"], 1)
		inventory.equip(_shot["weapon"])

	_set_camera(_shot)


## Tira o que a tomada anterior deixou: bichos, teclas presas, trava.
func _end_shot() -> void:
	_is_hunting = false
	_relock_wait = -1.0
	_pilot.stop()
	_pilot.release_all()
	Input.action_release(&"move_forward")

	for creature in _creatures:
		if is_instance_valid(creature):
			creature.queue_free()

	_creatures.clear()
	get_tree().paused = false


## Segura a heroína no lugar enquanto o mundo carrega; saca ou guarda a espada como a tomada pede.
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


## Direção em que ela olha (espaço do mundo), de 0 = +z.
func _forward() -> Vector3:
	var yaw: float = deg_to_rad(float(_shot["facing_deg"]))

	return Vector3(sin(yaw), 0.0, cos(yaw))


func _ahead(arguments: Array) -> void:
	var spot: Vector3 = _player.global_position + _forward() * float(arguments[0])

	_pilot.go_to([Vector3(spot.x, ground_at(spot.x, spot.z), spot.z)], arguments[1])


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
	var center: Vector3 = _player.global_position + _forward() * float(arguments[2])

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


## Magia: no ponto dado (espaço dela), senão no bicho vivo mais perto, senão à frente.
func _cast(arguments: Array) -> void:
	_pilot.cast(arguments[0], _cast_aim(arguments), arguments[1])


func _cast_aim(arguments: Array) -> Vector3:
	var origin: Vector3 = _player.global_position
	var right: Vector3 = _forward().cross(Vector3.UP)

	if arguments.size() > 2:
		var local: Vector3 = arguments[2]

		return origin + right * local.x + Vector3.UP * local.y + _forward() * local.z

	var target: Creature = _nearest_alive()

	if target != null:
		return target.global_position + Vector3.UP * 0.6

	return origin + _forward() * CAST_REACH


## Anda até o bicho vivo mais perto e golpeia quando chega; a trava vira a câmera para ele.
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


func _set_camera(shot: Dictionary) -> void:
	if not shot.has("rig"):
		_player.make_camera_current()

		return

	_rig.play(shot["rig"], _player, deg_to_rad(float(shot["facing_deg"])))
	_rig.make_current()


## Toda camada de tela que não é efeito de cena é interface (barras, rastreador, roda de magias,
## avisos, contador de fps): fica escondida o vídeo todo.
func _collect_hud_layers() -> void:
	for node in hub.find_children("*", "CanvasLayer", true, false):
		var layer: CanvasLayer = node as CanvasLayer

		if not layer.name in SCENE_LAYERS:
			_hud_layers.append(layer)


func _hide_hud() -> void:
	for layer in _hud_layers:
		layer.visible = false


## No vídeo ela nunca cai: abaixo da metade da vida volta cheia (morrer no meio da tomada a
## mandava renascer na vila).
func _keep_alive() -> void:
	var vitals: Vitals = (_player.get_node("PlayerCombat") as PlayerCombat).vitals

	if vitals.share(Vitals.Pool.HEALTH) < KEEP_ALIVE_SHARE:
		vitals.restore(Vitals.Pool.HEALTH, vitals.maximum(Vitals.Pool.HEALTH))


## Os tempos de uma gravação de uma tomada só somam aos das outras.
func _load_cues() -> Dictionary:
	if not FileAccess.file_exists(CUES_PATH):
		return {}

	return JSON.parse_string(FileAccess.get_file_as_string(CUES_PATH))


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
		Trailer4Shots.all().filter(
			func(shot: Dictionary) -> bool: return names.is_empty() or shot["name"] in names
		)
	)

	return wanted
