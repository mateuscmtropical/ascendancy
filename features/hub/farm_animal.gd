class_name FarmAnimal
extends AnimatableBody3D
## Bicho da fazenda (vaca, porco): pasta parado e de vez em quando caminha devagar até outro
## ponto do cercado. Sem navmesh: anda em linha reta dentro do retângulo `pen` (x, z), que fica
## afastado da cerca. O sorteio usa a semente própria, então cada bicho repete o mesmo passeio.
## Antes de sair vira no lugar para o alvo; acelera e freia devagar, e o passo da animação acompanha
## a velocidade (sem patinar). Modelo sem animação de andar fica pastando no lugar. Troncos de
## árvore, ranchos e cochos do cercado (`obstacles`, círculos que cobrem cada um) ficam fora do
## caminho: o bicho só escolhe alvo com a linha livre por mais que o alcance do corpo ao virar.

enum Mood { GRAZING, TURNING, WALKING }

const IDLE_ANIMATION: StringName = &"Idle"
const WALK_ANIMATION: StringName = &"Walk"
const SLOW_WALK_ANIMATION: StringName = &"WalkSlow"
const ANIMATION_BLEND_SECONDS: float = 0.35
const TURN_SPEED: float = 1.6
const WALKING_TURN_SPEED: float = 2.0
## Vira no lugar até o alvo ficar a menos disso da frente (radianos), aí começa a andar.
const START_WALK_ANGLE: float = 0.35
const ACCELERATION: float = 0.8
const SLOWDOWN_DISTANCE: float = 1.5
const MIN_SPEED_SHARE: float = 0.3
const ARRIVAL_DISTANCE: float = 0.15
const GRAZE_SECONDS: Vector2 = Vector2(4.0, 11.0)
## Passo mínimo até o próximo ponto: menos que isso o bicho só se vira no lugar.
const MIN_WANDER_DISTANCE: float = 2.0
const WANDER_ATTEMPTS: int = 8
const MIN_ANIMATION_SPEED: float = 0.4
## Apanhou (AnimalLife): corre este tanto para longe de quem bateu, nesta vez o passo de passeio.
const FLEE_DISTANCE: float = 12.0
const FLEE_SPEED_SCALE: float = 6.0
## Voz e cascos de cada bicho pelo modelo: (chamado, espera entre chamados, tom, batidas por metro).
const SOUNDS_BY_MODEL: Dictionary[String, Array] = {
	"res://art/town/farm/animals/cow.gltf":
	[preload("res://art/audio/creatures/cow_moo.tres"), Vector2(25.0, 60.0), 1.0, 2.2],
	"res://art/town/farm/animals/pig.gltf":
	[preload("res://art/audio/creatures/pig_grunt.tres"), Vector2(6.0, 18.0), 1.0, 4.0],
	"res://art/town/farm/animals/horse.gltf":
	[preload("res://art/audio/creatures/horse_calls.tres"), Vector2(30.0, 75.0), 1.0, 2.5],
}
const HOOVES_ON_DIRT: AudioStream = preload("res://art/audio/creatures/hoof_dirt.tres")
## Bicho de pasto pisa leve: os cascos bem mais baixos que os de um cavalo de carroça.
const HOOF_VOLUME_DB: float = -18.0
## Fora da câmera a animação para (o bicho segue passeando); a folga cobre a sombra.
const ANIMATION_CULLING_BOUNDS: AABB = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 3.5, 5.0))
## O cristal do carma vai acima do osso da cabeça, não no meio do lombo (relatório de 2026-12-09,
## P3: lá no alto ele parecia solto do bicho): no meio da cabeça (entre HEAD_BONE e a ponta dele,
## HEAD_TIP_BONE) e HEAD_CROWN acima do osso, uns 0,2 m acima do topo da cabeça na vaca, no
## cavalo, na zebra e no porco.
const HEAD_BONE: String = "Head"
const HEAD_TIP_BONE: String = "Head_end"
const HEAD_CROWN: float = 0.4

@export var model_scene: PackedScene
@export var pen: Rect2 = Rect2(0.0, 0.0, 4.0, 4.0)
@export var walk_speed: float = 0.5
## Velocidade (m/s) em que a animação de andar tocada em 1x não patina.
@export var stride_speed: float = 0.6
@export var wander_seed: int = 1
## Caixa de colisão (largura, altura, comprimento) que o jogador não atravessa.
@export var body_size: Vector3 = Vector3(0.8, 1.3, 2.0)
## Troncos e peças no cercado: (x, z, raio) de cada círculo que o bicho contorna.
@export var obstacles: PackedVector3Array = PackedVector3Array()

## Morto (fall): cai e some, sem passo nem passeio.
var is_down: bool = false
## O corpo dos bichos de luta em volta do modelo (CreatureBody.adopt): barra de vida, cristal, alvo
## da trava de mira e a morte com o sumiço.
var body: CreatureBody = CreatureBody.new()

var _generator: RandomNumberGenerator = RandomNumberGenerator.new()
var _mood: Mood = Mood.GRAZING
var _graze_left: float = 0.0
var _target: Vector2 = Vector2.ZERO
var _speed: float = 0.0
var _animation_player: AnimationPlayer
var _animation_culling: VisibleOnScreenEnabler3D
var _walk_animation: StringName = WALK_ANIMATION
var _can_walk: bool = true
var _is_fleeing: bool = false
var _mood_steps: Dictionary[Mood, Callable] = {
	Mood.GRAZING: _graze,
	Mood.TURNING: _turn_to_target,
	Mood.WALKING: _walk_to_target,
}


func _ready() -> void:
	var model: Node3D = model_scene.instantiate() if model_scene else null
	var life: AnimalLife = AnimalLife.new()

	_generator.seed = wander_seed
	_graze_left = _generator.randf_range(0.0, GRAZE_SECONDS.y)
	_add_body_collision()
	life.name = "AnimalLife"
	add_child(life)
	add_child(body)

	if model == null:
		return

	body.adopt(model, body_size.y, life.shown_name())
	_crown_head(model)
	SingleShadow.cast_from(model)
	_stop_animating_off_screen(model)
	_give_voice()
	_animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_pick_walk_animation()
	_loop_animations()
	_play(IDLE_ANIMATION)


func _physics_process(delta: float) -> void:
	var mood_step: Callable = _mood_steps[_mood]

	mood_step.call(delta)


## Próximo ponto do passeio: dentro do cercado, longe o bastante de onde o bicho está e com a linha
## reta até ele livre dos obstáculos (folga `clearance` além do raio). Sem nenhum, fica onde está.
static func pick_wander_target(
	area: Rect2,
	from: Vector2,
	generator: RandomNumberGenerator,
	blockers: PackedVector3Array = PackedVector3Array(),
	clearance: float = 0.0
) -> Vector2:
	var candidate: Vector2 = from

	for attempt in WANDER_ATTEMPTS:
		candidate = Vector2(
			generator.randf_range(area.position.x, area.end.x),
			generator.randf_range(area.position.y, area.end.y)
		)

		if candidate.distance_to(from) < MIN_WANDER_DISTANCE:
			continue

		if is_path_clear(from, candidate, blockers, clearance):
			return candidate

	return from


## Verdadeiro se o segmento `from`-`target` passa a mais de raio + `clearance` de cada obstáculo.
## Quem já está dentro da folga de um obstáculo (nasceu colado nele) só pode sair: o segmento que
## se afasta do centro serve, o que passa por ele não. Sem isso nenhum passeio seria livre e o
## bicho ficava preso ali para sempre.
static func is_path_clear(
	from: Vector2, target: Vector2, blockers: PackedVector3Array, clearance: float
) -> bool:
	for blocker in blockers:
		if is_blocked_by(from, target, blocker, clearance):
			return false

	return true


static func is_blocked_by(
	from: Vector2, target: Vector2, blocker: Vector3, clearance: float
) -> bool:
	var center: Vector2 = Vector2(blocker.x, blocker.y)
	var reach: float = blocker.z + clearance
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, from, target)
	var is_leaving: bool = (
		from.distance_to(center) < reach
		and target.distance_to(center) >= reach
		and (target - from).dot(from - center) >= 0.0
	)

	return closest.distance_to(center) < reach and not is_leaving


## Até onde o corpo alcança quando o bicho vira no lugar: metade da diagonal da caixa vista de cima.
## É a folga que o caminho guarda dos obstáculos, para nem cabeça nem anca entrarem num esteio.
static func swing_radius(size: Vector3) -> float:
	var footprint: Vector2 = Vector2(size.x, size.z)

	return footprint.length() / 2.0


## Um passo em linha reta, sem passar do alvo.
static func step_toward(from: Vector2, target: Vector2, distance: float) -> Vector2:
	return from.move_toward(target, distance)


## Velocidade desejada a `distance` do alvo: cheia longe, diminuindo na chegada.
static func cruise_speed(top_speed: float, distance: float) -> float:
	var share: float = clampf(distance / SLOWDOWN_DISTANCE, MIN_SPEED_SHARE, 1.0)

	return top_speed * share


## Ângulo (rotation.y) de quem olha de `from` para `target` no chão.
static func heading_angle(from: Vector2, target: Vector2) -> float:
	var heading: Vector2 = target - from

	return atan2(heading.x, heading.y)


func _graze(delta: float) -> void:
	var ground_position: Vector2 = Vector2(global_position.x, global_position.z)
	var turning_reach: float = swing_radius(body_size)

	_graze_left -= delta

	if _graze_left > 0.0:
		return

	if not _can_walk:
		_start_grazing()

		return

	_target = pick_wander_target(pen, ground_position, _generator, obstacles, turning_reach)

	if _target == ground_position:
		_start_grazing()

		return

	_mood = Mood.TURNING
	_play(_walk_animation, MIN_ANIMATION_SPEED)


func _turn_to_target(delta: float) -> void:
	var ground_position: Vector2 = Vector2(global_position.x, global_position.z)
	var wanted: float = heading_angle(ground_position, _target)

	rotation.y = rotate_toward(rotation.y, wanted, TURN_SPEED * delta)

	if absf(angle_difference(rotation.y, wanted)) > START_WALK_ANGLE:
		return

	_mood = Mood.WALKING


func _walk_to_target(delta: float) -> void:
	var ground_position: Vector2 = Vector2(global_position.x, global_position.z)
	var distance_left: float = ground_position.distance_to(_target)
	var wanted_speed: float = cruise_speed(
		walk_speed * (FLEE_SPEED_SCALE if _is_fleeing else 1.0), distance_left
	)
	var next_position: Vector2

	if distance_left <= ARRIVAL_DISTANCE:
		_start_grazing()

		return

	_speed = move_toward(_speed, wanted_speed, ACCELERATION * delta)
	next_position = step_toward(ground_position, _target, _speed * delta)
	global_position = Vector3(next_position.x, global_position.y, next_position.y)
	rotation.y = lerp_angle(
		rotation.y, heading_angle(ground_position, _target), WALKING_TURN_SPEED * delta
	)
	_match_stride()


## Apanhou: corre para longe de from_point, sem sair do pasto, e volta a pastar quando chega.
func flee_from(from_point: Vector3) -> void:
	var here: Vector2 = Vector2(global_position.x, global_position.z)
	var away: Vector2 = (here - Vector2(from_point.x, from_point.z)).normalized()
	var spot: Vector2 = here + away * FLEE_DISTANCE

	_target = Vector2(
		clampf(spot.x, pen.position.x, pen.end.x), clampf(spot.y, pen.position.y, pen.end.y)
	)
	_is_fleeing = _can_walk
	_mood = Mood.WALKING if _can_walk else _mood


## Sem vida (AnimalLife): larga o passeio e cai na morte do modelo dele; caído, some no efeito dos
## bichos de luta e sai da cena (sem clipe de morte, some na hora). O clipe toca no passo normal
## (a fuga deixa o andar acelerado) e também fora da câmera ou congelado de longe: parado ele não
## acabava, e o corpo ficava lá para sempre.
func fall() -> void:
	var model: Node = _animation_culling.get_parent() if _animation_culling != null else null

	is_down = true
	set_physics_process(false)
	collision_layer = 0

	if model != null:
		_animation_culling.free()
		model.process_mode = Node.PROCESS_MODE_INHERIT

	if _animation_player != null:
		_animation_player.active = true
		_animation_player.speed_scale = 1.0

	body.die(0, queue_free)


## Põe o cristal acima do osso da cabeça na pose de descanso (não desce quando o bicho pasta); sem
## esse osso fica onde o corpo pôs.
func _crown_head(model: Node3D) -> void:
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = skeletons[0] as Skeleton3D if not skeletons.is_empty() else null
	var bone: int = skeleton.find_bone(HEAD_BONE) if skeleton != null else -1
	var tip: int = skeleton.find_bone(HEAD_TIP_BONE) if skeleton != null else -1
	var to_body: Transform3D
	var head: Vector3
	var middle: Vector3

	if bone < 0:
		return

	to_body = _in_body_space(skeleton)
	head = to_body * skeleton.get_bone_global_rest(bone).origin
	middle = (
		head.lerp(to_body * skeleton.get_bone_global_rest(tip).origin, 0.5) if tip >= 0 else head
	)
	KarmaCrystal.of(body).position = Vector3(middle.x, head.y + HEAD_CROWN, middle.z)


## Onde node (dentro do modelo) está no espaço do corpo, sem precisar da cena montada.
func _in_body_space(node: Node3D) -> Transform3D:
	var chain: Transform3D = Transform3D.IDENTITY
	var step: Node = node

	while step != body and step is Node3D:
		chain = (step as Node3D).transform * chain
		step = step.get_parent()

	return chain


func _start_grazing() -> void:
	_is_fleeing = false
	_mood = Mood.GRAZING
	_speed = 0.0
	_graze_left = _generator.randf_range(GRAZE_SECONDS.x, GRAZE_SECONDS.y)
	_play(IDLE_ANIMATION)


func _give_voice() -> void:
	var settings: Array = SOUNDS_BY_MODEL.get(model_scene.resource_path, [])
	var sounds: AnimalSounds = AnimalSounds.new()

	if settings.is_empty():
		return

	sounds.calls = settings[0]
	sounds.call_gap_seconds = settings[1]
	sounds.voice_pitch = settings[2]
	sounds.steps_per_meter = settings[3]
	sounds.steps = HOOVES_ON_DIRT
	sounds.steps_volume_db = HOOF_VOLUME_DB
	sounds.position = Vector3.UP * body_size.y * 0.5
	add_child(sounds)


func _add_body_collision() -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = body_size
	collision.shape = box
	collision.position.y = body_size.y / 2.0
	add_child(collision)


## Passo lento quando o pacote tem; sem nenhuma animação de andar o bicho não passeia.
func _pick_walk_animation() -> void:
	var has_slow_walk: bool = (
		_animation_player != null and _animation_player.has_animation(SLOW_WALK_ANIMATION)
	)
	var has_walk: bool = (
		_animation_player != null and _animation_player.has_animation(WALK_ANIMATION)
	)

	_walk_animation = SLOW_WALK_ANIMATION if has_slow_walk else WALK_ANIMATION
	_can_walk = has_slow_walk or has_walk


## O glTF convertido não marca as animações como laço; pastar e andar repetem sem parar.
func _loop_animations() -> void:
	if _animation_player == null:
		return

	for animation_name in [IDLE_ANIMATION, WALK_ANIMATION, SLOW_WALK_ANIMATION]:
		if not _animation_player.has_animation(animation_name):
			continue

		_animation_player.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR


func _match_stride() -> void:
	if _animation_player == null:
		return

	_animation_player.speed_scale = maxf(_speed / stride_speed, MIN_ANIMATION_SPEED)


func _play(animation_name: StringName, speed_scale: float = 1.0) -> void:
	if _animation_player == null or not _animation_player.has_animation(animation_name):
		return

	_animation_player.speed_scale = speed_scale
	_animation_player.play(animation_name, ANIMATION_BLEND_SECONDS)


func _stop_animating_off_screen(model: Node3D) -> void:
	_animation_culling = VisibleOnScreenEnabler3D.new()
	_animation_culling.aabb = ANIMATION_CULLING_BOUNDS
	model.add_child(_animation_culling)
