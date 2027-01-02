class_name PlayerCamera
extends Node3D
## Câmera de terceira pessoa do jogador (nó CameraYaw): o mouse gira o yaw e o pitch; o braço do
## ombro e o braço de trás são esferas que encostam nas paredes. Olhando para cima o braço encurta
## e o pivô sobe até a cabeça, senão a câmera desceria para baixo do chão atrás do personagem;
## perto da vertical ela chega à cabeça e o céu fica livre para ver as estrelas.

const MOUSE_SENSITIVITY: float = 0.0025
const PITCH_MIN: float = -1.1
const PITCH_MAX: float = 1.4
const ARM_LENGTH: float = 4.2
## Altura mínima da câmera acima dos pés quando olha para cima (o braço encurta para caber).
const LOOK_UP_CAMERA_HEIGHT: float = 0.5
const STARGAZE_CAMERA_HEIGHT: float = 1.45
const STARGAZE_PITCH: Vector2 = Vector2(0.9, 1.35)
const PIVOT_HEIGHT: float = 1.55
## Tremor (explosões): quanto some por segundo, quão rápido sacode e o deslocamento máximo.
const SHAKE_DECAY: float = 1.4
const SHAKE_FREQUENCY: float = 23.0
const SHAKE_MAX_OFFSET: float = 0.45
const LOOK_UP_PIVOT_HEIGHT: float = 1.75
## Coice do disparo de magia: quantos graus o campo de visão abre na carga cheia, quanto ele leva
## para voltar e quanto tremor vem junto.
const KICK_FOV_DEGREES: float = 9.0
const KICK_SECONDS: float = 0.35
const KICK_SHAKE: float = 0.35
## Quanto a câmera leva para subir (rise) e a folga que deixa até o teto.
const RISE_SECONDS: float = 0.5
const HEADROOM: float = 0.4
## Da parede à lente, quando o raio acha rocha no caminho.
const WALL_GAP: float = 0.2
## Mira das magias: até onde o raio do meio da tela vai e o que ele enxerga (mundo e quebráveis;
## jogador, NPC e entulho solto não seguram a mira).
const AIM_RANGE: float = 150.0
## Em combate a câmera sobe, afasta e inclina para baixo, como a de Elden Ring e Dark Souls 3: o
## bicho baixo na frente do boneco (javali, lobo) aparece por cima do ombro em vez de ficar tapado
## pelo corpo. Entra e sai em FIGHT_BLEND_SECONDS e é a mesma contra qualquer bicho: abrir o ombro
## e girar a lente para o caçador mais perto deixava a câmera torta e trocando de lado contra
## goblins e bandidos (o dono, 20/12: "está horrível. Contra javalis está boa até").
const FIGHT_RISE: float = 0.5
const FIGHT_REACH: float = 1.0
const FIGHT_TILT: float = 0.1
const FIGHT_BLEND_SECONDS: float = 0.6
## How fast the camera goes to the frame of a bow (shot_frame, 1/s).
const SHOT_PACE: float = 9.0
const AIM_MASK: int = Destruction.WORLD_LAYER | Destruction.BREAKABLE_LAYER
## Globais do capim (grass_blades.gdshader): o peito do jogador e o foco do combate (o alvo
## travado, senão o caçador mais perto), para o capim no caminho da câmera até eles encolher: sem
## trava o lobo que caçava sumia no mato alto (revisão de 13/12). Altura do peito acima dos pés:
## número do Claude.
const SIGHT_BODY_GLOBAL: StringName = &"grass_sight_body"
const SIGHT_TARGET_GLOBAL: StringName = &"grass_sight_target"
const SIGHT_CHEST_HEIGHT: float = 0.9

## Altura somada ao pivô (montado na mula a câmera sobe junto com o cavaleiro).
var lift: float = 0.0:
	set(value):
		lift = value
		_follow_pitch()

## Para onde lift vai, por quem o mexeu por último: quem o ergueu só o baixa se ainda for seu.
var lift_goal: float = 0.0
## Metres taken off the arm (the fallen body seen up close).
var pull_in: float = 0.0:
	set(value):
		pull_in = value
		_follow_pitch()

## Um bicho caça o jogador (PlayerCombat.is_fighting): a câmera vai para o enquadramento de combate.
var is_fighting: bool = false
## Keep the current pitch and arm blend while the player sights a fireball. Starting a fight
## under the crosshair used to pull a shot aimed at 14 m down to the ground at 8 m.
var holds_aim: bool = false
## Até quem o capim no caminho encolhe: o alvo travado (TargetLock), senão o caçador mais perto
## (PlayerCombat); Vector3.INF sem nenhum.
var lock_focus: Vector3 = Vector3.INF
var hunter_focus: Vector3 = Vector3.INF

## The frame of who aims a bow (BowSpell): metres closer, metres more over the shoulder and degrees
## narrower than the usual one, that zeros give back. The camera gets there by itself.
var shot_frame: Vector3 = Vector3.ZERO
## The throw of a landed blow (impulse.strike).
var impulse: CameraImpulse = CameraImpulse.new()
## The hero dashes ahead of the lens (rush.start).
var rush: CameraRush = CameraRush.new()
## O pivô ainda atrás do corpo que venceu um degrau (StepGlide), nos eixos do mundo.
var glide: Vector3 = Vector3.ZERO:
	set(value):
		glide = value
		_place_pivot()

var _fight: float = 0.0
var _shot: Vector3 = Vector3.ZERO
var _shoulder_length: float
var _rise_tween: Tween
var _slide_tween: Tween
var _collision_mask: int
var _ignored: Array[RID] = []
var _shake: float = 0.0
var _shake_seconds: float = 0.0
var _is_off_place: bool = false
var _kick: float = 0.0
var _base_fov: float
var _clearer: SightClearer = SightClearer.new()
var _stay_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _last_sight_body: Vector4 = Vector4(INF, INF, INF, -1.0)
var _last_sight_target: Vector4 = Vector4(INF, INF, INF, -1.0)

@onready var _pitch: Node3D = $CameraPitch
@onready var _shoulder_arm: SpringArm3D = $CameraPitch/ShoulderArm
@onready var _spring_arm: SpringArm3D = $CameraPitch/ShoulderArm/SpringArm3D
@onready var _camera: Camera3D = $CameraPitch/ShoulderArm/SpringArm3D/Camera3D


func _ready() -> void:
	_collision_mask = _spring_arm.collision_mask
	_base_fov = _camera.fov
	_shoulder_length = _shoulder_arm.spring_length
	impulse.lens = _camera
	add_to_group(Destruction.SHAKE_GROUP)
	add_child(_clearer)
	_follow_pitch()


func _process(delta: float) -> void:
	var strength: float
	var real_delta: float
	var thrown: Vector3
	var fight: float = move_toward(_fight, float(is_fighting), delta / FIGHT_BLEND_SECONDS)

	if not holds_aim and fight != _fight:
		_fight = fight
		_follow_pitch()

	if not _shot.is_equal_approx(shot_frame):
		_shot = _shot.lerp(shot_frame, 1.0 - exp(-SHOT_PACE * delta))
		_shot = _shot.move_toward(shot_frame, delta * 0.2)
		_camera.fov = _rest_fov() + KICK_FOV_DEGREES * _kick * _kick
		_follow_pitch()

	if rush.is_running():
		rush.advance(delta, global_position)
		_place_pivot()
		_camera.fov = _rest_fov() + KICK_FOV_DEGREES * _kick * _kick

	_stay_on_this_side()
	_send_sight()
	_clearer.look(delta, _camera.global_position, _chest())

	if _kick > 0.0:
		_kick = maxf(_kick - delta / KICK_SECONDS, 0.0)
		_camera.fov = _rest_fov() + KICK_FOV_DEGREES * _kick * _kick

	if _shake <= 0.0 and not impulse.is_running() and not _is_off_place:
		return

	# In real time: while the world is stopped on a blow (HitStop) the view is what still moves.
	real_delta = delta / maxf(Engine.time_scale, HitStop.STOPPED_TIME_SCALE)
	_shake_seconds += real_delta
	_shake = maxf(_shake - SHAKE_DECAY * real_delta, 0.0)
	strength = _shake * _shake * SHAKE_MAX_OFFSET
	thrown = impulse.offset()
	# One more frame after the last one, to put the lens back in its place.
	_is_off_place = _shake > 0.0 or impulse.is_running()
	impulse.advance(real_delta)
	_camera.h_offset = (
		(sin(_shake_seconds * SHAKE_FREQUENCY) + sin(_shake_seconds * 37.1)) * strength + thrown.x
	)
	_camera.v_offset = (
		(sin(_shake_seconds * 29.3) + sin(_shake_seconds * 17.7)) * strength + thrown.y
	)
	_camera.fov = CameraImpulse.fov_nearer(
		_rest_fov() + KICK_FOV_DEGREES * _kick * _kick, -thrown.z, _spring_arm.spring_length
	)


## Encostado na rocha o braço nasce dentro dela, e a esfera dele passa para o outro lado: o raio da
## cabeça até a lente acha a parede e a lente volta para antes dela. Os braços repõem a lente a cada
## passo de física.
func _stay_on_this_side() -> void:
	var hit: Dictionary

	if _spring_arm.collision_mask == 0:
		return

	_stay_ray.from = global_position
	_stay_ray.to = _camera.global_position
	_stay_ray.collision_mask = _spring_arm.collision_mask
	hit = get_world_3d().direct_space_state.intersect_ray(_stay_ray)

	if not hit.is_empty():
		_camera.global_position = hit["position"].move_toward(global_position, WALL_GAP)


## Tremor de 0 a 1 que se soma ao que já treme e vai sumindo sozinho.
func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.0)


## Coice de 0 a 1 de uma magia saindo: a visão abre de uma vez e volta, com um tremor. Coices
## seguidos não somam além do cheio; a mira (aim_point) não muda, só o campo de visão.
func kick(strength: float) -> void:
	_kick = clampf(maxf(_kick, strength), 0.0, 1.0)
	_camera.fov = _rest_fov() + KICK_FOV_DEGREES * _kick * _kick
	shake(strength * KICK_SHAKE)


func _place_pivot() -> void:
	_pitch.position = global_basis.inverse() * (glide + rush.lag)


func _rest_fov() -> float:
	return _base_fov - _shot.z + rush.fov()


## Altura do pivô acima dos pés: sobe até a cabeça conforme o olhar vai para cima.
static func pivot_height_for(pitch: float) -> float:
	return lerpf(PIVOT_HEIGHT, LOOK_UP_PIVOT_HEIGHT, smoothstep(0.0, PITCH_MAX, pitch))


## Comprimento do braço para a câmera nunca descer abaixo de LOOK_UP_CAMERA_HEIGHT (pitch > 0
## põe a câmera abaixo do pivô); perto da vertical o piso sobe até STARGAZE_CAMERA_HEIGHT.
static func arm_length_for(pitch: float, longest: float = ARM_LENGTH) -> float:
	var stargaze: float = smoothstep(STARGAZE_PITCH.x, STARGAZE_PITCH.y, pitch)
	var lowest_camera: float = lerpf(LOOK_UP_CAMERA_HEIGHT, STARGAZE_CAMERA_HEIGHT, stargaze)
	var drop_room: float = pivot_height_for(pitch) - lowest_camera

	if pitch <= 0.0:
		return longest

	return minf(longest, drop_room / sin(pitch))


func rotate_by_mouse(mouse_delta: Vector2) -> void:
	var sensitivity: float = MOUSE_SENSITIVITY * GameSettings.mouse_sensitivity_scale()
	var pitch: float = _pitch.rotation.x - mouse_delta.y * sensitivity

	rotation.y -= mouse_delta.x * sensitivity
	_pitch.rotation.x = clampf(pitch, PITCH_MIN, PITCH_MAX)
	_follow_pitch()


## Vira o olhar para point, sem levantar além de highest_pitch nem baixar além de lowest_pitch, e
## girando no máximo yaw_step radianos nesta chamada.
func look_toward(
	point: Vector3,
	highest_pitch: float = PITCH_MAX,
	lowest_pitch: float = PITCH_MIN,
	yaw_step: float = TAU
) -> void:
	var away: Vector3 = point - global_position
	var pitch: float = atan2(away.y, Vector2(away.x, away.z).length())

	global_rotation.y = rotate_toward(global_rotation.y, atan2(-away.x, -away.z), yaw_step)
	_pitch.rotation.x = clampf(pitch, lowest_pitch, highest_pitch)
	_follow_pitch()


## Sobe o pivô height metros, menos se houver teto; 0 volta à altura de sempre. Devolve quanto
## ele vai subir.
func rise(height: float) -> float:
	var rest: Vector3 = global_position + Vector3.DOWN * lift
	var room: Vector3 = ray_aim_point(
		get_world_3d().direct_space_state, rest, Vector3.UP, height + HEADROOM
	)
	var target: float = maxf(room.y - rest.y - HEADROOM, 0.0)

	if _rise_tween != null:
		_rise_tween.kill()

	lift_goal = target
	_rise_tween = create_tween()
	_rise_tween.tween_property(self, "lift", target, RISE_SECONDS)

	return target


## Põe o pivô height metros acima de vez, com ou sem teto, e cala a subida que ainda corria (rise).
func settle_lift(height: float) -> void:
	if _rise_tween != null:
		_rise_tween.kill()

	lift_goal = height
	lift = height


## Slides the pivot to offset from the body (flat, in the world) over seconds, keeping its height
## and where it looks: a fallen body lies beside the feet, and this keeps it in the frame.
## Vector3.ZERO brings the pivot back over the feet.
func slide_pivot(offset: Vector3, seconds: float) -> void:
	var local: Vector3 = get_parent_node_3d().global_basis.inverse() * offset

	if _slide_tween != null:
		_slide_tween.kill()

	_slide_tween = create_tween().set_parallel()
	_slide_tween.tween_property(self, "position:x", local.x, seconds)
	_slide_tween.tween_property(self, "position:z", local.z, seconds)


## Swings the look to pitch and yaw (radians, yaw around the pivot), raises the pivot height
## metres and brings the camera closer metres over seconds (the fallen body seen from its side, up
## close); 0 seconds sets them at once. Takes over a mount's rise still under way.
func swing_to(pitch: float, height: float, seconds: float, yaw: float, closer: float) -> void:
	if _rise_tween != null:
		_rise_tween.kill()

	lift_goal = height

	if seconds <= 0.0:
		_pitch.rotation.x = pitch
		rotation.y = yaw
		lift = height
		pull_in = closer

		return

	_rise_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_rise_tween.tween_property(_pitch, "rotation:x", pitch, seconds)
	_rise_tween.tween_property(self, "rotation:y", yaw, seconds)
	_rise_tween.tween_property(self, "lift", height, seconds)
	_rise_tween.tween_property(self, "pull_in", closer, seconds)


## Up and down of the look now (negative looks down).
func pitch() -> float:
	return _pitch.rotation.x


## A câmera de verdade, na ponta dos braços.
func lens() -> Camera3D:
	return _camera


## Os braços não batem no próprio corpo do jogador.
func ignore_body(body_rid: RID) -> void:
	_ignored.append(body_rid)
	_stay_ray.exclude = _ignored
	_shoulder_arm.add_excluded_object(body_rid)
	_spring_arm.add_excluded_object(body_rid)


## No voo livre de debug a câmera atravessa paredes junto com o corpo.
func set_collides(should_collide: bool) -> void:
	_spring_arm.collision_mask = _collision_mask if should_collide else 0
	_shoulder_arm.collision_mask = _spring_arm.collision_mask


func make_current() -> void:
	_camera.make_current()


## Base do olhar (com pitch): o voo vai para onde a câmera aponta.
func get_look_basis() -> Basis:
	return _pitch.global_basis


## Ponto do mundo no meio da tela, onde as magias miradas vão: o raio do centro da câmera, contado
## da altura do corpo para a frente (o que fica entre a câmera e o jogador não conta), ou o ponto a
## AIM_RANGE se não bater em nada. offset desvia o raio do meio, em alturas de tela.
func aim_point(offset: Vector2 = Vector2.ZERO) -> Vector3:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var origin: Vector3 = _camera.global_position
	var direction: Vector3 = _camera.project_ray_normal(screen / 2.0 + offset * screen.y)
	var skipped: float = maxf((global_position - origin).dot(direction), 0.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	return ray_aim_point(space, origin + direction * skipped, direction, AIM_RANGE - skipped)


## Primeiro ponto que o raio de origin ao longo de direction toca em AIM_MASK, até reach metros;
## sem nada no caminho, o fim do raio.
static func ray_aim_point(
	space: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, reach: float
) -> Vector3:
	var end: Vector3 = origin + direction * reach
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, end, AIM_MASK
	)
	var hit: Dictionary = space.intersect_ray(query)

	return hit.get("position", end)


## O risco do corte (pontas em alturas de tela a partir do meio) visto daqui.
func sight_of(ends: Array[Vector2]) -> CleaveSight:
	var screen: Vector2 = get_viewport().get_visible_rect().size

	return CleaveSight.new(
		_camera.global_position,
		_camera.project_ray_normal(screen / 2.0 + ends[0] * screen.y),
		_camera.project_ray_normal(screen / 2.0 + ends[1] * screen.y)
	)


func distance_to_pivot() -> float:
	return _camera.global_position.distance_to(global_position)


## O ponto do foco do combate para o capim: o alvo travado, senão o caçador mais perto, na metade
## da altura do peito; w = 0 sem nenhum (o capim não abre).
static func sight_target_for(locked: Vector3, hunter: Vector3) -> Vector4:
	var focus: Vector3 = locked if locked.is_finite() else hunter
	var target: Vector3 = focus + Vector3.UP * SIGHT_CHEST_HEIGHT * 0.5

	if not focus.is_finite():
		return Vector4.ZERO

	return Vector4(target.x, target.y, target.z, 1.0)


## Só a câmera ativa fala com o capim (a de teste ou a do mapa não mexem nele).
func _chest() -> Vector3:
	return get_parent_node_3d().global_position + Vector3.UP * SIGHT_CHEST_HEIGHT


func _send_sight() -> void:
	var body: Vector3
	var body_val: Vector4
	var target: Vector4

	if not _camera.current:
		return

	body = _chest()
	body_val = Vector4(body.x, body.y, body.z, 1.0)
	target = sight_target_for(lock_focus, hunter_focus)

	if _last_sight_body.w < 0.0 or not body_val.is_equal_approx(_last_sight_body):
		_last_sight_body = body_val
		RenderingServer.global_shader_parameter_set(SIGHT_BODY_GLOBAL, body_val)

	if _last_sight_target.w < 0.0 or not target.is_equal_approx(_last_sight_target):
		_last_sight_target = target
		RenderingServer.global_shader_parameter_set(SIGHT_TARGET_GLOBAL, target)


func _follow_pitch() -> void:
	var pitch: float = _pitch.rotation.x

	if not is_node_ready():
		return

	var fight: float = smoothstep(0.0, 1.0, _fight)

	_spring_arm.spring_length = arm_length_for(
		pitch, ARM_LENGTH + FIGHT_REACH * fight - pull_in - _shot.x
	)
	_shoulder_arm.spring_length = _shoulder_length + _shot.y
	position.y = pivot_height_for(pitch) + lift + FIGHT_RISE * fight
	_camera.rotation.x = -FIGHT_TILT * fight
