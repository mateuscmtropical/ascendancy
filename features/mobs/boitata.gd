class_name Boitata
extends Node3D
## Boitatá (folclore brasileiro): serpente de fogo gigante, ~14 m. O modelo vem reto de
## tools_src/build_boitata.py com uma fila de ossos sem pai; aqui cada quadro o BoitataBrain decide
## o que fazer, o BoitataGait leva o peito serpenteando até lá, o BoitataTrail guarda o caminho
## pisado e o BoitataBody põe cada osso em cima dele (pescoço livre em curva, que ergue, mira e dá
## o bote). Por cima: respiração (o corpo incha em onda), queixo, fogo (BoitataFire), couro para
## física e magias (BoitataHide) e sons (BoitataSounds). O nó fica no peito, sem girar.
## Não há vida nem dano no jogo ainda: golpe de magia só o atordoa, e o bote dele treme a câmera.

## A mordida fechou em `point` (a boca), com o jogador ao alcance ou não.
signal bit(point: Vector3, has_caught_prey: bool)
## O sopro de fogo chegou ao chão em `point`.
signal ground_burned(point: Vector3)

const HEAD_BONE_NAME: StringName = &"Head"
const JAW_BONE_NAME: StringName = &"Jaw"
const SPINE_BONE_PREFIX: String = "Spine"
const MESH_NAME: String = "Boitata"
const BODY_SURFACE: int = 0
const CREST_SURFACE: int = 1
## Ossos do pescoço livre (cabeça incluída); o seguinte é o peito, que pisa o caminho.
const NECK_BONES: int = 8
## Postura por estado: x = quanto a cabeça avança do peito (m), y = altura dela sobre o chão (m),
## z = queixo (0 fechado, 1 escancarado), w = pressa da cabeça em chegar lá (1/s).
const POSE_BY_STATE: Dictionary[BoitataBrain.State, Vector4] = {
	BoitataBrain.State.REST: Vector4(4.0, 0.85, 0.0, 2.0),
	BoitataBrain.State.WANDER: Vector4(4.0, 0.95, 0.0, 3.0),
	BoitataBrain.State.ALERT: Vector4(1.6, 3.3, 0.3, 4.0),
	BoitataBrain.State.ROAR: Vector4(2.3, 3.0, 1.0, 7.0),
	BoitataBrain.State.CHASE: Vector4(3.8, 1.6, 0.3, 5.0),
	BoitataBrain.State.COIL: Vector4(1.5, 3.7, 0.75, 7.0),
	BoitataBrain.State.STRIKE: Vector4(4.2, 1.0, 1.0, 34.0),
	BoitataBrain.State.INHALE: Vector4(1.5, 3.6, 0.5, 5.0),
	BoitataBrain.State.BREATH: Vector4(3.0, 2.6, 1.0, 6.0),
	BoitataBrain.State.RECOVER: Vector4(3.5, 2.0, 0.2, 4.0),
	BoitataBrain.State.STAGGER: Vector4(2.6, 2.9, 0.85, 9.0),
	BoitataBrain.State.RETURN: Vector4(4.0, 1.0, 0.0, 3.0),
}
## Estados em que a cabeça olha para o alvo (nos outros passeia o olhar à frente).
const WATCHFUL_STATES: Array[BoitataBrain.State] = [
	BoitataBrain.State.ALERT,
	BoitataBrain.State.ROAR,
	BoitataBrain.State.CHASE,
	BoitataBrain.State.COIL,
	BoitataBrain.State.INHALE,
	BoitataBrain.State.BREATH,
	BoitataBrain.State.RECOVER,
]
## Pressa do olhar em seguir o alvo (1/s); soprando fogo vira devagar e dá para fugir de lado.
const DEFAULT_GAZE_RESPONSE: float = 7.0
const GAZE_RESPONSE_BY_STATE: Dictionary[BoitataBrain.State, float] = {
	BoitataBrain.State.BREATH: 1.3,
	BoitataBrain.State.STRIKE: 0.0,
	BoitataBrain.State.REST: 1.5,
	BoitataBrain.State.WANDER: 2.0,
	BoitataBrain.State.RETURN: 2.0,
}
## Fogo da crista por estado (1 = normal).
const BURN_BY_STATE: Dictionary[BoitataBrain.State, float] = {
	BoitataBrain.State.ROAR: 1.7,
	BoitataBrain.State.INHALE: 1.5,
	BoitataBrain.State.BREATH: 1.8,
	BoitataBrain.State.STAGGER: 0.35,
}
const BURN_RESPONSE: float = 3.0
const BURN_PARAMETER: StringName = &"burn"
## O alvo do olhar fica a esta altura acima dos pés do jogador.
const PREY_HEIGHT: float = 1.1
const IDLE_GAZE_DISTANCE: float = 9.0
const IDLE_GAZE_TURN: Vector2 = Vector2(0.55, 0.3)
const IDLE_GAZE_SPEED: Vector2 = Vector2(0.31, 0.83)
## Respiração: o corpo incha esta fração, em onda que corre da cabeça para o rabo.
const BREATH_SWELL: float = 0.028
const BREATH_SPEED: float = 1.5
const BREATH_WAVE_PER_METER: float = 0.4
const HEAD_BOB: float = 0.07
## No rugido a cabeça treme (radianos, Hz).
const ROAR_SHAKE: float = 0.05
const ROAR_SHAKE_SPEED: float = 46.0
## Queixo: graus a partir do molde (que vem de boca aberta) para fechar e para escancarar.
const JAW_CLOSED_DEGREES: float = -21.0
const JAW_WIDE_DEGREES: float = 13.0
const JAW_RESPONSE: float = 14.0
## Da junta da cabeça à ponta do focinho e à boca (m, no molde).
const SNOUT_AHEAD: float = 1.35
const MOUTH_AHEAD: float = 1.1
const BITE_REACH: float = 1.7
const BITE_SECONDS: float = 0.12
const BITE_SHAKE_ENERGY: float = 420.0
const BITE_ENERGY: float = 130.0
const BITE_RADIUS: float = 1.3
## Brigando ele arromba: a cada passo destes o peito bate no que é quebrável (parede, cerca).
const RAM_STEP: float = 1.0
const RAM_HEIGHT: float = 1.0
const RAM_RADIUS: float = 1.8
const RAM_ENERGY: float = 900.0
const STAGGER_SHAKE_ENERGY: float = 160.0
const ROAR_SHAKE_ENERGY: float = 260.0
## Detalhe pela distância à câmera: até x metros o bicho inteiro (pensar, andar, pose) roda a
## cada y segundos, com o tempo acumulado.
const STEP_BY_DISTANCE: Array[Vector2] = [
	Vector2(45.0, 0.0),
	Vector2(90.0, 1.0 / 30.0),
]
const FAR_STEP_SECONDS: float = 1.0 / 12.0
const FIRE_DETAIL_DISTANCE: float = 110.0
const SOLID_DISTANCE: float = 45.0
## Até onde à frente do guia ele enxerga tronco e pedra para contornar.
const BLOCKER_LOOKAHEAD: float = 8.0
const SCREEN_CHECK_BOUNDS: AABB = AABB(Vector3(-16.0, -3.0, -16.0), Vector3(32.0, 10.0, 32.0))
const CREST_CULL_MARGIN: float = 1.5

@export var body_material: ShaderMaterial
@export var crest_material: ShaderMaterial

## (x, z) -> altura do chão; NAN onde o mundo ainda não carregou (mantém a última).
var ground: Callable
## (x, z, raio) -> troncos e pedras de pé a esse raio do ponto, cada um (x, z, raio do tronco); ele
## contorna. Sem isto (inválido), anda livre.
var obstacles: Callable
## Quem ele caça (o jogador); sem alvo, só ronda.
var prey: Node3D
## Semente da ronda (para onde vai e quanto descansa).
var wander_seed: int = 0
## Até onde de casa ele ronda e até onde persegue (m).
var wander_reach: float = BoitataBrain.DEFAULT_WANDER_REACH
var leash: float = BoitataBrain.DEFAULT_LEASH
var brain: BoitataBrain
var body: BoitataBody

var _gait: BoitataGait
var _trail: BoitataTrail
var _bone_indices: PackedInt32Array = PackedInt32Array()
## Orientação de cada osso no modelo parado (o corpo reto, cabeça para +Z): a pose é a
## orientação pedida vezes esta.
var _rest_bases: Array[Basis] = []
var _jaw_index: int = -1
var _jaw_rest: Transform3D = Transform3D.IDENTITY
var _jaw: float = 0.0
var _head: Vector3 = Vector3.ZERO
var _head_forward: Vector3 = Vector3.FORWARD
var _gaze: Vector3 = Vector3.ZERO
var _ground_height: float = 0.0
var _last_ram: Vector3 = Vector3.INF
var _head_ground: float = 0.0
var _burn: float = 1.0
var _seconds_alive: float = 0.0
var _pending_seconds: float = 0.0
var _has_bitten: bool = false
var _pending_bite: bool = false
var _screen_check: VisibleOnScreenNotifier3D
var _sounds: BoitataSounds = BoitataSounds.new()
var _enter_by_state: Dictionary[BoitataBrain.State, Callable] = {
	BoitataBrain.State.ALERT: _on_alert,
	BoitataBrain.State.ROAR: _on_roar,
	BoitataBrain.State.STRIKE: _on_strike,
	BoitataBrain.State.BREATH: _on_breath,
	BoitataBrain.State.STAGGER: _on_stagger,
	BoitataBrain.State.RETURN: _on_calm,
	BoitataBrain.State.REST: _on_calm,
}

@onready var _skeleton: Skeleton3D = $Model.find_child("Skeleton3D") as Skeleton3D
@onready var _mesh: MeshInstance3D = $Model.find_child(MESH_NAME) as MeshInstance3D
@onready var _fire: BoitataFire = $Fire
@onready var _hide: BoitataHide = $Hide


func _ready() -> void:
	_read_skeleton()
	_mesh.set_surface_override_material(BODY_SURFACE, body_material)
	_mesh.set_surface_override_material(CREST_SURFACE, crest_material)
	_mesh.extra_cull_margin = CREST_CULL_MARGIN
	_hide.wrap(body.heights)
	_hide.struck.connect(_on_struck)
	_fire.ground_burned.connect(ground_burned.emit)
	_fire.ground = ground
	_screen_check = VisibleOnScreenNotifier3D.new()
	_screen_check.aabb = SCREEN_CHECK_BOUNDS
	add_child(_screen_check)
	add_child(_sounds)
	settle_at(global_position, Vector3.BACK)


func _process(delta: float) -> void:
	var distance: float = _distance_to_camera()
	var is_on_screen: bool = _screen_check.is_on_screen()
	var prey_position: Vector3 = prey.global_position if prey != null else Vector3.ZERO
	var elapsed: float

	_pending_seconds += delta

	if _pending_seconds < step_for(distance, is_on_screen):
		return

	elapsed = _pending_seconds
	_pending_seconds = 0.0
	_seconds_alive += elapsed
	brain.think(elapsed, _gait.position, prey_position, prey != null)
	_slither(elapsed)
	_aim_head(elapsed, prey_position)
	_burn = lerpf(_burn, BURN_BY_STATE.get(brain.state, 1.0), 1.0 - exp(-BURN_RESPONSE * elapsed))
	_sounds.follow_speed(_gait.speed)
	_fire.show_detail(is_on_screen and distance < FIRE_DETAIL_DISTANCE)
	_hide.set_solid(distance < SOLID_DISTANCE)
	_pose(elapsed)

	if brain.state == BoitataBrain.State.STRIKE:
		_close_bite()


func _physics_process(_delta: float) -> void:
	if _pending_bite:
		_pending_bite = false
		Destruction.strike(Impact.new(mouth_point(), _head_forward, BITE_RADIUS, BITE_ENERGY), self)

	if brain.is_fighting() and prey != null:
		PlayerCombat.feel_hunted(prey, self)

	if brain.is_fighting() and chest_point().distance_to(_last_ram) > RAM_STEP:
		_ram()


func _ram() -> void:
	var chest: Vector3 = chest_point()
	var blow: Impact = Impact.new(
		chest + Vector3.UP * RAM_HEIGHT, _gait.heading, RAM_RADIUS, RAM_ENERGY
	)

	_last_ram = chest

	if not Destruction.find_pieces_in_reach(blow, get_world_3d()).is_empty():
		Destruction.strike(blow, self)


## Põe o bicho deitado em linha reta com o peito em `chest`, olhando para `facing`, em casa ali.
func settle_at(chest: Vector3, facing: Vector3) -> void:
	var heading: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	var chest_ground: Vector3 = _on_ground(chest)

	brain = BoitataBrain.new(chest_ground, wander_seed)
	brain.wander_reach = wander_reach
	brain.leash = leash
	brain.state_changed.connect(_on_state_changed)
	_gait = BoitataGait.new(chest_ground, heading)
	_gait.blockers = _blockers_near
	_trail = BoitataTrail.new(body.ground_length() + 1.0)
	_trail.lay_along(
		chest_ground,
		func(behind: float) -> Vector3: return _on_ground(chest_ground - heading * behind)
	)
	_head = chest_ground + heading * POSE_BY_STATE[brain.state].x + Vector3.UP
	_head_forward = heading
	_gaze = _head + heading * IDLE_GAZE_DISTANCE
	_fire.reset_trail(chest_ground)
	global_position = chest_ground
	_pose(0.0)


## Intervalo entre duas atualizações a esta distância da câmera; fora da tela, o mais espaçado.
static func step_for(distance: float, is_on_screen: bool) -> float:
	if not is_on_screen:
		return FAR_STEP_SECONDS

	for reach in STEP_BY_DISTANCE:
		if distance < reach.x:
			return reach.y

	return FAR_STEP_SECONDS


func mouth_point() -> Vector3:
	return _head + _head_forward * MOUTH_AHEAD


func snout_point() -> Vector3:
	return _head + _head_forward * SNOUT_AHEAD


func chest_point() -> Vector3:
	return _trail.front()


func get_burn() -> float:
	return _burn


func _read_skeleton() -> void:
	var head_index: int = _skeleton.find_bone(HEAD_BONE_NAME)
	var head_rest: Vector3 = _skeleton.get_bone_rest(head_index).origin
	var distances: PackedFloat32Array = PackedFloat32Array([0.0])
	var heights: PackedFloat32Array = PackedFloat32Array([head_rest.y])

	_bone_indices.append(head_index)
	_rest_bases.append(_skeleton.get_bone_rest(head_index).basis)
	_jaw_index = _skeleton.find_bone(JAW_BONE_NAME)
	_jaw_rest = _skeleton.get_bone_rest(_jaw_index)

	for bone in _skeleton.get_bone_count():
		var rest: Vector3 = _skeleton.get_bone_rest(bone).origin

		if _skeleton.get_bone_name(bone).begins_with(SPINE_BONE_PREFIX):
			_bone_indices.append(bone)
			_rest_bases.append(_skeleton.get_bone_rest(bone).basis)
			distances.append(head_rest.z - rest.z)
			heights.append(rest.y)

	body = BoitataBody.new(distances, heights, NECK_BONES)


## O guia anda, o peito serpenteia, o caminho ganha o ponto novo e o chão fica chamuscado.
func _slither(delta: float) -> void:
	var chest: Vector3

	_gait.advance(delta, brain.travel_target, brain.travel_speed)
	chest = _on_ground(_gait.chest())
	_ground_height = chest.y
	_trail.advance(chest)
	_fire.leave_trail(chest, _gait.heading)
	global_position = chest


## Leva a junta da cabeça para a postura do estado e vira o focinho para o que ele olha.
func _aim_head(delta: float, prey_position: Vector3) -> void:
	var pose: Vector4 = POSE_BY_STATE[brain.state]
	var is_watchful: bool = prey != null and WATCHFUL_STATES.has(brain.state)
	var gaze_goal: Vector3 = (
		prey_position + Vector3.UP * PREY_HEIGHT if is_watchful else _idle_gaze()
	)
	var gaze_response: float = GAZE_RESPONSE_BY_STATE.get(brain.state, DEFAULT_GAZE_RESPONSE)
	var chest: Vector3 = _trail.front()
	var toward_gaze: Vector3
	var wanted: Vector3
	var bob: float = sin(_seconds_alive * BREATH_SPEED) * HEAD_BOB

	_gaze = _gaze.lerp(gaze_goal, 1.0 - exp(-gaze_response * delta))
	toward_gaze = Vector3(_gaze.x - chest.x, 0.0, _gaze.z - chest.z).normalized()
	wanted = chest + toward_gaze * pose.x + Vector3.UP * (pose.y + bob)

	if brain.state == BoitataBrain.State.STRIKE:
		wanted = _gaze - _head_forward * SNOUT_AHEAD

	if brain.state == BoitataBrain.State.STAGGER:
		wanted = chest + _away_from_hit(chest) * pose.x + Vector3.UP * pose.y

	_head = _head.lerp(wanted, 1.0 - exp(-pose.w * delta))
	_head = body.reachable_head(_trail, _head)
	_head_ground = _ground_under(_head, _ground_height)
	_head.y = maxf(_head.y, _head_ground + body.heights[0])
	_head_forward = (
		_head_forward
		. lerp((_gaze - _head).normalized() + _roar_shake(), 1.0 - exp(-pose.w * delta))
		. normalized()
	)
	var gape := lerpf(_jaw, pose.z, 1.0 - exp(-JAW_RESPONSE * delta))
	_jaw = BoitataBody.gape(brain, gape, BITE_SECONDS)


## Resolve a espinha e escreve os ossos (posição no espaço do nó, que não gira).
func _pose(elapsed: float) -> void:
	var origin: Vector3 = _skeleton.global_position
	var breath_phase: float = _seconds_alive * BREATH_SPEED
	var jaw_degrees: float = lerpf(JAW_CLOSED_DEGREES, JAW_WIDE_DEGREES, _jaw)
	var jaw_turn: Basis = Basis(Vector3.RIGHT, deg_to_rad(jaw_degrees))
	var snout_basis: Basis = Basis.looking_at(_head_forward)

	body.solve(_trail, _head, _head_forward, _head_ground)

	for bone in _bone_indices.size():
		var swell: float = (
			1.0 + BREATH_SWELL * sin(breath_phase - body.distances[bone] * BREATH_WAVE_PER_METER)
		)
		swell += body.throat(brain, body.distances[bone])
		var bone_basis: Basis = body.bases[bone]
		var swollen: Basis = Basis(bone_basis.x * swell, bone_basis.y * swell, bone_basis.z)
		var posed: Basis = swollen * _rest_bases[bone]

		_skeleton.set_bone_pose(
			_bone_indices[bone], Transform3D(posed, body.positions[bone] - origin)
		)

	_skeleton.set_bone_pose(_jaw_index, Transform3D(_jaw_rest.basis * jaw_turn, _jaw_rest.origin))
	_crest_burn(_burn)
	_fire.set_burn(_burn)
	_fire.follow(body.positions, body.bases, Transform3D(snout_basis, mouth_point()), elapsed)
	_hide.follow(body.positions, elapsed)
	_sounds.global_position = _head


func _crest_burn(burn: float) -> void:
	_mesh.set_instance_shader_parameter(BURN_PARAMETER, burn)


## Parado ou passeando, o olhar varre devagar à frente do rumo.
func _idle_gaze() -> Vector3:
	var turn: float = (
		sin(_seconds_alive * IDLE_GAZE_SPEED.x) * IDLE_GAZE_TURN.x
		+ sin(_seconds_alive * IDLE_GAZE_SPEED.y + 1.0) * IDLE_GAZE_TURN.y
	)
	var forward: Vector3 = _gait.heading.rotated(Vector3.UP, turn)

	return _trail.front() + forward * IDLE_GAZE_DISTANCE + Vector3.UP * POSE_BY_STATE[brain.state].y


func _away_from_hit(chest: Vector3) -> Vector3:
	var away: Vector3 = Vector3(chest.x - brain.hit_origin.x, 0.0, chest.z - brain.hit_origin.z)

	return away.normalized() if away.length_squared() > 0.01 else -_gait.heading


func _roar_shake() -> Vector3:
	var phase: float = _seconds_alive * ROAR_SHAKE_SPEED

	if brain.state != BoitataBrain.State.ROAR:
		return Vector3.ZERO

	return Vector3(sin(phase), sin(phase * 1.3 + 1.0), sin(phase * 0.7 + 2.0)) * ROAR_SHAKE


## No meio do bote a boca fecha: quem estiver ao alcance dela leva o tranco.
func _close_bite() -> void:
	var has_caught_prey: bool

	if _has_bitten or brain.seconds_in_state < BITE_SECONDS:
		return

	_has_bitten = true
	has_caught_prey = prey != null and prey.global_position.distance_to(mouth_point()) < BITE_REACH
	_pending_bite = true
	bit.emit(mouth_point(), has_caught_prey)

	if has_caught_prey:
		Destruction.shake_cameras(mouth_point(), BITE_SHAKE_ENERGY, self)


func _blockers_near(point: Vector3) -> PackedVector3Array:
	if not obstacles.is_valid():
		return PackedVector3Array()

	return obstacles.call(point.x, point.z, BLOCKER_LOOKAHEAD)


func _on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, _ground_under(point, point.y), point.z)


func _ground_under(point: Vector3, fallback: float) -> float:
	var height: float = ground.call(point.x, point.z) if ground.is_valid() else NAN

	return fallback if is_nan(height) else height


func _distance_to_camera() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera == null:
		return 0.0

	return camera.global_position.distance_to(global_position)


func _on_state_changed(_previous: BoitataBrain.State, next: BoitataBrain.State) -> void:
	_sounds.set_alert(brain.is_fighting() or next == BoitataBrain.State.ALERT)
	_fire.set_breathing(next == BoitataBrain.State.BREATH)

	if _enter_by_state.has(next):
		_enter_by_state[next].call()


func _on_alert() -> void:
	_sounds.hiss()


func _on_roar() -> void:
	_sounds.roar()
	Destruction.shake_cameras(_head, ROAR_SHAKE_ENERGY, self)


func _on_strike() -> void:
	_has_bitten = false
	_sounds.hiss()


func _on_breath() -> void:
	_sounds.roar()


func _on_stagger() -> void:
	_sounds.roar()
	Destruction.shake_cameras(_head, STAGGER_SHAKE_ENERGY, self)


func _on_calm() -> void:
	_sounds.set_alert(false)


func _on_struck(energy: float, origin: Vector3) -> void:
	brain.take_hit(energy, origin)
