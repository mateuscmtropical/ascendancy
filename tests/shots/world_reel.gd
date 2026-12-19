extends Node3D
## Vídeo de conferência dos golpes no mundo de verdade (a vila com os campos em volta, terreno, luz
## e bichos do jogo), para ver como a animação fica onde se joga. Abre a praça, saca a espada e:
## --reel=moves (padrão): sozinho no chão da praça, onde os pés aparecem: descanso armado, passo,
## trote, guarda, o combo de três cortes, escudo parado, trotando e andando de escudo na volta,
## outro combo, o mergulho (pulo e corte no ar) e duas esquivas;
## --reel=bandit ou --reel=wolf: leva o jogador para perto de um lugar do bando, nos campos, e
## luta (vai até o mais perto, corta em sequência e ergue o escudo quando um deles avisa o golpe).
## --view=side|front|back|high põe a câmera de lado, de frente, atrás ou no alto (por cima do que
## houver no campo), no rumo do começo; sem ela, a câmera do jogo, atrás do jogador.
## Imprime "QA windup <s>" quando um bicho arma o golpe: acha o momento no vídeo.
## --seconds=N encurta ou alonga a luta. Passar também --character=male (a praça lê).
## Imprime "CUT <quadro>" quando o roteiro começa: o vídeo é cortado ali (carregar o mundo demora).
## Gravar: tools_src/record.sh res://tests/shots/world_reel.tscn <saida.avi> --character=male ...

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const REEL_ARGUMENT: String = "--reel="
const SECONDS_ARGUMENT: String = "--seconds="
const VIEW_ARGUMENT: String = "--view="
const MOVES_REEL: String = "moves"
const SPECIES_BY_REEL: Dictionary[String, Creature.Species] = {
	"bandit": Creature.Species.BANDIT,
	"wolf": Creature.Species.WOLF,
}
const START_DISTANCE_BY_REEL: Dictionary[String, float] = {
	"bandit": 16.0,
	"wolf": 20.0,
}
const SETTLE_SECONDS: float = 2.0
const MOVES_SECONDS: float = 27.0
const FIGHT_SECONDS: float = 40.0
## Roteiro sozinho: de quando até quando (s) cada ação fica apertada.
const HELD_SPANS: Dictionary[StringName, Array] = {
	&"move_forward": [Vector2(1.5, 6.5)],
	&"move_back": [Vector2(14.0, 18.5)],
	&"walk": [Vector2(1.5, 4.0), Vector2(16.5, 18.5)],
	&"attack_kick": [Vector2(12.0, 18.5)],
	&"jump": [Vector2(22.6, 22.7)],
	&"dodge": [Vector2(24.4, 24.5), Vector2(25.4, 25.5)],
}
const SLASH_SPANS: Array[Vector2] = [Vector2(8.0, 9.7), Vector2(20.0, 21.7), Vector2(22.9, 23.1)]
const SLASH_EVERY_SECONDS: float = 0.3
const SLASH_ACTION: StringName = &"attack_punch"
const SHIELD_ACTION: StringName = &"attack_kick"
const THREAT_DISTANCE: float = 3.5
const FACING_COSINE: float = 0.9
## Onde a câmera parada fica, no rumo do começo (a frente do jogador é -Z).
const CAMERA_OFFSET_BY_VIEW: Dictionary[String, Vector3] = {
	"side": Vector3(5.5, 1.3, 0.0),
	"front": Vector3(1.6, 1.5, -5.2),
	"back": Vector3(-0.8, 3.0, 5.2),
	"high": Vector3(1.5, 4.6, 5.6),
}
const FIXED_CAMERA_LOOK_HEIGHT: float = 0.95
const FIXED_CAMERA_FOV: float = 32.0
const CAMERA_PITCH: float = -0.22

var _reel: String = MOVES_REEL
var _view: String = ""
var _reel_seconds: float = MOVES_SECONDS
var _seconds: float = -SETTLE_SECONDS
var _slash_wait: float = 0.0
var _is_started: bool = false
var _was_threatened: bool = false
var _player: PlayerController
var _model: Node3D
var _camera_yaw: Node3D
var _camera_pitch: Node3D
var _rings: CreatureRings
var _side_camera: Camera3D = Camera3D.new()
var _side_basis: Basis = Basis.IDENTITY
var _is_held: Dictionary[StringName, bool] = {}


func _ready() -> void:
	var hub: Node3D = HUB_SCENE.instantiate()

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_read_arguments()
	add_child(hub)
	add_child(_side_camera)
	_player = hub.get_node("Player")
	_model = _player.get_node("CharacterModel")
	_camera_yaw = _player.get_node("CameraYaw")
	_camera_pitch = _camera_yaw.get_node("CameraPitch")
	_rings = hub.get_node("OpenWorld/Creatures")
	_side_camera.fov = FIXED_CAMERA_FOV
	_side_basis = Basis(Vector3.UP, _camera_yaw.global_rotation.y)
	_camera_pitch.rotation.x = CAMERA_PITCH

	if SPECIES_BY_REEL.has(_reel):
		_go_to_site(hub)

	_press(&"toggle_weapon", true)
	_press(&"toggle_weapon", false)


func _physics_process(delta: float) -> void:
	_seconds += delta
	_slash_wait = maxf(_slash_wait - delta, 0.0)
	_follow_with_fixed_camera()

	if _seconds < 0.0:
		return

	if not _is_started:
		_is_started = true
		print("CUT %d" % Engine.get_process_frames())

	if _seconds >= _reel_seconds:
		get_tree().quit()

		return

	if _reel == MOVES_REEL:
		_play_moves()
	else:
		_fight()


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(REEL_ARGUMENT):
			_reel = argument.trim_prefix(REEL_ARGUMENT)
			_reel_seconds = MOVES_SECONDS if _reel == MOVES_REEL else FIGHT_SECONDS

		if argument.begins_with(SECONDS_ARGUMENT):
			_reel_seconds = argument.trim_prefix(SECONDS_ARGUMENT).to_float()

		if argument.begins_with(VIEW_ARGUMENT):
			_view = argument.trim_prefix(VIEW_ARGUMENT)


## Põe o jogador no chão perto do primeiro lugar da espécie, do lado da vila, virado para ele.
func _go_to_site(hub: Node3D) -> void:
	var streamer: WildsStreamer = hub.get_node("WildsStreamer")
	var world: OpenWorld = hub.get_node("OpenWorld")
	var species: Creature.Species = SPECIES_BY_REEL[_reel]
	var site_spots: Array = _rings.sites().filter(
		func(site: Variant) -> bool: return site.species == species
	)
	var spot: Vector3 = site_spots[0].spot
	var toward_town: Vector3 = -Vector3(spot.x, 0.0, spot.z).normalized()
	var start: Vector3 = spot + toward_town * START_DISTANCE_BY_REEL[_reel]

	world.start_at(start)
	start.y = streamer.height_at(start.x, start.z) + 0.3
	_player.global_position = start
	_player.velocity = Vector3.ZERO
	_camera_yaw.global_rotation.y = atan2(toward_town.x, toward_town.z)
	_camera_pitch.rotation.x = CAMERA_PITCH
	_side_basis = Basis(Vector3.UP, _camera_yaw.global_rotation.y)


func _follow_with_fixed_camera() -> void:
	if not CAMERA_OFFSET_BY_VIEW.has(_view):
		return

	_side_camera.make_current()
	_side_camera.global_position = (
		_player.global_position + _side_basis * CAMERA_OFFSET_BY_VIEW[_view]
	)
	_side_camera.look_at(_player.global_position + Vector3.UP * FIXED_CAMERA_LOOK_HEIGHT)


func _play_moves() -> void:
	for action in HELD_SPANS:
		_hold(action, _is_in_spans(HELD_SPANS[action]))

	if _is_in_spans(SLASH_SPANS):
		_slash()


func _is_in_spans(spans: Array) -> bool:
	return spans.any(func(span: Vector2) -> bool: return _seconds >= span.x and _seconds < span.y)


func _fight() -> void:
	var target: Creature = _nearest_creature()
	var to_target: Vector3
	var distance: float
	var is_threatened: bool

	if target == null:
		_hold(&"move_forward", false)
		_hold(SHIELD_ACTION, false)

		return

	to_target = target.global_position - _player.global_position
	distance = Vector2(to_target.x, to_target.z).length()
	is_threatened = target.is_winding_up() and distance < THREAT_DISTANCE

	if is_threatened and not _was_threatened:
		print("QA windup %.2f" % _seconds)

	_was_threatened = is_threatened
	_camera_yaw.global_rotation.y = atan2(-to_target.x, -to_target.z)
	_hold(SHIELD_ACTION, is_threatened and _is_facing(to_target))
	_hold(&"move_forward", distance > CreatureStats.REACH_BY_SPECIES[target.species] + 0.5)

	if not is_threatened and distance <= CreatureStats.REACH_BY_SPECIES[target.species] + 0.6:
		_slash()


func _nearest_creature() -> Creature:
	var nearest: Creature = null
	var nearest_distance: float = INF

	for creature: Creature in _rings.find_children("*", "Creature", true, false):
		var distance: float = creature.global_position.distance_to(_player.global_position)

		if distance < nearest_distance and creature.is_physics_processing():
			nearest = creature
			nearest_distance = distance

	return nearest


func _is_facing(direction: Vector3) -> bool:
	var forward: Vector3 = _model.global_basis.z
	var flat_forward: Vector2 = Vector2(forward.x, forward.z).normalized()

	return flat_forward.dot(Vector2(direction.x, direction.z).normalized()) >= FACING_COSINE


func _slash() -> void:
	if _slash_wait > 0.0:
		return

	_slash_wait = SLASH_EVERY_SECONDS
	_press(SLASH_ACTION, true)
	_press(SLASH_ACTION, false)


func _hold(action: StringName, should_hold: bool) -> void:
	if _is_held.get(action, false) == should_hold:
		return

	_is_held[action] = should_hold
	_press(action, should_hold)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
