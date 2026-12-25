class_name RoadWagon
extends Node3D
## A carroça dos carreteiros: as da vila (features/hub/carriage.gd), agora na estrada. O cavalo vai
## à frente e ela vem arrastada, de modo que faz a curva como carroça e empina com a ladeira. O
## cavalo é bicho como os outros (CartHorse): apanhou, dispara; morreu, ninguém sai dali.
## Números do Claude, dono não escolheu.

const MODELS: Array[PackedScene] = [
	preload("res://art/town/farm/farm_wagon.gltf"), preload("res://art/town/farm/hay_cart.gltf")
]
const HORSE: String = "res://art/town/farm/animals/horse_harness.gltf"
## Do eixo às patas do cavalo.
const SHAFTS: float = 3.9
const DRIVER_AT: Vector3 = Vector3(0.0, 1.01, 1.3)
const BOX: Vector3 = Vector3(2.0, 2.0, 3.6)
const BOX_AT: Vector3 = Vector3(0.0, 1.0, 0.1)
const WHEEL_PREFIX: String = "Wheel*"
const WHEEL_RADIUS: float = 0.64
const HURRY: float = 1.4
const LAG: float = 2.0
const SNAP: float = 30.0
## Alguém nesta caixa à frente do focinho: espera (para o lado, para a frente).
const ROOM: Vector2 = Vector2(1.5, 3.4)
const NOSE: float = 1.4
const KNOCK_EVERY: float = 2.6
const KNOCK_ENERGY: float = 5.0

var ground: RoadGround
var horse: CartHorse

var _wheels: Array[Node] = []
var _rolled: float = 0.0
var _until_knock: float = KNOCK_EVERY
var _shafts_at: Vector2
var _axle_at: Vector2


func _init(number: int) -> void:
	var cart: Node3D = MODELS[number % MODELS.size()].instantiate()

	name = "Wagon"
	add_child(cart)
	add_child(RoadGoods.solid(BOX, BOX_AT))
	_wheels = cart.find_children(WHEEL_PREFIX, "MeshInstance3D", true, false)


## Aparece já na estrada, com o cavalo em `front` e virada para `heading`.
func put(front: Vector2, heading: Vector2) -> void:
	_shafts_at = front
	_axle_at = front - heading * SHAFTS
	_place()
	horse = CartHorse.new(HORSE, Vector3(0.0, 0.0, SHAFTS))
	horse.died.connect(func(_dead: Creature) -> void: horse = null)
	add_child(horse)


## O cavalo dá um passo até target e puxa.
func go(target: Vector2, pace: float, delta: float) -> void:
	var away: float = _shafts_at.distance_to(target)
	var top: float = pace * haste() * (HURRY if away > LAG else 1.0)
	var before: Vector2 = _axle_at
	var step: float

	if horse == null:
		return

	_shafts_at = target if away > SNAP else _shafts_at.move_toward(target, top * delta)
	_axle_at = _shafts_at + _shafts_at.direction_to(_axle_at) * SHAFTS
	step = before.distance_to(_axle_at)
	horse.cart_speed = step / maxf(delta, 0.001) if away < SNAP else 0.0
	_roll(step)
	_place()


func haste() -> float:
	return horse.haste() if horse != null else 0.0


func driver_seat() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, DRIVER_AT)


## Sem cavalo, ou com alguém na frente dele.
func is_held(by: Node3D) -> bool:
	var way: Vector3

	if horse == null:
		return true

	if by == null:
		return false

	way = to_local(by.global_position) - Vector3(0.0, 0.0, SHAFTS + NOSE)

	return absf(way.x) < ROOM.x and way.z > -NOSE and way.z < ROOM.y


func _roll(step: float) -> void:
	_rolled = fposmod(_rolled + step / WHEEL_RADIUS, TAU)
	_until_knock -= step

	for wheel: Node3D in _wheels:
		wheel.rotation.x = _rolled

	if _until_knock <= 0.0:
		_until_knock = KNOCK_EVERY
		Destruction.play_knock(Destruction.Substance.WOOD, global_position, KNOCK_ENERGY, self)


func _place() -> void:
	var axle: Vector3 = ground.at(_axle_at)
	var front: Vector3 = ground.at(_shafts_at)

	# O chão dali ainda não carregou: fica na altura em que vinha.
	if is_nan(axle.y) or is_nan(front.y):
		axle.y = position.y
		front.y = position.y

	transform = Transform3D(Basis.looking_at(front - axle, Vector3.UP, true), axle)
