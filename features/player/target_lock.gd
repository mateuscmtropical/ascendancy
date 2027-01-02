class_name TargetLock
extends Node
## Trava a mira num bicho: o botão do meio do mouse (lock_target) trava no bicho mais perto do meio
## da tela e solta de novo. Travada, a câmera segue o alvo sozinha e o mouse, em vez de girar a
## câmera, troca o alvo: um empurrão para um lado passa para o bicho mais perto naquele lado da
## tela. Parado, o corpo vira para o alvo (PlayerController.lock_facing) e os golpes vão na direção
## dele, mais baixo ou mais alto (UnarmedFighter.aim_point). O alvo leva um ponto branco no
## peito (LockDot, pedido do dono de 13/12), o único sinal de qual bicho está travado. Quando o
## alvo morre a trava passa sozinha para o bicho vivo mais perto do meio da tela, dentro do
## alcance (pedido do dono, 08/12); sem nenhum, ou com o alvo longe, solta.

const GROUP: StringName = &"lock_targets"
const ACTION: StringName = &"lock_target"
## Até onde trava, e longe quanto solta (um pouco mais, para não piscar na borda).
const LOCK_RANGE: float = 25.0
const RELEASE_RANGE: float = 30.0
## Ângulo máximo entre o meio da tela e o bicho para travar nele.
const LOCK_CONE_DEGREES: float = 50.0
## Altura do ponto do alvo que a câmera olha (o peito de um bicho médio).
const AIM_HEIGHT: float = 0.6
## Quanto a câmera corre atrás do alvo (por segundo) e o máximo que ela levanta o olhar.
const TURN_RATE: float = 8.0
const HIGHEST_PITCH: float = 0.15
## Nem baixa o olhar além disto: com o alvo colado a câmera subia até olhar de cima.
const LOWEST_PITCH: float = -0.35
## A inclinação conta o alvo a pelo menos PITCH_FLOOR_DISTANCE no chão: perto, cada passo do bicho
## mudava muito o ângulo e a câmera balançava para cima e para baixo (revisão de 13/12). Número do
## Claude, dono não escolheu.
const PITCH_FLOOR_DISTANCE: float = 5.0
## O voo do alvo (CreatureShape.aloft) até esta altura (m) não mexe no olhar; o que passa dela o
## levanta: o chefe que fica no ar antes de cair no jogador saía pelo alto da tela. Número do
## Claude, dono não escolheu.
const FLIGHT_UNSEEN: float = 0.5
## Alvo a menos de NEAR_RANGE do jogador: a câmera gira atrás dele cada vez mais devagar (colado,
## para). Sem isso, rolar por cima do bicho dava meia-volta num quadro e o bicho tapava a tela.
const NEAR_RANGE: float = 2.5
const YAW_PER_SECOND: float = 7.0
## Empurrão do mouse (pixels) que troca o alvo; o que sobra some aos poucos.
const SWITCH_PIXELS: float = 140.0
const PUSH_FADE_PER_SECOND: float = 3.0
## Toques curtos de travar, trocar e soltar (tools_src/compose_lock_sounds.py).
const LOCK_SOUND: AudioStream = preload("res://art/audio/lock_on.wav")
const SWITCH_SOUND: AudioStream = preload("res://art/audio/lock_switch.wav")
const RELEASE_SOUND: AudioStream = preload("res://art/audio/lock_off.wav")
const SOUND_BUS: StringName = &"Effects"

@export var player: PlayerController
@export var camera: PlayerCamera

## A mira é só do jogador (o arco de BowSpell): a trava solta e não pega ninguém.
var is_off: bool = false:
	set(value):
		is_off = value

		if is_off and _target != null:
			release()

var _target: CreatureBody
var _push: Vector2 = Vector2.ZERO
var _look_point: Vector3
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _dot: LockDot = LockDot.new()
var _cached_fighter: UnarmedFighter


func _ready() -> void:
	_sound.bus = SOUND_BUS
	add_child(_sound)
	add_child(_dot)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()

		return

	if event is InputEventMouseMotion and _target != null:
		push((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _push != Vector2.ZERO:
		_push = _push.move_toward(Vector2.ZERO, SWITCH_PIXELS * PUSH_FADE_PER_SECOND * delta)

	if _target == null:
		if camera.lock_focus != Vector3.INF:
			camera.lock_focus = Vector3.INF

		return

	if not _is_lockable(_target, RELEASE_RANGE):
		_lose_target()

	_dot.follow(_target)
	camera.lock_focus = _target.global_position if _target != null else Vector3.INF

	if _target == null:
		return

	var weight: float = 1.0 - exp(-TURN_RATE * delta)
	var to_target: Vector3 = _flat(_target.global_position - player.global_position)

	_look_point = _look_point.lerp(_seen_of(_target), weight)
	camera.look_toward(
		_steady_pitch_point(_look_point),
		HIGHEST_PITCH,
		LOWEST_PITCH,
		YAW_PER_SECOND * delta * smoothstep(0.0, NEAR_RANGE, to_target.length())
	)
	player.lock_facing = to_target
	_fighter().aim_point = _aim_of(_target)


## Trava no bicho mais perto do meio da tela ou, já travada, solta.
func toggle() -> void:
	if _target != null:
		release()

		return

	if is_off:
		return

	_lock_on(_nearest_to_center())


func release() -> void:
	if _target != null and is_instance_valid(_target):
		_target.mark(false)

	if _target != null:
		_play(RELEASE_SOUND)

	_target = null
	_dot.follow(null)
	_push = Vector2.ZERO
	player.lock_facing = Vector3.ZERO
	_fighter().aim_point = Vector3.INF


## Onde as magias e os golpes miram no alvo travado; Vector3.INF sem trava.
func aim_point() -> Vector3:
	return _aim_of(_target) if _target != null and is_instance_valid(_target) else Vector3.INF


func target() -> CreatureBody:
	return _target


## O ponto branco do alvo (à mostra só com a trava).
func dot() -> LockDot:
	return _dot


## Mouse travado: soma o empurrão e, passando de SWITCH_PIXELS, troca para o bicho daquele lado.
func push(relative: Vector2) -> void:
	var next: CreatureBody

	_push += relative

	if _push.length() < SWITCH_PIXELS:
		return

	next = _nearest_toward(_push.normalized())
	_push = Vector2.ZERO

	if next != null:
		_target.mark(false)
		_lock_on(next)


## O alvo saiu: morto (fora do grupo), a trava vai para o próximo; longe, solta.
func _lose_target() -> void:
	var was_killed: bool = not is_instance_valid(_target) or not _target.is_in_group(GROUP)
	var next: CreatureBody = _nearest_to_center() if was_killed else null

	if next == null:
		release()

		return

	if is_instance_valid(_target):
		_target.mark(false)

	_lock_on(next)


func _lock_on(body: CreatureBody) -> void:
	var lens: Camera3D = camera.lens()

	if body == null:
		return

	_play(SWITCH_SOUND if _target != null else LOCK_SOUND)

	if _target == null:
		_look_point = lens.global_position - lens.global_basis.z * LOCK_RANGE * 0.5

	_target = body
	_target.mark(true)
	_dot.follow(body)


func _nearest_to_center() -> CreatureBody:
	var lens: Camera3D = camera.lens()
	var forward: Vector3 = -lens.global_basis.z
	var best: CreatureBody
	var best_angle: float = deg_to_rad(LOCK_CONE_DEGREES)

	for candidate in get_tree().get_nodes_in_group(GROUP):
		var body: CreatureBody = candidate as CreatureBody
		var angle: float

		if body == null or not _is_lockable(body, LOCK_RANGE):
			continue

		angle = forward.angle_to(_aim_of(body) - lens.global_position)

		if angle < best_angle:
			best = body
			best_angle = angle

	return best


## O bicho na tela mais perto do alvo de agora andando para direction (pixels da tela); o que fica
## muito de lado conta como mais longe.
func _nearest_toward(direction: Vector2) -> CreatureBody:
	var lens: Camera3D = camera.lens()
	var from: Vector2 = lens.unproject_position(_aim_of(_target))
	var best: CreatureBody
	var best_score: float = INF

	for candidate in get_tree().get_nodes_in_group(GROUP):
		var body: CreatureBody = candidate as CreatureBody
		var aim: Vector3
		var distance: float
		var offset: Vector2
		var along: float
		var score: float

		if body == null or body == _target or not _is_lockable(body, LOCK_RANGE):
			continue

		aim = _aim_of(body)

		if lens.is_position_behind(aim):
			continue

		offset = lens.unproject_position(aim) - from
		along = offset.dot(direction)
		if along <= 0.0:
			continue

		distance = offset.length()
		score = distance * (2.0 - along / maxf(distance, 1.0))

		if score < best_score:
			best = body
			best_score = score

	return best


func _is_lockable(body: CreatureBody, reach: float) -> bool:
	if not is_instance_valid(body) or not body.is_inside_tree() or not body.is_in_group(GROUP):
		return false

	return player.global_position.distance_to(body.global_position) <= reach


func _aim_of(body: CreatureBody) -> Vector3:
	return body.global_position + Vector3.UP * (AIM_HEIGHT + CreatureShape.aloft(body))


## Para onde a câmera olha: o mesmo ponto, mas sem subir nos primeiros metros de um voo.
func _seen_of(body: CreatureBody) -> Vector3:
	var flight: float = CreatureShape.aloft(body)

	return _aim_of(body) + Vector3.DOWN * minf(flight, FLIGHT_UNSEEN)


## point empurrado no chão para longe da câmera até PITCH_FLOOR_DISTANCE, na mesma altura e direção.
func _steady_pitch_point(point: Vector3) -> Vector3:
	var flat: Vector3 = _flat(point - camera.global_position)
	var flat_length: float = flat.length()

	if flat_length >= PITCH_FLOOR_DISTANCE or flat_length < 0.001:
		return point

	return point + flat * (PITCH_FLOOR_DISTANCE / flat_length - 1.0)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()


func _fighter() -> UnarmedFighter:
	if _cached_fighter == null:
		_cached_fighter = player.get_node("UnarmedFighter") as UnarmedFighter

	return _cached_fighter
