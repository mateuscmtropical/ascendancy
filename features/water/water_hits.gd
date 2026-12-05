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


func add(spot: Vector2, clock: float, strength: float) -> void:
	_hits.append(Vector4(spot.x, spot.y, clock, clampf(strength, 0.0, MAX_STRENGTH)))

	if _hits.size() > MAX_HITS:
		_hits.remove_at(0)


## Tira as batidas que já acabaram; devolve verdadeiro se tirou alguma.
func expire(clock: float) -> bool:
	var kept: PackedVector4Array = PackedVector4Array()

	for hit in _hits:
		if clock - hit.z < life_of(hit.w):
			kept.append(hit)

	var removed: bool = kept.size() != _hits.size()

	_hits = kept

	return removed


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
