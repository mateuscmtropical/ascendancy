class_name MillSails
extends Node3D
## As pás do moinho de Westfold e os quatro cestos nas pontas: giram dentro do elo partido, e quem
## sobe num cesto na galeria desce na fenda da barra, doze metros acima. O cesto fica sempre de pé.
## Referência: os moinhos que viram caminho em Zelda (Ocarina of Time e Breath of the Wild) e o
## elevador que se pega andando em Dark Souls. Ritmo e alcances: números do Claude.

## Uma volta: a ponta passa a 1,3 m/s, passo de quem anda.
const TURN_SECONDS: float = 60.0
const SAILS: int = 4
## Do cubo ao pino do cesto, e o cesto à frente das pás (tools_src/westfold_mill.py).
const ARM: float = 12.2
const PIN_AHEAD: float = 1.25
## O piso do cesto abaixo do pino, a metade do lado e a espessura.
const FLOOR_DROP: float = 2.6
const FLOOR_HALF: float = 0.95
const FLOOR_THICK: float = 0.2
const RAIL: Vector3 = Vector3(1.9, 1.05, 0.08)

var baskets: Array[AnimatableBody3D] = []
## Quanto já girou (radianos), do lado da frente contra o relógio.
var turned: float = 0.0

var _wheel: Node3D


func _init(models: String) -> void:
	name = "Sails"
	_wheel = BuiltPiece.raise(models, "sails")
	add_child(_wheel)

	for _index in SAILS:
		var basket: AnimatableBody3D = AnimatableBody3D.new()

		basket.name = "Basket%d" % _index
		basket.sync_to_physics = false
		basket.add_child(BuiltPiece.raise(models, "basket"))
		_box(basket, Vector3(0.0, -FLOOR_DROP - FLOOR_THICK * 0.5, 0.0), _floor_size())
		_box(basket, Vector3(0.0, -FLOOR_DROP + RAIL.y * 0.5, FLOOR_HALF - RAIL.z * 0.5), RAIL)
		add_child(basket)
		baskets.append(basket)

	turn_to(0.0)


func _physics_process(delta: float) -> void:
	turn_to(turned + TAU / TURN_SECONDS * delta)


## Põe pás e cestos no ângulo.
func turn_to(angle: float) -> void:
	turned = fposmod(angle, TAU)
	_wheel.rotation.z = turned

	for index in baskets.size():
		baskets[index].position = pin_at(turned + TAU * index / SAILS)


## Onde fica o pino da pá que está no ângulo (0 = três horas, à direita de quem olha de frente).
static func pin_at(angle: float) -> Vector3:
	return Vector3(cos(angle) * ARM, sin(angle) * ARM, PIN_AHEAD)


static func _floor_size() -> Vector3:
	return Vector3(FLOOR_HALF * 2.0, FLOOR_THICK, FLOOR_HALF * 2.0)


static func _box(body: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
