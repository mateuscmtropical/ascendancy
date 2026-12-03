class_name FireFrontPlan
extends RefCounted
## Uma frente de fogo (FireGrid.ignite): a ordem em que ela tenta as células, anel quadrado por
## anel a partir da do meio, e, para a frente grande, a lista das posições em que a célula ainda
## pode acender (dentro da grade, dentro do raio, num chão que ainda é grama). No estouro cheio são
## umas 1 250 de 7 500; as outras a frente só conta, sem perguntar nada ao chão. A lista sai de uma
## thread, de uma cópia do queimado: o que queimou não volta a ser grama enquanto o chão não sara
## nem troca de máscara, e aí a lista deixa de valer.

const RING_CORNERS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)
]
const RING_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)
]
## Frente com mais posições que isto (duas levas de tentativas do FireGrid) ganha lista.
const LISTED_ORDERS: int = 800

## A frente: centro (x, y) e raio (z), em células.
var front: Vector3
## As posições que podem acender, em ordem, e por último a que fecha a frente.
var orders: PackedInt32Array = PackedInt32Array()

var _columns: int
## A máscara do chão de quando a lista foi pedida, e a cópia dela que a thread lê.
var _source: PackedByteArray
var _mask: PackedByteArray
var _samples_per_side: int
## Amostras do chão por célula de fogo.
var _samples_per_cell: float
var _task: int


## A lista da frente front de uma grade de columns células de lado em cima de ground, já a caminho
## numa thread; null para a frente pequena e para a grade cujos centros de célula não caem em cima
## das amostras do chão (o arredondamento de BlastGround.burn_at podia dar na amostra vizinha).
static func listed(
	planned: Vector3, columns: int, ground: BlastGround, cell_size: float
) -> FireFrontPlan:
	var samples_per_cell: float = cell_size * ground.vertices_per_meter
	var plan: FireFrontPlan

	if orders_of(planned.z) <= LISTED_ORDERS or fmod(samples_per_cell * 0.5, 1.0) != 0.0:
		return null

	plan = FireFrontPlan.new()
	plan.front = planned
	plan._columns = columns
	plan._source = ground.mask()
	plan._mask = plan._source.duplicate()
	plan._samples_per_side = roundi(sqrt(float(plan._mask.size()) / BlastGround.MASK_CHANNELS))
	plan._samples_per_cell = samples_per_cell
	plan._task = OwnThreads.start(plan._list)

	return plan


## Quantas posições tem uma frente de raio radius (em células): a última fecha a frente.
static func orders_of(radius: float) -> int:
	var side: int = 2 * ceili(radius) + 3

	return side * side


## O anel da posição order: o anel k ocupa de (2k - 1)² a (2k + 1)² - 1.
static func ring_of(order: int) -> int:
	return floori((sqrt(order) + 1.0) / 2.0)


## A célula da posição order de uma frente com o meio em center (em células): os quatro lados do
## anel, cada um com duas vezes o anel de células.
@warning_ignore("integer_division")
static func cell_at(center: Vector2, order: int) -> Vector2i:
	var ring: int = ring_of(order)
	var step: int = order - (2 * ring - 1) * (2 * ring - 1)
	var side: int

	if ring == 0:
		return Vector2i(center.floor())

	side = step / (ring * 2)

	return (
		Vector2i(center.floor())
		+ RING_CORNERS[side] * ring
		+ RING_DIRECTIONS[side] * (step % (ring * 2))
	)


## A lista está pronta e vale para kindling (a frente como o FireGrid a guarda), no chão de agora?
func holds_for(kindling: Vector4, ground: BlastGround) -> bool:
	if not OwnThreads.is_done(_task):
		return false

	finish()

	return is_same(_source, ground.mask()) and Vector3(kindling.x, kindling.y, kindling.z) == front


## Quantas posições a partir de order a lista dá como recusadas, sem passar de most.
func refused_from(order: int, most: int) -> int:
	var next: int = orders[mini(orders.bsearch(order), orders.size() - 1)]

	return clampi(next - order, 0, most)


## Espera a thread da lista. Quem larga a lista chama antes.
func finish() -> void:
	OwnThreads.wait_for(_task)


## Roda na thread: só lê o que é da lista.
func _list() -> void:
	var last: int = orders_of(front.z)

	for order in last:
		if _can_light(order):
			orders.append(order)

	orders.append(last)


func _can_light(order: int) -> bool:
	var center: Vector2 = Vector2(front.x, front.y)
	var cell: Vector2i = cell_at(center, order)
	var middle: Vector2 = Vector2(cell) + Vector2(0.5, 0.5)
	var sample: Vector2i = Vector2i((middle * _samples_per_cell).round())
	var index: int = (sample.y * _samples_per_side + sample.x) * BlastGround.MASK_CHANNELS

	if not Rect2i(0, 0, _columns, _columns).has_point(cell) or middle.distance_to(center) > front.z:
		return false

	# Fora do chão, quem decide é a célula na hora.
	if not Rect2i(0, 0, _samples_per_side, _samples_per_side).has_point(sample):
		return true

	return _mask[index + BlastGround.BURN_CHANNEL] / 255.0 <= FireGrid.FUEL_BURN_LIMIT
