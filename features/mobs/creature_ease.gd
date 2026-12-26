class_name CreatureEase
extends RefCounted
## O bicho calmo e longe do herói pensa menos vezes por segundo, e fora da vista não se anima. O
## passo que ele dá de uma vez é repartido pelos quadros seguintes (share_out), então ele anda liso
## em qualquer distância. Quem caça, foge, apanha ou está perto pensa em todo passo, como sempre.
## O dono pediu fps sem perder qualidade (25/12): os 48 vivos de CreatureRings passeando a 45 m ou
## mais custavam 5 ms por quadro só de script.

## Até aqui (m) ninguém descansa: passa da vista de quem ataca o herói (CreatureStats).
const AWAKE: float = 30.0
## Distância (m) -> de quantos em quantos passos de física ele pensa e se anima (0: em todo quadro
## de tela). A 55 m um bicho de 1,5 m tem 20 pixels em 1080p.
const TIERS: Array[Vector3] = [Vector3(85.0, 9, 3), Vector3(55.0, 6, 2), Vector3(AWAKE, 4, 0)]
## Fora da tela a menos disto (m) ele ainda se anima: a sombra dele pode estar na tela.
const SHADOW_REACH: float = 22.0
## Folga (m) para o corpo que só entra em parte na tela.
const BODY: float = 4.0

static var _seen_at: int = -1
static var _eye: Vector3
static var _ahead: Vector3
## Cosseno do canto da tela; -2, sem câmera: tudo está à vista.
static var _corner: float = -2.0
## Quantas vezes um bicho pensou (testes).
static var _thoughts: int = 0

var _creature: Creature
var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _stride: int = 1
var _wait: int = 0
var _owed: float = 0.0
var _step: Vector3 = Vector3.ZERO
var _turn: float = 0.0
var _is_by_hand: bool = false
var _pose_owed: float = 0.0
## De quantos em quantos passos a pose anda agora; 0, nenhum (fora da vista) ou todos (perto).
var _pose_every: int = 0


func _init(creature: Creature) -> void:
	_creature = creature
	_player = creature._body._animation_player
	_skeleton = creature._body._head_skeleton


static func thoughts() -> int:
	return _thoughts


## Chamado em todo passo de física: os segundos que ele tem para viver agora, ou zero se é a vez de
## só seguir andando (o caminho curto, que roda para o bando inteiro).
func wait(delta: float) -> float:
	var tier: Vector3
	var spent: float

	_owed += delta
	_pose_owed += delta
	_wait -= 1

	if _wait > 0 and _creature._mood == Creature.Mood.WANDER:
		if _step != Vector3.ZERO:
			_creature.global_position += _step

		if _turn != 0.0:
			_creature.global_rotation.y += _turn

		if _pose_every > 0 and _wait % _pose_every == 0:
			_catch_up()

		return 0.0

	tier = _tier()
	_animate(tier)
	spent = _owed
	_owed = 0.0
	_wait = int(tier.y)

	# Cada um num passo, para o bando inteiro não pensar no mesmo quadro.
	if _wait != _stride:
		_stride = _wait
		_wait = 1 + _creature.get_instance_id() % _stride

	_thoughts += 1

	return spent


## Alguém o vê de perto o bastante para reparar nos pés dele (CreatureFeet)?
func is_watched() -> bool:
	_look_once()

	return (
		_corner < -1.0
		or (
			_is_in_view(_creature.global_position)
			and _eye.distance_squared_to(_creature.global_position) < AWAKE * AWAKE
		)
	)


## Morreu ou foi chamado para uma cena: volta a se animar sozinho, já.
func wake() -> void:
	_hand_over(false)
	_wait = 0
	_step = Vector3.ZERO
	_turn = 0.0


## Depois de pensar: o que ele andou e virou desde from e yaw sai aos poucos até ele pensar de novo.
func share_out(from: Vector3, yaw: float) -> void:
	if _wait <= 1:
		_step = Vector3.ZERO
		_turn = 0.0

		return

	_step = (_creature.global_position - from) / _wait
	_turn = angle_difference(yaw, _creature.global_rotation.y) / _wait

	if _step != Vector3.ZERO:
		_creature.global_position = from + _step

	if _turn != 0.0:
		_creature.global_rotation.y = yaw + _turn


func _tier() -> Vector3:
	var distance_squared: float

	if _creature.prey == null or not _creature.is_calm():
		return Vector3(0.0, 1, 0)

	distance_squared = _creature.global_position.distance_squared_to(_creature.prey.global_position)

	for tier in TIERS:
		if distance_squared > tier.x * tier.x:
			return tier

	return Vector3(sqrt(distance_squared), 1, 0)


## Fora da vista, parado na pose; longe, a pose anda de tantos em tantos passos; perto, quem anima é
## o próprio AnimationPlayer, em todo quadro de tela.
func _animate(tier: Vector3) -> void:
	var is_seen: bool = tier.x < SHADOW_REACH or _is_in_view(_creature.global_position)

	_pose_every = int(tier.z) if is_seen else 0

	if _player == null:
		return

	_hand_over(not is_seen or tier.z > 0.0)

	if is_seen and _is_by_hand:
		_catch_up()


func _hand_over(is_by_hand: bool) -> void:
	if is_by_hand == _is_by_hand:
		return

	_is_by_hand = is_by_hand

	# O tempo contado enquanto o AnimationPlayer andava sozinho já passou.
	if is_by_hand:
		_pose_owed = 0.0
	else:
		_catch_up()

	_player.callback_mode_process = (
		AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if is_by_hand
		else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	)

	if _skeleton != null:
		_skeleton.modifier_callback_mode_process = (
			Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
			if is_by_hand
			else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
		)


## A pose de agora, com o tempo que passou enquanto ninguém a via.
func _catch_up() -> void:
	# A armadura que dorme como estátua tem o AnimationPlayer desligado.
	if _pose_owed <= 0.0 or _player == null or not _player.active:
		_pose_owed = 0.0

		return

	# Clipe acabado: avançar não muda a pose e custa caro (CharacterModel._process).
	if _player.is_playing():
		_player.advance(_pose_owed)

	if _skeleton != null:
		_skeleton.advance(_pose_owed)

	_pose_owed = 0.0


func _is_in_view(spot: Vector3) -> bool:
	var way: Vector3

	_look_once()

	if _corner < -1.0:
		return true

	way = spot - _eye

	return way.dot(_ahead) > way.length() * _corner - BODY


## A câmera de agora, lida uma vez por passo de física para todos.
func _look_once() -> void:
	var camera: Camera3D
	var frame: int = Engine.get_physics_frames()
	var size: Vector2

	if frame == _seen_at:
		return

	_seen_at = frame
	_corner = -2.0
	camera = _creature.get_viewport().get_camera_3d()

	if camera == null or camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return

	size = _creature.get_viewport().get_visible_rect().size
	_eye = camera.global_position
	_ahead = -camera.global_basis.z
	_corner = cos(atan(tan(deg_to_rad(camera.fov) * 0.5) * size.length() / maxf(size.y, 1.0)))
