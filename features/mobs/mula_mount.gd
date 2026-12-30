class_name MulaMount
extends Area3D
## Montaria da Mula: com o jogador perto, interagir monta (ele passa a guiar a mula pelo chão e
## pelo ar) e interagir de novo apeia (no ar, a mula desce sozinha até o chão). Montado, o aviso
## some: a mula vai junto e a área também. Chamada de longe (summon_to), ela voa num arco por cima
## de tudo e pousa ao lado de quem chamou.

const PROMPT_ACTION: StringName = &"interact"
const PROMPT_TEXT: String = "Ride the Mula"
const GROUP: StringName = &"mounts"
const SUMMON_SPEED: float = 32.0
## Altura do arco do voo de chamada, por metro de distância (com mínimo e máximo).
const SUMMON_ARC_PER_METER: float = 0.25
const SUMMON_ARC_LIMITS: Vector2 = Vector2(6.0, 40.0)
## Pousa a este tanto de quem chamou, ao lado e um pouco à frente.
const SUMMON_LANDING_OFFSET: Vector3 = Vector3(1.8, 0.0, 1.2)
const SUMMON_TURN_SPEED: float = 6.0
const SUMMON_MAX_PITCH: float = 0.32
## Até onde ela procura o chão para descer quando o cavaleiro apeia no ar.
const GROUND_PROBE: float = 400.0
## Chamada, ela procura o chão do pouso a partir desta altura acima dos pés de quem chamou: numa
## encosta o lado do pouso fica mais alto, e pousar na altura de quem chamou a enterrava no morro.
const SUMMON_GROUND_REACH: float = 4.0

var _player_near: PlayerController
var _rider: PlayerController
var _flight_start: Vector3
var _flight_target: Vector3
var _flight_arc: float = 0.0
var _flight_progress: float = 1.0
var _flight_length: float = 0.0

@onready var _mula: MulaSemCabeca = get_parent() as MulaSemCabeca
@onready var _prompt: Label3D = $Prompt


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	set_physics_process(false)
	_prompt.text = InputHints.prompt(PROMPT_ACTION, PROMPT_TEXT)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_mula.rider_left.connect(_on_rider_left)
	_refresh_prompt()


func _unhandled_input(event: InputEvent) -> void:
	var player: PlayerController = _rider if _rider != null else _player_near

	if player == null or not event.is_action_pressed(&"interact") or is_flying_to_caller():
		return

	get_viewport().set_input_as_handled()
	toggle_ride(player)


## Monta o jogador na mula ou, se ele já está montado, apeia.
func toggle_ride(player: PlayerController) -> void:
	if _rider != null:
		_rider.dismount()

		return

	_rider = player
	player.ride(_mula)
	_refresh_prompt()


func is_ridden() -> bool:
	return _rider != null


## Chamada: de onde estiver, a mula voa até ao lado de quem chamou.
func summon_to(caller: Node3D) -> void:
	var side: Vector3 = caller.global_basis * SUMMON_LANDING_OFFSET
	var beside: Vector3 = caller.global_position + Vector3(side.x, 0.0, side.z)
	var target: Vector3 = _ground_under(beside, SUMMON_GROUND_REACH)
	var distance: float = _mula.global_position.distance_to(target)

	if _rider != null:
		return

	_fly_to(
		target, clampf(distance * SUMMON_ARC_PER_METER, SUMMON_ARC_LIMITS.x, SUMMON_ARC_LIMITS.y)
	)


func _descend_to_ground() -> void:
	var start: Vector3 = _mula.global_position
	var ground: Vector3 = _ground_under(start, 1.0)

	if ground != start:
		_fly_to(ground, 0.0)


## O chão embaixo de point, procurado de reach acima dele para baixo (sem chão: o próprio ponto).
func _ground_under(point: Vector3, reach: float) -> Vector3:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * reach, point + Vector3.DOWN * GROUND_PROBE, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	return point if hit.is_empty() else hit.position


func _fly_to(target: Vector3, arc: float) -> void:
	_flight_start = _mula.global_position
	_flight_target = target
	_flight_length = maxf(_flight_start.distance_to(_flight_target), 0.01)
	_flight_arc = arc
	_flight_progress = 0.0
	_mula.is_airborne = true
	_mula.play_animation(MulaSemCabeca.RUN_ANIMATION)
	set_physics_process(true)


func is_flying_to_caller() -> bool:
	return _flight_progress < 1.0


func _physics_process(delta: float) -> void:
	var previous: Vector3 = _mula.global_position
	var heading: Vector3
	var next_position: Vector3

	_flight_progress = minf(_flight_progress + SUMMON_SPEED * delta / _flight_length, 1.0)
	next_position = summon_flight_point(
		_flight_start, _flight_target, _flight_arc, _flight_progress
	)
	heading = next_position - previous
	_mula.global_position = next_position

	var flat_speed: float = Vector2(heading.x, heading.z).length()

	if flat_speed > 0.001:
		_mula.global_rotation.y = lerp_angle(
			_mula.global_rotation.y, atan2(heading.x, heading.z), SUMMON_TURN_SPEED * delta
		)
		var pitch: float = clampf(
			-atan2(heading.y, flat_speed), -SUMMON_MAX_PITCH, SUMMON_MAX_PITCH
		)
		_mula.rotation.x = lerp_angle(_mula.rotation.x, pitch, SUMMON_TURN_SPEED * delta)

	if _flight_progress < 1.0:
		return

	_mula.rotation.x = 0.0
	_mula.is_airborne = false
	_mula.play_animation(MulaSemCabeca.IDLE_ANIMATION)
	set_physics_process(false)


## Ponto do voo de chamada: reta do começo ao alvo com um arco (seno) por cima.
static func summon_flight_point(
	start: Vector3, target: Vector3, arc: float, progress: float
) -> Vector3:
	return start.lerp(target, progress) + Vector3.UP * arc * sin(progress * PI)


## Quem apeia nem sempre passa por toggle_ride: a morte e o teletransporte também tiram da mula.
func _on_rider_left(was_airborne: bool) -> void:
	_rider = null
	_refresh_prompt()

	if was_airborne:
		_descend_to_ground()


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_player_near = body as PlayerController
		_refresh_prompt()


func _on_body_exited(body: Node3D) -> void:
	if body == _player_near:
		_player_near = null
		_refresh_prompt()


func _refresh_prompt() -> void:
	_prompt.visible = _player_near != null and _rider == null
