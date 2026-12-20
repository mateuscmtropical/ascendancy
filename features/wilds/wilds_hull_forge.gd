class_name WildsHullForge
extends StaticBody3D
## Os cascos de colisão das árvores e pedras que um golpe previsto vai jogar (WildsThrownPlant),
## montados enquanto a magia carrega. A primeira vez que uma forma entra num nó CollisionShape3D
## custa caro (o nó acerta a forma e a física monta o casco convexo dela; medido: ~35 µs contra ~4
## da forma que já passou por um nó), e isso caía no quadro do estouro, uma vez por planta jogada.
## Este corpo não colide com nada (sem camada nem máscara): cada forma passa pelo nó de forma dele,
## só para ficar pronta. Tem de ser por um nó: entrar e sair de um corpo direto pelo
## PhysicsServer3D não poupa nada depois. No golpe, a planta leva o casco pronto (hull_for), com os
## mesmos cantos do que seria feito na hora; a que não foi prevista ganha um novo, como antes.

## Cascos montados por quadro da carga.
const HULLS_PER_FRAME: int = 8
## Cascos largados por quadro: todos juntos, no quadro do estouro, eram 10 ms.
const DROPS_PER_FRAME: int = 60

## Quantos cascos prontos os golpes já levaram, e quantos tiveram de ser feitos na hora.
var taken_count: int = 0
var missed_count: int = 0

## Contas de golpe (WildsFloraSweep) cuja thread ainda não acabou.
var _sweeps: Array[WildsFloraSweep] = []
## Os cantos dos cascos de cada conta que já acabou: a conta largada (a mira mudou, veio outra no
## lugar) leva os cascos dela, que nenhum golpe vai pedir.
var _points_by_sweep: Dictionary[WildsFloraSweep, Array] = {}
## Cantos dos cascos à espera da vez, e os já montados por eles.
var _waiting: Array[PackedVector3Array] = []
var _hull_by_points: Dictionary[PackedVector3Array, ConvexPolygonShape3D] = {}
## A última conta que pediu cada casco, e os de contas largadas à espera da vez de sair.
var _sweep_by_points: Dictionary[PackedVector3Array, WildsFloraSweep] = {}
var _dropping: Array[PackedVector3Array] = []
var _anvil: CollisionShape3D = CollisionShape3D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	add_child(_anvil)
	set_process(false)


func _process(_delta: float) -> void:
	_sweeps = _sweeps.filter(_is_still_counting)

	for hull in mini(HULLS_PER_FRAME, _waiting.size()):
		_forge(_waiting.pop_back())

	for drop in mini(DROPS_PER_FRAME, _dropping.size()):
		_drop(_dropping.pop_back())

	if _dropping.is_empty() and _sweeps.is_empty() and _waiting.is_empty():
		_rest()


## Os cascos do que a conta sweep vai jogar entram na fila assim que a thread dela acabar.
func forge_for(sweep: WildsFloraSweep) -> void:
	_drop_cancelled()
	_sweeps.append(sweep)
	set_process(true)


## O casco de cantos points: o que a carga deixou montado, ou um novo se ela não chegou nele.
func hull_for(points: PackedVector3Array) -> ConvexPolygonShape3D:
	var hull: ConvexPolygonShape3D = _hull_by_points.get(points)

	if hull == null:
		missed_count += 1

		return WildsFloraBreaker.hull_with(points)

	taken_count += 1
	_hull_by_points.erase(points)
	_sweep_by_points.erase(points)

	return hull


## O golpe chegou: o que faltava montar fica para a hora de cada planta (montar agora, no estouro,
## custaria o mesmo e mais cedo).
func stop() -> void:
	_drop_cancelled()
	_sweeps.clear()
	_waiting.clear()
	_anvil.shape = null
	set_process(not _dropping.is_empty())


## Esquece tudo, também os cascos prontos que nenhum golpe levou.
func clear() -> void:
	stop()
	_points_by_sweep.clear()
	_dropping.clear()
	_sweep_by_points.clear()
	_hull_by_points.clear()
	_rest()


func ready_count() -> int:
	return _hull_by_points.size()


func is_idle() -> bool:
	return not is_processing()


## Falso quando a thread de sweep acabou (os cascos dela vão para a fila) ou foi largada.
func _is_still_counting(sweep: WildsFloraSweep) -> bool:
	if sweep.is_cancelled():
		return false

	if not OwnThreads.is_done(sweep.task):
		return true

	_points_by_sweep[sweep] = sweep.hit.thrown_from.values().map(_hull_points_of)

	for points: PackedVector3Array in _points_by_sweep[sweep]:
		_sweep_by_points[points] = sweep

		if not _hull_by_points.has(points):
			_waiting.append(points)

	return false


func _hull_points_of(thrown: WildsThrownPlant) -> PackedVector3Array:
	return thrown.hull_points


## O casco que outra conta, ainda de pé, pediu depois fica.
func _drop(points: PackedVector3Array) -> void:
	if not _sweep_by_points.has(points) or _sweep_by_points[points].is_cancelled():
		_hull_by_points.erase(points)
		_sweep_by_points.erase(points)


## Os cascos prontos das contas largadas vão sair, uns poucos por quadro.
func _drop_cancelled() -> void:
	for sweep: WildsFloraSweep in _points_by_sweep.keys():
		if sweep.is_cancelled():
			_dropping.append_array(_points_by_sweep[sweep])
			_points_by_sweep.erase(sweep)


## A forma passa pelo nó de forma deste corpo (a de antes sai): fica pronta para a peça.
func _forge(points: PackedVector3Array) -> void:
	var hull: ConvexPolygonShape3D

	if _hull_by_points.has(points):
		return

	hull = WildsFloraBreaker.hull_with(points)
	_anvil.shape = hull
	_hull_by_points[points] = hull


## Nada mais a montar: o nó larga a última forma.
func _rest() -> void:
	_anvil.shape = null
	set_process(false)
