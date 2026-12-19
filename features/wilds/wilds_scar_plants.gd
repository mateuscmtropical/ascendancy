class_name WildsScarPlants
extends RefCounted
## As tarefas das plantas na fila do WildsScars: entregar as de cada pedaço ao chão de cratera
## (WildsScar.track_flora, que as conta numa thread) e acertá-las com o estrago. As que vieram
## contadas para a explosão prevista entram prontas; as outras, em partes.

const PLANTS_PER_JOB: int = 300

var _scars: WildsScars
## Acertos que esperam a thread acabar de contar as plantas: voltam para a fila no quadro que vem.
var _late: Array[Callable] = []


func _init(scars: WildsScars) -> void:
	_scars = scars


## Entrega ao chão as plantas do pedaço em coords.
func track(scar: WildsScar, coords: Vector2i) -> void:
	var view: WildsChunkView = _scars.view_at(coords)

	if not _is_placed(scar) or view == null:
		return

	scar.track_flora(view)

	# No chão ainda liso elas já estão na altura certa; no da explosão prevista que ainda vem, o
	# estouro as acerta.
	if scar.ground.is_damaged() and (scar.draft == null or scar.shown != null):
		_scars.push(_conform_chunk.bind(scar, coords))


## Acerta as plantas com o chão depois do que já está na fila (uma vez por leva de estrago); area
## é onde o chão mexeu (x e z do mundo), e só as plantas dela são conferidas.
func conform_soon(scar: WildsScar, area: Rect2 = WildsScar.EVERYWHERE) -> void:
	if scar.mark_flora_dirty(area):
		_scars.push(_conform_each_chunk.bind(scar))


## Devolve à fila os acertos que esperavam; false se não havia nenhum.
func retry_late() -> bool:
	var late: Array[Callable] = _late

	_late = []
	late.map(_scars.push)

	return not late.is_empty()


func clear() -> void:
	_late.clear()


func _conform_each_chunk(scar: WildsScar) -> void:
	var area: Rect2 = scar.dirty_flora_area()

	for coords in scar.take_dirty_flora():
		_scars.push(_conform_chunk.bind(scar, coords, area))


## Acerta as plantas do pedaço quando a thread acabar de contá-las: as que vieram contadas para a
## explosão entram prontas, grupo por grupo (só as do grupo em que alguém mexeu vão uma a uma); as
## outras, todas uma a uma. Uma a uma é sempre em partes de até PLANTS_PER_JOB.
func _conform_chunk(scar: WildsScar, coords: Vector2i, area: Rect2 = WildsScar.EVERYWHERE) -> void:
	if not _is_placed(scar):
		return

	if not scar.is_flora_ready(coords):
		_late.append(_conform_chunk.bind(scar, coords, area))

		return

	if scar.has_foreseen_flora(coords):
		_push_parts(scar.settle_chunk_flora, coords, scar.settle_foreseen_flora(coords))

		return

	# bind encadeado lê da direita para a esquerda: conform_chunk_flora(coords, parte, area).
	_push_parts(scar.conform_chunk_flora.bind(area), coords, maxi(scar.plant_count_of(coords), 1))


## Põe na fila job (recebe o pedaço e a parte x de y) em partes de até PLANTS_PER_JOB plantas.
func _push_parts(job: Callable, coords: Vector2i, plants: int) -> void:
	var parts: int = ceili(plants / float(PLANTS_PER_JOB))

	for part in parts:
		_scars.push(job.bind(coords, Vector2i(part, parts)))


func _is_placed(scar: WildsScar) -> bool:
	return is_instance_valid(scar) and scar.is_inside_tree()
