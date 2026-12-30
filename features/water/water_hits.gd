class_name WaterHits
extends RefCounted
## Batidas na água (um pedaço que cai, um passo no raso, o choque de uma explosão): até MAX_HITS
## anéis que se abrem e somem no shader. Cada batida é Vector4(x, z, hora do começo, força); o
## anel vive LIFE_BASE + força * LIFE_PER_STRENGTH segundos. Cheio, a batida mais velha sai.

const MAX_HITS: int = 16
const LIFE_BASE: float = 1.4
const LIFE_PER_STRENGTH: float = 1.6
const MAX_STRENGTH: float = 4.0

var _hits: PackedVector4Array = PackedVector4Array()
var _oldest_start: float = INF
var _shortest_life: float = INF


func add(spot: Vector2, clock: float, strength: float) -> void:
	var hit: Vector4 = Vector4(spot.x, spot.y, clock, clampf(strength, 0.0, MAX_STRENGTH))

	_hits.append(hit)
	_oldest_start = minf(_oldest_start, hit.z)
	_shortest_life = minf(_shortest_life, life_of(hit.w))

	if _hits.size() > MAX_HITS:
		_hits.remove_at(0)


## Tira as batidas que já acabaram; devolve verdadeiro se tirou alguma.
func expire(clock: float) -> bool:
	# Se até a idade máxima for menor que a vida mínima, todas as batidas
	# continuam. Mantém a subtração e a borda exata do teste abaixo.
	if _hits.is_empty() or clock - _oldest_start < _shortest_life:
		return false

	var used: int = 0
	var size: int = _hits.size()
	var oldest: float = INF
	var shortest: float = INF

	for index in size:
		var hit: Vector4 = _hits[index]

		var life: float = life_of(hit.w)

		if clock - hit.z < life:
			oldest = minf(oldest, hit.z)
			shortest = minf(shortest, life)
			if used != index:
				_hits[used] = hit
			used += 1

	_oldest_start = oldest
	_shortest_life = shortest
	if used == size:
		return false

	_hits.resize(used)
	return true



static func life_of(strength: float) -> float:
	return LIFE_BASE + strength * LIFE_PER_STRENGTH


func count() -> int:
	return _hits.size()


func hit_at(index: int) -> Vector4:
	return _hits[index]


## Os MAX_HITS números do uniform do shader (as sobras com força 0).
func padded() -> PackedVector4Array:
	var shown: PackedVector4Array = _hits.duplicate()

	shown.resize(MAX_HITS)

	return shown


func clear() -> void:
	_hits.clear()
	_oldest_start = INF
	_shortest_life = INF
