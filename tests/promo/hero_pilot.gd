class_name HeroPilot
extends Node
## Mãos de quem joga, para os vídeos de divulgação: tudo o que a heroína faz passa pelas mesmas
## entradas do teclado e do mouse do jogo (ações injetadas e o giro da PlayerCamera), então cada
## passo, pulo, golpe, magia, montaria e voo toca o clipe de verdade, sem teleporte e sem
## deslizar. O diretor chama os comandos e advance(delta) a cada quadro de física.
## - go_to(pontos, postura): segue os pontos virando a câmera do jogo para o próximo e segurando
##   frente (e Shift/Ctrl pela postura); no voo também inclina a câmera para a altura do ponto.
## - tap/hold/double_tap(ação): toques de tecla (o duplo sai em quadros seguidos, como dedo rápido).
## - cast(índice da roda, alvo, segundos de carga): segura E, aponta a fatia, clica, carrega
##   mirando no alvo e solta; a roda e a mira não aparecem no vídeo.
## - face(alvo): vira câmera e corpo para um ponto, sem andar; look_up(graus): ergue o olhar.
## - mount_when_near(): espera a Mula chamada pousar ao alcance e aperta E (montar de verdade).
## - set_mood(nome): expressão de descanso do rosto.

signal arrived
signal cast_released

enum Stance { WALK, TROT, RUN }

const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"walk", &"sprint"]
const STANCE_KEYS: Dictionary[Stance, Array] = {
	Stance.WALK: [&"move_forward", &"walk"],
	Stance.TROT: [&"move_forward"],
	Stance.RUN: [&"move_forward", &"sprint"],
}
const STANCE_BY_NAME: Dictionary[String, Stance] = {
	"walk": Stance.WALK,
	"trot": Stance.TROT,
	"run": Stance.RUN,
}
## Até esta distância de um ponto da tabela a navmesh da vila vale para ele.
const NAVMESH_REACH: float = 4.0
## Travada: abaixo desta velocidade (m/s) por BLOCKED_SECONDS desvia DETOUR_ANGLE de lado por
## DETOUR_SECONDS; passado GIVE_UP_SECONDS desiste do ponto.
const BLOCKED_SPEED: float = 0.6
const BLOCKED_SECONDS: float = 0.3
const DETOUR_ANGLE: float = deg_to_rad(75.0)
const DETOUR_SECONDS: float = 0.5
const GIVE_UP_SECONDS: float = 1.6
const PATH_LOOKAHEAD: float = 3.0
const ARRIVE_DISTANCE: float = 1.2
const FLY_ARRIVE_DISTANCE: float = 6.0
const TURN_RATE: float = 3.2
const PITCH_RATE: float = 2.0
const TAP_SECONDS: float = 0.08
const WHEEL_OPEN_WAIT: float = SpellWheel.OPEN_HOLD_SECONDS + 0.05
## Direção do ponteiro na roda para cada fatia (topo = 0, em volta do relógio).
const SLICE_POINTER: Array[Vector2] = [
	Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT
]
const CLEAVE_SLICE: int = 1
const STROKE_STEPS: int = 20
const EYE_HEIGHT: float = 1.6
const MOOD_BY_NAME: Dictionary[String, FaceAnimator.Mood] = {
	"neutral": FaceAnimator.Mood.NEUTRAL,
	"happy": FaceAnimator.Mood.HAPPY,
	"focused": FaceAnimator.Mood.FOCUSED,
	"effort": FaceAnimator.Mood.EFFORT,
	"pain": FaceAnimator.Mood.PAIN,
	"surprised": FaceAnimator.Mood.SURPRISED,
	"sad": FaceAnimator.Mood.SAD,
}

var is_casting: bool = false

var _player: PlayerController
var _camera_yaw: PlayerCamera
var _camera_pitch: Node3D
var _wheel: SpellWheel
var _route: Array[Vector3] = []
var _waypoint: int = 0
var _stance: Stance = Stance.TROT
var _held_keys: Dictionary[StringName, float] = {}
## Teclas de toque duplo: cada uma aperta, solta e aperta em quadros de física seguidos.
var _double_taps: Dictionary[StringName, int] = {}
var _aim_target: Vector3 = Vector3.ZERO
var _cast_steps: Array[Dictionary] = []
var _cast_elapsed: float = 0.0
var _has_aim: bool = false
var _is_waiting_to_mount: bool = false
var _look_up_pitch: float = NAN
var _last_steer_position: Vector3 = Vector3.ZERO
var _blocked_seconds: float = 0.0
var _detour_left: float = 0.0
var _detour_side: float = 1.0
var _model: CharacterModel


func setup(player: PlayerController) -> void:
	_player = player
	_camera_yaw = player.get_node("CameraYaw") as PlayerCamera
	_camera_pitch = _camera_yaw.get_node("CameraPitch") as Node3D
	_wheel = player.get_node("SpellWheel") as SpellWheel
	_model = player.get_node("CharacterModel") as CharacterModel
	_player.is_input_enabled = true
	_learn_every_spell(player.get_node("PlayerCombat") as PlayerCombat)


## The trailer's hero knows every spell of the wheel (the explosion asks for more intelligence
## than a new hero has, HeroAttributes.INTELLIGENCE_BY_SPELL).
static func _learn_every_spell(combat: PlayerCombat) -> void:
	var asks: int = HeroAttributes.intelligence_for(&"ExplosionSpell") - HeroAttributes.START_LEVEL

	combat.unspent_points += asks
	combat.spend_points({HeroAttributes.Stat.INTELLIGENCE: asks})


## A pé, onde há navmesh (a vila inteira), os pontos são ligados por ela e cada ponto vai para o
## chão andável mais perto: ruas, escadas, portas, desviando de parede, canteiro e banco como quem
## joga. Fora da vila (nenhuma navmesh perto) e no ar/montada vão retos.
func go_to(points: Array, stance_name: String, _use_navmesh: bool = true) -> void:
	var navigation_map: RID = _player.get_world_3d().navigation_map
	var from: Vector3 = _player.global_position

	_route.clear()
	_waypoint = 0
	_has_aim = false
	_look_up_pitch = NAN
	_stance = STANCE_BY_NAME.get(stance_name, Stance.TROT)

	for point: Vector3 in points:
		var walkable: Vector3 = NavigationServer3D.map_get_closest_point(navigation_map, point)
		var is_on_navmesh: bool = (
			not _is_airborne()
			and not _player.is_riding()
			and walkable.distance_to(point) < NAVMESH_REACH
		)

		if is_on_navmesh:
			_route.append_array(
				NavigationServer3D.map_get_path(navigation_map, from, walkable, true)
			)
			point = walkable

		_route.append(point)
		from = point


## Andando (rota com pontos pela frente e não esperando a mula).
func is_steering() -> bool:
	return _waypoint < _route.size() and not _is_waiting_to_mount


func stop() -> void:
	_route.clear()
	_release_move_keys()


func tap(action: StringName) -> void:
	hold(action, TAP_SECONDS)


func hold(action: StringName, seconds: float) -> void:
	_send_action(action, true)
	_held_keys[action] = seconds


func double_tap(action: StringName) -> void:
	_double_taps[action] = 0


func face(target: Vector3) -> void:
	_aim_target = target
	_has_aim = true
	_look_up_pitch = NAN


func look_up(pitch_degrees: float) -> void:
	_has_aim = false
	_look_up_pitch = deg_to_rad(pitch_degrees)


func mount_when_near() -> void:
	_is_waiting_to_mount = true


func set_mood(mood_name: String) -> void:
	_model.rest_expression(MOOD_BY_NAME.get(mood_name, FaceAnimator.Mood.NEUTRAL))


func cast(slice_index: int, target: Vector3, charge_seconds: float) -> void:
	stop()
	face(target)
	is_casting = true
	_cast_elapsed = 0.0
	_send_action(SpellWheel.WHEEL_ACTION, true)
	_cast_steps = [
		{"at": WHEEL_OPEN_WAIT, "do": _point_wheel.bind(slice_index)},
		{"at": WHEEL_OPEN_WAIT + 0.02, "do": _send_action.bind(SpellWheel.CAST_ACTION, true)},
		{"at": WHEEL_OPEN_WAIT + 0.04, "do": _send_action.bind(SpellWheel.WHEEL_ACTION, false)},
	]

	if slice_index == CLEAVE_SLICE:
		_draw_cleave(charge_seconds)

	_cast_steps.append({"at": WHEEL_OPEN_WAIT + charge_seconds, "do": _release_cast})


## O corte se desenha: o primeiro clique arma, o segundo segura e o mouse risca de lado a lado.
func _draw_cleave(charge_seconds: float) -> void:
	var from: float = WHEEL_OPEN_WAIT + 0.3

	_cast_steps.append({"at": from - 0.2, "do": _send_action.bind(SpellWheel.CAST_ACTION, false)})
	_cast_steps.append({"at": from - 0.1, "do": _aim_stroke})
	_cast_steps.append({"at": from, "do": _send_action.bind(SpellWheel.CAST_ACTION, true)})

	for step in STROKE_STEPS:
		var at: float = lerpf(from + 0.05, WHEEL_OPEN_WAIT + charge_seconds - 0.1, step / 20.0)

		_cast_steps.append({"at": at, "do": _stroke})


func _aim_stroke() -> void:
	if _wheel.armed_spell != null:
		_wheel.armed_spell.call(&"aim_stroke", Vector2(-420.0, -120.0))


func _stroke() -> void:
	if _wheel.draws_stroke():
		_wheel.charging_spell.call(&"draw_stroke", Vector2(42.0, 12.0))


## Solta tudo. Uma magia ainda carregando apaga (como o botão direito no jogo) em vez de disparar:
## senão a explosão segurada até o fim da tomada cairia já na próxima.
func release_all() -> void:
	if _wheel.charging_spell != null:
		_wheel.cancel_cast()

	_release_move_keys()

	for action in _held_keys.keys():
		_send_action(action, false)

	_held_keys.clear()
	_double_taps.clear()
	_cast_steps.clear()
	is_casting = false
	_has_aim = false
	_is_waiting_to_mount = false
	_look_up_pitch = NAN


func advance(delta: float) -> void:
	_wheel.visible = false
	_advance_double_taps()
	_release_finished_keys(delta)
	_advance_cast(delta)
	_steer(delta)
	_turn_toward_aim(delta)
	_raise_gaze(delta)
	_try_mount()


func _try_mount() -> void:
	if not _is_waiting_to_mount or _player.is_riding():
		_is_waiting_to_mount = false

		return

	for mount in get_tree().get_nodes_in_group(MulaMount.GROUP):
		var mula_mount: MulaMount = mount as MulaMount

		if mula_mount.overlaps_body(_player) and not mula_mount.is_flying_to_caller():
			tap(&"interact")
			_is_waiting_to_mount = false

			return


func _raise_gaze(delta: float) -> void:
	var pitch_step: float

	if is_nan(_look_up_pitch):
		return

	pitch_step = (_look_up_pitch - _camera_pitch.rotation.x) * minf(1.0, PITCH_RATE * 0.5 * delta)
	_camera_yaw.rotate_by_mouse(Vector2(0.0, -pitch_step) / PlayerCamera.MOUSE_SENSITIVITY)


func _steer(delta: float) -> void:
	var arrive: float = FLY_ARRIVE_DISTANCE if _is_airborne() else ARRIVE_DISTANCE
	var offset: Vector3

	if _is_waiting_to_mount:
		_release_move_keys()

		return

	if _waypoint >= _route.size():
		if not _route.is_empty():
			_route.clear()
			_release_move_keys()
			arrived.emit()

		return

	offset = _route[_waypoint] - _player.global_position

	if not _is_airborne():
		offset.y = 0.0
		_skip_close_corners()
		offset = _point_ahead_on_route() - _player.global_position
		offset.y = 0.0

	if offset.length() < arrive:
		_waypoint += 1

		return

	_turn_camera_toward(_around_obstacle(offset, delta), delta)
	_press_stance()


## A pé ela mira um ponto PATH_LOOKAHEAD à frente na rota, como quem segue um caminho: mirando
## cada quina da navmesh (às vezes a 2 m), a curva dela correndo é maior e ela gira em volta.
func _skip_close_corners() -> void:
	var is_last: bool = _waypoint >= _route.size() - 1
	var corner: Vector3 = _route[_waypoint] - _player.global_position

	corner.y = 0.0

	if not is_last and corner.length() < PATH_LOOKAHEAD:
		_waypoint += 1


func _point_ahead_on_route() -> Vector3:
	var left: float = PATH_LOOKAHEAD
	var from: Vector3 = _player.global_position
	var leg: Vector3

	for corner: Vector3 in _route.slice(_waypoint):
		leg = Vector3(corner.x - from.x, 0.0, corner.z - from.z)

		if leg.length() >= left:
			return from + leg.normalized() * left

		left -= leg.length()
		from = corner

	return _route[-1]


## Como quem joga: travada contra algo (andando sem sair do lugar), desvia de lado por um instante,
## trocando o lado a cada tentativa; presa demais, larga o ponto e segue para o próximo.
func _around_obstacle(offset: Vector3, delta: float) -> Vector3:
	var moved: float = (_player.global_position - _last_steer_position).length()

	_last_steer_position = _player.global_position

	if _is_airborne():
		return offset

	if _detour_left > 0.0:
		_detour_left -= delta

		return offset.rotated(Vector3.UP, DETOUR_ANGLE * _detour_side)

	_blocked_seconds = _blocked_seconds + delta if moved < BLOCKED_SPEED * delta else 0.0

	if _blocked_seconds > GIVE_UP_SECONDS:
		_blocked_seconds = 0.0
		_waypoint += 1
	elif _blocked_seconds > BLOCKED_SECONDS:
		_detour_left = DETOUR_SECONDS
		_detour_side = -_detour_side

	return offset


func _is_airborne() -> bool:
	return _player.is_flying or (_player.is_riding() and not _player.is_on_floor())


func _press_stance() -> void:
	var keys: Array = STANCE_KEYS[_stance]

	for action in MOVE_ACTIONS:
		if action in keys:
			Input.action_press(action)
		else:
			Input.action_release(action)


func _release_move_keys() -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)


## Vira a câmera do jogo (como o mouse) para o rumo; o corpo segue pelo próprio giro do jogo.
func _turn_camera_toward(direction: Vector3, delta: float) -> void:
	var flat: float = Vector2(direction.x, direction.z).length()
	var wanted_yaw: float = atan2(-direction.x, -direction.z)
	var wanted_pitch: float = atan2(direction.y, maxf(flat, 0.01)) if _is_airborne() else -0.15
	var yaw_step: float = (
		angle_difference(_camera_yaw.global_rotation.y, wanted_yaw) * minf(1.0, TURN_RATE * delta)
	)
	var pitch_step: float = (
		(wanted_pitch - _camera_pitch.rotation.x) * minf(1.0, PITCH_RATE * delta)
	)

	_camera_yaw.rotate_by_mouse(Vector2(-yaw_step, -pitch_step) / PlayerCamera.MOUSE_SENSITIVITY)


## Mira: a câmera do jogo aponta o alvo para o aim_point da magia cair nele.
func _turn_toward_aim(delta: float) -> void:
	var eye: Vector3 = _player.global_position + Vector3.UP * EYE_HEIGHT
	var direction: Vector3 = _aim_target - eye
	var flat: float = Vector2(direction.x, direction.z).length()
	var wanted_yaw: float = atan2(-direction.x, -direction.z)
	var wanted_pitch: float = atan2(direction.y, maxf(flat, 0.01))
	var share: float = minf(1.0, TURN_RATE * 2.0 * delta)
	var yaw_step: float
	var pitch_step: float

	if not _has_aim or not _route.is_empty():
		return

	yaw_step = angle_difference(_camera_yaw.global_rotation.y, wanted_yaw) * share
	pitch_step = (wanted_pitch - _camera_pitch.rotation.x) * share
	_camera_yaw.rotate_by_mouse(Vector2(-yaw_step, -pitch_step) / PlayerCamera.MOUSE_SENSITIVITY)


func _point_wheel(slice_index: int) -> void:
	_wheel.point(SLICE_POINTER[slice_index] * SpellWheel.AIM_REACH)


func _release_cast() -> void:
	_send_action(SpellWheel.CAST_ACTION, false)
	is_casting = false
	cast_released.emit()


func _advance_cast(delta: float) -> void:
	if _cast_steps.is_empty():
		return

	_cast_elapsed += delta

	while not _cast_steps.is_empty() and _cast_elapsed >= float(_cast_steps[0]["at"]):
		var step: Dictionary = _cast_steps.pop_front()

		(step["do"] as Callable).call()


## Quadro 0 aperta, 1 solta, 2 aperta, 3 solta: o jogo lê dois toques seguidos.
func _advance_double_taps() -> void:
	for action in _double_taps.keys():
		var frame: int = _double_taps[action]

		_send_action(action, frame % 2 == 0)
		_double_taps[action] = frame + 1

		if frame >= 3:
			_double_taps.erase(action)


func _release_finished_keys(delta: float) -> void:
	for action in _held_keys.keys():
		_held_keys[action] -= delta

		if _held_keys[action] <= 0.0:
			_send_action(action, false)
			_held_keys.erase(action)


func _send_action(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
