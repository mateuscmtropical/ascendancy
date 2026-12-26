class_name Carriage
extends AnimatableBody3D
## Carroça puxada a cavalo rodando devagar em laço por uma rota fixa nas ruas rebaixadas.
## O corpo empurra o jogador e o NavigationObstacle3D filho faz os moradores desviarem.
## A posição vem só da distância percorrida (início + velocidade x tempo): duas máquinas com o
## mesmo relógio veem a carroça no mesmo lugar (e as rodas no mesmo ângulo), enquanto ninguém
## ferir o cavalo. Ele é um bicho como os outros (CartHorse): ferido, dispara com a carroça; morto,
## ela para, e outro cavalo aparece atrelado no tempo e na distância em que os bichos voltam
## (CreatureRings). Um condutor vai sentado no banco da frente.

const CHARACTER_MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const WHEEL_PREFIX: String = "Wheel"
const DRIVER_ANIMATION: StringName = &"ual1/Sitting_Idle"
## O cavalo e a carroça viram olhando um pouco à frente: a curva sai suave mesmo na quina da rota.
const LOOK_AHEAD_DISTANCE: float = 2.5
## A traseira da carroça fica 1,4 m atrás do eixo; a caixa começa ali.
const WAGON_REAR: float = 1.4
## Onde acaba a carroça e começa o cavalo, do eixo para a frente.
const WAGON_FRONT: float = 2.7
## Distância de eixo a eixo da carroça da frente na mesma rota: mais perto, espera atrás dela.
## Número do Claude, dono não escolheu.
const QUEUE_GAP: float = 13.0
const GROUP: StringName = &"carriages"
const HOOVES_ON_STONE: AudioStream = preload("res://art/audio/creatures/hoof_stone.tres")

@export var wagon_scene: PackedScene
## O cavalo com o arreio: o corpo do CartHorse.
@export var horse_scene: PackedScene
## Do eixo da carroça até as patas do cavalo, para a frente (+Z do modelo).
@export var horse_offset: float = 3.9
## Corpo do condutor (sem corpo, a carroça anda sozinha) e onde ele senta, na origem da carroça.
@export var driver_body: PackedScene
@export var driver_hair_color: Color = Color("4a3426")
@export var driver_seat: Vector3 = Vector3(0.0, 0.72, 1.45)
@export var route: PackedVector3Array = PackedVector3Array()
@export var speed: float = 1.4
@export var start_distance: float = 0.0
## Caixa que cobre carroça e cavalo (largura, altura, comprimento até o focinho).
@export var body_size: Vector3 = Vector3(2.0, 2.3, 7.6)
## Quanto a carroça andou no último quadro, em m/s (quem vem atrás não passa disto).
var speed_now: float = 0.0

var _travelled: float = 0.0
var _route_length: float = 0.0
var _segment_ends: PackedFloat32Array = PackedFloat32Array()
var _wheels: Array[MeshInstance3D] = []
var _wheel_radius: float = 1.0
var _horse: CartHorse
## A parte da caixa do cavalo: sem ele, some com ele.
var _horse_box: CollisionShape3D
var _obstacle: NavigationObstacle3D = NavigationObstacle3D.new()
## Segundos até outro cavalo poder aparecer no lugar do morto.
var _next_horse_seconds: float = 0.0


func _ready() -> void:
	var wagon: Node3D = wagon_scene.instantiate() if wagon_scene else null

	add_to_group(GROUP)
	_travelled = start_distance
	_add_box(-WAGON_REAR, WAGON_FRONT)
	_horse_box = _add_box(WAGON_FRONT, body_size.z - WAGON_REAR)
	_obstacle.avoidance_enabled = true
	add_child(_obstacle)
	_seat_driver()

	if wagon:
		add_child(wagon)
		_find_wheels(wagon)

	_harness_horse()

	if route.size() > 1:
		_cache_route()
		_follow_route()


func _physics_process(delta: float) -> void:
	if horse_scene != null and _horse == null:
		_wait_for_horse(delta)

		return

	if route.size() < 2:
		return

	_travelled += _pace() * delta
	_follow_route()


func horse() -> CartHorse:
	return _horse


## Distância já percorrida na rota, em metros.
func get_travelled() -> float:
	return _travelled


## Comprimento total do laço (o último ponto volta ao primeiro).
static func route_length(points: PackedVector3Array) -> float:
	var length: float = 0.0

	for index in points.size():
		length += points[index].distance_to(points[(index + 1) % points.size()])

	return length


## Ponto da rota a `distance` metros do primeiro ponto, dando quantas voltas for preciso.
static func point_along(points: PackedVector3Array, distance: float) -> Vector3:
	var remaining: float = fposmod(distance, maxf(route_length(points), 0.001))

	for index in points.size():
		var start: Vector3 = points[index]
		var end: Vector3 = points[(index + 1) % points.size()]
		var segment_length: float = start.distance_to(end)

		if remaining <= segment_length:
			return start.lerp(end, remaining / maxf(segment_length, 0.001))

		remaining -= segment_length

	return points[0]


func _follow_route() -> void:
	var here: Vector3 = _point_along_cached(_travelled)
	var ahead: Vector3 = _point_along_cached(_travelled + LOOK_AHEAD_DISTANCE)
	var heading: Vector3 = ahead - here

	global_position = here
	rotation.y = atan2(heading.x, heading.z)
	_roll_wheels()


func _cache_route() -> void:
	var count: int = route.size()
	var total: float = 0.0

	_segment_ends.resize(count)

	for index in count:
		total += route[index].distance_to(route[(index + 1) % count])
		_segment_ends[index] = total

	_route_length = total


func _point_along_cached(distance: float) -> Vector3:
	var count: int = route.size()

	if _segment_ends.size() != count:
		_cache_route()

	var remaining: float = fposmod(distance, maxf(_route_length, 0.001))
	var index: int = clampi(_segment_ends.bsearch(remaining), 0, count - 1)
	var prev_end: float = 0.0 if index == 0 else _segment_ends[index - 1]
	var segment_length: float = _segment_ends[index] - prev_end

	return route[index].lerp(
		route[(index + 1) % count], (remaining - prev_end) / maxf(segment_length, 0.001)
	)


## Caixa do fundo back até a frente front, medidos do eixo.
func _add_box(back: float, front: float) -> CollisionShape3D:
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(body_size.x, body_size.y, front - back)
	collision.shape = box
	collision.position = Vector3(0.0, body_size.y / 2.0, (back + front) / 2.0)
	add_child(collision)

	return collision


## Corpo e desvio do tamanho do que está lá: com o cavalo morto sobrava uma parede invisível na
## frente da carroça. Moradores com avoidance contornam o obstáculo em vez de bater nela.
func _fit_body(has_horse: bool) -> void:
	var length: float = body_size.z if has_horse else WAGON_REAR + WAGON_FRONT

	_horse_box.set_deferred(&"disabled", not has_horse)
	_obstacle.radius = length / 2.0
	_obstacle.position.z = length / 2.0 - WAGON_REAR


func _seat_driver() -> void:
	var driver: CharacterModel

	if driver_body == null:
		return

	driver = CHARACTER_MODEL_SCENE.instantiate()
	driver.body_scene = driver_body
	driver.hair_color = driver_hair_color
	driver.start_animation = DRIVER_ANIMATION
	driver.position = driver_seat
	driver.uses_distance_detail = true
	add_child(driver)


## Velocidade agora (m/s): a do passo, mais com o cavalo em disparada, e colada atrás de outra
## carroça nunca mais que a dela (parada, a do cavalo morto, segura a fila). Como no trânsito de
## GTA e Red Dead, quem alcança acompanha: zerar e disparar a cada quadro fazia o cavalo engasgar.
func _pace() -> float:
	var pace: float = speed * (_horse.haste() if _horse != null else 1.0)
	var loop_length: float = _route_length if _route_length > 0.0 else route_length(route)

	for node in get_tree().get_nodes_in_group(GROUP):
		var other: Carriage = node as Carriage

		if other == self or other == null or other.route != route:
			continue

		var gap: float = fposmod(other.get_travelled() - _travelled, loop_length)

		if gap < QUEUE_GAP:
			pace = minf(pace, other.speed_now)

	speed_now = pace

	if _horse != null:
		_horse.cart_speed = pace

	return pace


## Atrela um cavalo; os cascos dele batem na pedra das ruas, não na terra do pasto.
func _harness_horse() -> void:
	var sounds: Array[Node]

	_fit_body(horse_scene != null)

	if horse_scene == null:
		return

	_horse = CartHorse.new(horse_scene.resource_path, Vector3(0.0, 0.0, horse_offset))
	_horse.died.connect(_on_horse_died)
	add_child(_horse)
	sounds = _horse.find_children("*", "AnimalSounds", false, false)
	sounds.map(func(sound: AnimalSounds) -> void: sound.steps = HOOVES_ON_STONE)


func _on_horse_died(_dead: Creature) -> void:
	_horse = null
	_fit_body(false)
	_next_horse_seconds = CreatureRings.RESPAWN_SECONDS


## A carroça espera parada; o cavalo novo não aparece na frente de ninguém.
func _wait_for_horse(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()

	_next_horse_seconds -= delta

	if _next_horse_seconds > 0.0:
		return

	if (
		eye == null
		or eye.global_position.distance_to(global_position) >= CreatureRings.RESPAWN_MIN_DISTANCE
	):
		_harness_horse()


## As rodas do modelo (WheelL, WheelR) têm a origem no eixo: girar em X as faz rolar sem sair
## do lugar.
func _find_wheels(wagon: Node3D) -> void:
	var wheel_nodes: Array[Node] = wagon.find_children(
		WHEEL_PREFIX + "*", "MeshInstance3D", true, false
	)

	for wheel_node in wheel_nodes:
		_wheels.append(wheel_node as MeshInstance3D)

	if _wheels.is_empty():
		return

	_wheel_radius = _wheels[0].get_aabb().size.y / 2.0


## A roda dá uma volta a cada 2 pi x raio de estrada percorrida, como a posição, só da distância.
func _roll_wheels() -> void:
	var angle: float = fposmod(_travelled / _wheel_radius, TAU)

	for wheel in _wheels:
		wheel.rotation.x = angle
