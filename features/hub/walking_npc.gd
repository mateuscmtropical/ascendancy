class_name WalkingNpc
extends CharacterBody3D
## Morador da praça: percorre uma rota em laço pela navmesh, desviando de objetos e de outras
## pessoas (avoidance), ou fica parado numa animação servindo de obstáculo para quem passa.
## Parado, não fica congelado: cada um no seu ritmo (semente pelo nome) olha em volta, troca o
## peso de perna, rola os ombros e se espreguiça (BodyAccents); parando ao lado de alguém que
## está parado, vira para ele e conversa.

enum Activity { PATROL, STAND }
enum PatrolState { WALKING, PAUSED }

## O cristal do carma (KarmaCrystal) acima da cabeça, na altura de um adulto.
const CRYSTAL_HEIGHT: float = 2.25
const CHARACTER_MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const Gesture = preload("res://features/hub/resident_gesture.gd")
const WALK_ANIMATION: StringName = &"ual1/Walk"
## Velocidade que o passo da biblioteca cobre no ritmo 1 (medida no pé de apoio, corpo de adulto).
const WALK_CLIP_SPEED: float = 1.03
const MIN_WALK_PACE: float = 0.7
const MAX_WALK_PACE: float = 1.6
const TURN_SPEED: float = 6.0
## Folga de 2,5 m em volta do corpo: cobre a sombra (sol a 45°), que entra na tela antes dele.
const ANIMATION_CULLING_BOUNDS: AABB = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 3.5, 5.0))
## Quanto dura cada sorriso de quem está conversando.
const SMILE_HOLD_SECONDS: float = 2.4
const GROUP: StringName = &"townsfolk"
const CHAT_ANIMATION: StringName = &"ual1/Idle_Talking"
## Parando a até tantos metros de alguém parado, conversa com ele.
const CHAT_RADIUS: float = 2.6
const STILL_SPEED: float = 0.1
## Cada parada dura entre (1 - x) e (1 + x) vezes pause_seconds.
const PAUSE_SPREAD: float = 0.3
## Morador parado começa o primeiro trejeito logo e espera pouco entre um e outro.
const FIRST_FIDGET_SECONDS: float = 0.6
const FIDGET_GAP_SECONDS: Vector2 = Vector2(2.5, 6.0)
## Gestos que acabam (colher, plantar) recomeçam depois de tantos segundos de pé.
const BREATHER: Vector2 = Vector2(0.5, 2.2)
## Quem se ajoelha fica: o trecho do clipe em que já está no chão, que se repete.
const HELD_PARTS: Dictionary[StringName, Vector2] = {&"ual1/Fixing_Kneeling": Vector2(0.95, 4.15)}
const HELD_BLEND_SECONDS: float = 0.45

@export var body_scene: PackedScene
@export var hair_color: Color = Color("4a3426")
@export var activity: Activity = Activity.PATROL
@export var idle_animation: StringName = &"ual1/Idle"
@export var walk_animation: StringName = WALK_ANIMATION
## Escala do corpo (o Saci é um menino).
@export var body_scale: float = 1.0
@export var route: PackedVector3Array = PackedVector3Array()
@export var walk_speed: float = 1.3
@export var pause_seconds: float = 3.0
@export var animation_offset_seconds: float = 0.0
## Conversando: o rosto abre um sorriso a cada tantos segundos (0 = nunca).
@export var smile_every_seconds: float = 0.0
## Expressão para onde o rosto volta sozinho (o casal do banco descansa sorrindo).
@export var resting_mood: FaceAnimator.Mood = FaceAnimator.Mood.NEUTRAL
## Conversa em turnos deste tamanho, contados no ciclo da animação: a boca mexe só nos turnos
## dele (0 = calado). Os dois da conversa tocam clipes do mesmo ciclo, por isso ficam juntos.
@export var talk_turn_seconds: float = 0.0
## Fala no primeiro turno do ciclo; o outro escuta.
@export var talks_first: bool = true

var manner: StringName
var _gesture: Gesture
var _stride: float
var _model: CharacterModel
var _patrol_state: PatrolState = PatrolState.WALKING
var _target_index: int = 0
var _pause_left: float = 0.0
## Subida por metro andado até o próximo ponto do caminho (escadas e rampas da navmesh).
var _climb_per_meter: float = 0.0
## Para onde vira conversando nesta parada.
var _chat_toward: Vector3 = Vector3.ZERO
var _is_chatting: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _patrol_steps: Dictionary[PatrolState, Callable] = {
	PatrolState.WALKING: _walk_toward_target,
	PatrolState.PAUSED: _wait_at_target,
}

@onready var _navigation_agent: NavigationAgent3D = $NavigationAgent3D
@onready var _obstacle: NavigationObstacle3D = $NavigationObstacle3D
@onready var _footsteps: FootstepPlayer = $Footsteps


func _ready() -> void:
	var is_walking: bool = activity == Activity.PATROL and route.size() > 1

	add_to_group(GROUP)
	_rng.seed = hash(name)
	_model = CHARACTER_MODEL_SCENE.instantiate()
	_model.fidget_seed = _rng.seed
	_model.fidget_first_seconds = FIRST_FIDGET_SECONDS
	_model.fidget_gap_seconds = FIDGET_GAP_SECONDS
	_model.body_scene = body_scene
	_model.hair_color = hair_color
	_model.start_animation = walk_animation if is_walking else idle_animation
	_model.start_offset_seconds = animation_offset_seconds
	_model.uses_distance_detail = true
	_model.scale = Vector3.ONE * body_scale
	add_child(_model)
	if idle_animation == &"combat/Couple_Embrace" or idle_animation == &"combat/Couple_Lean":
		manner = &"couple"
	if walk_animation == &"combat/Saci_Hop":
		manner = &"hop"
	if manner == &"" and is_walking and walk_animation == WALK_ANIMATION:
		manner = &"street"
	if manner != &"":
		_gesture = Gesture.new()
		_gesture.attach(_model, manner)
	_model.rest_expression(resting_mood)
	_model.clip_ended.connect(_repeat_idle)
	KarmaCrystal.attach(self, CRYSTAL_HEIGHT * body_scale)

	if is_walking:
		_pace_walk()
	elif HELD_PARTS.has(idle_animation):
		_kneel_on(0.0)
	_stop_animating_off_screen()

	if smile_every_seconds > 0.0:
		_start_smiling()

	set_process(talk_turn_seconds > 0.0)

	_navigation_agent.avoidance_enabled = is_walking
	_obstacle.avoidance_enabled = not is_walking
	set_physics_process(is_walking)
	# Quem fica parado não dá passo: sem isto cada um rodava a física dos passos para sempre.
	_footsteps.set_physics_process(is_walking)

	if not is_walking:
		return

	global_position = route[0]
	_target_index = 1
	_navigation_agent.max_speed = walk_speed
	_navigation_agent.target_position = route[_target_index]
	_navigation_agent.velocity_computed.connect(_move_with_safe_velocity)


func _process(_delta: float) -> void:
	var animation_seconds: float = _model.animation_seconds()
	var is_my_turn: bool = is_talk_turn(animation_seconds, talk_turn_seconds, talks_first)

	_model.set_talking(is_my_turn)


func _physics_process(delta: float) -> void:
	var patrol_step: Callable = _patrol_steps[_patrol_state]

	patrol_step.call(delta)


## O corpo do morador (para prender nele o que ele carrega).
func greet(kind: StringName) -> void:
	if _gesture == null:
		_gesture = Gesture.new()
		_gesture.attach(_model, manner)
	_gesture.greet(kind)


func model() -> CharacterModel:
	return _model


static func is_talk_turn(seconds: float, turn_seconds: float, is_first_speaker: bool) -> bool:
	var is_first_turn: bool = posmod(floori(seconds / turn_seconds), 2) == 0

	return is_first_turn == is_first_speaker


static func next_route_index(current_index: int, route_size: int) -> int:
	return (current_index + 1) % route_size


## O morador parado mais perto de npc dentro de radius, entre neighbors (null = ninguém).
static func closest_still_neighbor(
	npc: WalkingNpc, neighbors: Array[Node], radius: float
) -> WalkingNpc:
	var closest: WalkingNpc = null
	var closest_distance: float = radius

	for neighbor in neighbors:
		var other: WalkingNpc = neighbor as WalkingNpc
		var distance: float = INF

		if other != null and other != npc and other.velocity.length() < STILL_SPEED:
			distance = npc.global_position.distance_to(other.global_position)

		if distance < closest_distance:
			closest = other
			closest_distance = distance

	return closest


## Animação e skinning são o maior custo de CPU da praça; fora da câmera o modelo para de
## processar (o NPC segue andando) e retoma do mesmo ponto do ciclo ao voltar para a tela.
func _stop_animating_off_screen() -> void:
	var animation_culling: VisibleOnScreenEnabler3D = VisibleOnScreenEnabler3D.new()

	animation_culling.aabb = ANIMATION_CULLING_BOUNDS
	_model.add_child(animation_culling)


## Sem isto quem colhe, planta ou reza fazia o gesto uma vez e ficava de pé para sempre.
func _repeat_idle(clip: StringName) -> void:
	if clip != idle_animation:
		return

	if HELD_PARTS.has(clip):
		_kneel_on(HELD_BLEND_SECONDS)

		return

	get_tree().create_timer(_rng.randf_range(BREATHER.x, BREATHER.y)).timeout.connect(_start_again)


func _start_again() -> void:
	if _model.current_animation() == idle_animation:
		_model.play_animation(idle_animation)


func _kneel_on(blend_seconds: float) -> void:
	var held: Vector2 = HELD_PARTS[idle_animation]

	_model.play_animation(idle_animation, 1.0, blend_seconds, held.x, held.y)


func _start_smiling() -> void:
	var smile_timer: Timer = Timer.new()

	smile_timer.wait_time = smile_every_seconds
	smile_timer.autostart = true
	smile_timer.timeout.connect(_smile)
	add_child(smile_timer)


func _smile() -> void:
	_model.show_expression(FaceAnimator.Mood.HAPPY, SMILE_HOLD_SECONDS)


func _walk_toward_target(_delta: float) -> void:
	var next_point: Vector3
	var direction: Vector3
	var horizontal_distance: float

	if _navigation_agent.is_navigation_finished():
		_arrive_at_target()

		return

	next_point = _navigation_agent.get_next_path_position()
	direction = next_point - global_position
	horizontal_distance = Vector2(direction.x, direction.z).length()
	_climb_per_meter = direction.y / horizontal_distance if horizontal_distance > 0.05 else 0.0
	direction.y = 0.0
	_navigation_agent.velocity = direction.normalized() * walk_speed


## Chamado pelo avoidance com a velocidade que não bate em ninguém.
func _move_with_safe_velocity(safe_velocity: Vector3) -> void:
	var delta: float = get_physics_process_delta_time()
	var horizontal_speed: float = Vector2(safe_velocity.x, safe_velocity.z).length()

	if _patrol_state == PatrolState.PAUSED:
		return

	velocity = Vector3(safe_velocity.x, horizontal_speed * _climb_per_meter, safe_velocity.z)
	move_and_slide()
	if walk_animation == WALK_ANIMATION and _model.current_animation() == WALK_ANIMATION:
		var lateral := get_real_velocity().slide(Vector3.UP).length()
		_stride = move_toward(_stride, lateral, 6.0 * delta)
		_model.pace_animation(minf(_stride / (WALK_CLIP_SPEED * body_scale), MAX_WALK_PACE))

	if velocity.length() < 0.05:
		return

	rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), TURN_SPEED * delta)


func _arrive_at_target() -> void:
	var partner: WalkingNpc

	_patrol_state = PatrolState.PAUSED
	_pause_left = pause_seconds * _rng.randf_range(1.0 - PAUSE_SPREAD, 1.0 + PAUSE_SPREAD)
	_target_index = next_route_index(_target_index, route.size())
	_navigation_agent.velocity = Vector3.ZERO
	velocity = Vector3.ZERO

	if pause_seconds <= 0.0:
		return

	partner = closest_still_neighbor(self, get_tree().get_nodes_in_group(GROUP), CHAT_RADIUS)
	_is_chatting = partner != null

	if _is_chatting:
		_chat_toward = partner.global_position

	_model.play_animation(CHAT_ANIMATION if _is_chatting else idle_animation)
	_model.set_talking(_is_chatting)


func _wait_at_target(delta: float) -> void:
	var to_partner: Vector3 = _chat_toward - global_position

	_pause_left -= delta
	_navigation_agent.velocity = Vector3.ZERO

	if _is_chatting:
		rotation.y = lerp_angle(rotation.y, atan2(to_partner.x, to_partner.z), TURN_SPEED * delta)

	if _pause_left > 0.0:
		return

	_patrol_state = PatrolState.WALKING
	_is_chatting = false
	_model.set_talking(false)
	_navigation_agent.target_position = route[_target_index]
	_model.play_animation(walk_animation)
	_pace_walk()


## Quem anda mais rápido dá passos mais rápidos, em vez de patinar no ritmo do clipe. Só para o
## passo da biblioteca: clipe próprio (o pulo do Saci) já vem no ritmo dele.
func _pace_walk() -> void:
	_stride = walk_speed
	var pace: float = walk_speed / (WALK_CLIP_SPEED * body_scale)

	if walk_animation == WALK_ANIMATION:
		_model.pace_animation(clampf(pace, MIN_WALK_PACE, MAX_WALK_PACE))
