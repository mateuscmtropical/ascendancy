class_name WildsFloraSweep
extends RefCounted
## Tudo o que um golpe alcança nas plantas do mundo gerado, contado numa thread: numa explosão são
## dezenas de milhares, e contá-las no quadro derrubava o jogo. Trabalha em cima de uma cópia das
## plantas tirada na hora (a do Godot é de graça enquanto ninguém mexe). Pode começar antes do golpe
## (WildsBreakables.foresee_world_impact): quem carrega uma magia já sabe onde ela vai cair.

## Até onde (m) o golpe de verdade pode cair do que foi previsto.
const ORIGIN_SLACK: float = 0.3

var hit: WildsFloraHit
## A conta, para quem espera por ela (FrameJobs.hold_for). Uma conta só se espera uma vez.
var task: int
## Pedaço -> índice das plantas que sobram nele: o fogo de uma explosão vai procurar em todos.
var indexes: Dictionary[Vector2i, WildsFloraIndex] = {}

var _contents: Array[WildsChunkContent]
var _flora: Array[Dictionary] = []
var _damages: Array[Dictionary] = []
var _corners: PackedVector3Array = PackedVector3Array()
var _reach: float
var _on_breaking: Callable
var _on_swept: Callable
var _is_cancelled: bool = false


## damages: o estrago que cada um de contents já tem. on_breaking(content, chave, índice, hit): uma
## planta que quebra; on_swept(WildsSweptGroup, hit): as que somem ou deitam de uma vez.
func _init(
	strike: WildsFloraHit,
	contents: Array[WildsChunkContent],
	damages: Array[Dictionary],
	on_breaking: Callable,
	on_swept: Callable
) -> void:
	hit = strike
	_contents = contents
	_reach = hit.standing_reach()
	_on_breaking = on_breaking
	_on_swept = on_swept

	for content in contents:
		_flora.append(content.chunk().flora.duplicate(true))
		_corners.append(content.chunk().origin())

	for damage in damages:
		_damages.append(damage.duplicate())

	task = OwnThreads.start(_run)


## Serve para o golpe strike nos pedaços contents, ou o mundo já é outro?
func foresees(strike: WildsFloraHit, contents: Array[WildsChunkContent]) -> bool:
	return (
		hit.impact.is_like(strike.impact, ORIGIN_SLACK)
		and is_equal_approx(hit.blast_radius, strike.blast_radius)
		and _contents == contents
	)


## Ninguém vai usar: a thread larga a conta no meio.
func cancel() -> void:
	_is_cancelled = true
	OwnThreads.wait_for(task)


func is_cancelled() -> bool:
	return _is_cancelled


func _run() -> void:
	for index in _contents.size():
		_sweep_chunk(index)

		if hit.has_zones() and not _is_cancelled:
			indexes[WildsChunk.coords_of(_corners[index].x, _corners[index].z)] = (
				WildsFloraIndex.new(_flora[index], _corners[index])
			)


func _sweep_chunk(index: int) -> void:
	var low_area: Rect2 = hit.area(hit.low_reach())
	var tall_area: Rect2 = hit.area(_reach)
	var corner: Vector3 = _corners[index]

	for key: int in _flora[index]:
		var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(WildsFlora.kind_of(key))
		var area: Rect2 = low_area if sort == WildsFloraBreaker.Sort.LOW else tall_area

		if _is_cancelled:
			return

		if _cell_is_near(key, Vector2(corner.x, corner.z), area):
			_flora[index][key] = _sweep_group(
				WildsSweptGroup.new(
					_contents[index], corner, key, _flora[index][key], _damages[index]
				)
			)


## As plantas do grupo como ficam depois do golpe.
func _sweep_group(group: WildsSweptGroup) -> PackedFloat32Array:
	var is_low: bool = group.is_low()
	var breaking: Dictionary[int, int] = group.sweep(
		hit, minf(_reach, hit.low_reach()) if is_low else _reach
	)

	# O grupo vai antes do que quebra nele: depois, o resultado pronto já não valeria.
	if not group.is_empty() and is_low:
		hit.add_low_job(group.first_ring, _on_swept.bind(group, hit))
	elif not group.is_empty():
		hit.add_job(
			breaking.values().reduce(mini, group.first_ring) as int, _on_swept.bind(group, hit)
		)

	for index in breaking:
		_count_throw(group, index)
		hit.add_job(breaking[index], _on_breaking.bind(group.content, group.key, index, hit))

	return group.after


func _count_throw(group: WildsSweptGroup, index: int) -> void:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(group.key)
	var placed: Transform3D = group.placed_of(index)

	if WildsThrownPlant.is_thrown(kind, placed, hit):
		hit.thrown_from[placed] = WildsThrownPlant.new(kind, placed, hit, group.was_lying(index))


## Das espécies repartidas em células, só as que o alcance encosta.
@warning_ignore("integer_division")
static func _cell_is_near(key: int, corner: Vector2, reach_area: Rect2) -> bool:
	var cells: int = WildsFlora.rules()[WildsFlora.kind_of(key)].cells
	var cell_size: float = WildsChunk.SIZE / cells
	var cell: int = key / WildsFlora.Kind.size() - 1
	var area: Rect2 = Rect2(
		corner + Vector2(cell % cells, cell / cells) * cell_size, Vector2.ONE * cell_size
	)

	return cell < 0 or area.intersects(reach_area)
