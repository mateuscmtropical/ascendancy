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
## Cópia da máscara do chão de quando a lista foi pedida.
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
	plan._mask = ground.mask().duplicate()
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


## A thread da lista já acabou? Na thread principal.
func is_ready() -> bool:
	if not OwnThreads.is_done(_task):
		return false

	finish()

	return true


## A lista é da frente kindling (como o FireCells a guarda)?
func holds_for(kindling: Vector4) -> bool:
	return Vector3(kindling.x, kindling.y, kindling.z) == front


## Quantas posições a partir de order a lista dá como recusadas, sem passar de most.
func refused_from(order: int, most: int) -> int:
	var next: int = orders[mini(orders.bsearch(order), orders.size() - 1)]

	return clampi(next - order, 0, most)


## Espera a thread da lista. Quem larga a lista chama antes.
func finish() -> void:
	OwnThreads.wait_for(_task)


## Roda na thread: só lê o que é da lista.
func _list() -> void:
	if front.z < 0.0:
		orders.append(orders_of(front.z))
		return
	var center := Vector2(front.x, front.y)
	var origin := Vector2i(center.floor())
	var grid := Rect2i(0, 0, _columns, _columns)
	var samples := Rect2i(0, 0, _samples_per_side, _samples_per_side)
	var last := _columns - 1
	var end := orders_of(front.z)

	if grid.has_point(origin) and _can_light_cell(origin, center, samples):
		orders.append(0)
	# Só os anéis que chegam à grade; cada lado conserva o índice da espiral
	# completa mesmo que o início ou o fim dele fiquem fora desta frente.
	if last >= 0:
		var first_ring := maxi(
			1, maxi(maxi(-origin.x, origin.x - last), maxi(-origin.y, origin.y - last))
		)
		var far_ring := maxi(
			maxi(absi(origin.x), absi(last - origin.x)), maxi(absi(origin.y), absi(last - origin.y))
		)
		for ring in range(first_ring, mini(ceili(front.z) + 1, far_ring) + 1):
			var width := 2 * ring
			var order := (width - 1) * (width - 1)
			for side in 4:
				_list_side(
					origin + RING_CORNERS[side] * ring, RING_DIRECTIONS[side],
					width, order, center, samples
				)
				order += width
	orders.append(end)


func _list_side(
	start: Vector2i, along: Vector2i, width: int, order: int, center: Vector2, samples: Rect2i
) -> void:
	var horizontal := along.x != 0
	var fixed_coord := start.y if horizontal else start.x
	if fixed_coord < 0 or fixed_coord >= _columns:
		return
	var moving := start.x if horizontal else start.y
	var positive := (along.x if horizontal else along.y) > 0
	var first := maxi(0, -moving if positive else moving - (_columns - 1))
	var limit := mini(width, _columns - moving if positive else moving + 1)
	var cell := start + along * first

	for offset in range(first, limit):
		if _can_light_cell(cell, center, samples):
			orders.append(order + offset)
		cell += along


func _can_light_cell(cell: Vector2i, center: Vector2, samples: Rect2i) -> bool:
	var middle: Vector2 = Vector2(cell) + Vector2(0.5, 0.5)
	if middle.distance_to(center) > front.z:
		return false

	# Fora do chão, quem decide é a célula na hora.
	var sample := Vector2i((middle * _samples_per_cell).round())
	if not samples.has_point(sample):
		return true
	var index: int = (sample.y * _samples_per_side + sample.x) * BlastGround.MASK_CHANNELS

	return _mask[index + BlastGround.BURN_CHANNEL] / 255.0 <= FireGrid.FUEL_BURN_LIMIT
