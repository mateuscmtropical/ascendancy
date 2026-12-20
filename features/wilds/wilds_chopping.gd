class_name WildsChopping
extends RefCounted
## O machado da espada: um golpe só não derruba árvore (300 de energia contra 50 a 100 do corte),
## mas cada golpe do jogador (Impact.is_edged) soma a energia que chegou nela, e ao passar da
## resistência ela quebra no toco e tomba como se tivesse levado um golpe forte (WildsBreakables).
## Cada lasca soa na madeira. O acúmulo é por árvore (pedaço, chave de chunk.flora, índice) e some
## quando o pedaço sai da cena.

## Folga (m) além do raio do golpe em que se procura árvore.
const CHOP_MARGIN: float = 1.0

## Pedaço -> Vector2i(chave, índice) -> energia somada.
var _taken_by_chunk: Dictionary[Vector2i, Dictionary] = {}
var _harm: WildsFloraDamage
## Callable(WildsChunk) -> WildsFloraIndex.
var _index_of: Callable
## Callable(content, planta, WildsThrownPlant, hit): a árvore que passou da conta tomba.
var _on_fall: Callable


func _init(harm: WildsFloraDamage, index_of: Callable, on_fall: Callable) -> void:
	_harm = harm
	_index_of = index_of
	_on_fall = on_fall


## O golpe de espada hit racha as árvores que alcança nos pedaços contents.
func chop(hit: WildsFloraHit, contents: Array[WildsChunkContent], context: Node3D) -> void:
	contents.map(_chop_in.bind(hit, context))


## Soma energy na árvore e devolve o total dela.
func add(coords: Vector2i, plant: Vector2i, energy: float) -> float:
	var taken: Dictionary = _taken_by_chunk.get_or_add(coords, {})
	var total: float = taken.get(plant, 0.0) + energy

	taken[plant] = total

	return total


func total_of(coords: Vector2i, plant: Vector2i) -> float:
	return _taken_by_chunk.get(coords, {}).get(plant, 0.0)


## O pedaço saiu da cena: as árvores dele voltam inteiras quando ele voltar.
func forget_chunk(coords: Vector2i) -> void:
	_taken_by_chunk.erase(coords)


func clear() -> void:
	_taken_by_chunk.clear()


func _chop_in(content: WildsChunkContent, hit: WildsFloraHit, context: Node3D) -> void:
	var center: Vector2 = Vector2(hit.impact.origin.x, hit.impact.origin.z)
	var plants: Array[Vector2i] = WildsFloraIndex.trees_within(
		content.chunk().flora, content.chunk().origin(), center, hit.impact.radius + CHOP_MARGIN
	)

	plants.map(_chop_plant.bind(content, hit, context))


func _chop_plant(
	plant: Vector2i, content: WildsChunkContent, hit: WildsFloraHit, context: Node3D
) -> void:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(plant.x)
	var placed: Transform3D = content.base_transform(plant.x, plant.y)
	var coords: Vector2i = content.chunk().coords
	var is_standing: bool = (
		_harm.at(content, plant.x, plant.y) < 0 and placed.basis != WildsChunkContent.NOTHING.basis
	)
	var energy: float

	if WildsFloraBreaker.sort_of(kind) != WildsFloraBreaker.Sort.TREE or not is_standing:
		return

	placed.origin += content.chunk().origin()
	energy = hit.energy_on(placed, WildsFloraDebris.height_of(kind, placed))

	if energy <= 0.0:
		return

	Destruction.play_sound_at(Destruction.HIT_WOOD, placed.origin, energy, context)

	if add(coords, plant, energy) > WildsBreakables.RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.TREE]:
		_taken_by_chunk[coords].erase(plant)
		_on_fall.call(content, plant, WildsThrownPlant.new(kind, placed, hit), hit)
