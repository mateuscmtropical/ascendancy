class_name WildsSweptGroup
extends RefCounted
## O que um golpe faz numa chave de chunk.flora de um pedaço, contado numa thread (WildsFloraSweep)
## em cima de uma cópia das plantas: as que somem todas de uma vez (o miúdo de chão e o que evapora
## no meio da explosão), com o resultado já pronto para trocar, e as que quebram uma a uma.

const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11

var content: WildsChunkContent
var key: int
## As transformações do grupo antes e depois de gone sair.
var before: PackedFloat32Array
var after: PackedFloat32Array
var gone: PackedInt32Array = PackedInt32Array()
## Vector2i(chave, índice) -> WildsBreakables.Damage.GONE de cada uma de gone.
var damage: Dictionary = {}
## O pé (x, z do pedaço) do que some e barrava quem anda.
var posts: PackedVector2Array = PackedVector2Array()
## O anel da primeira de gone.
var first_ring: int = 0

var _corner: Vector3
var _kind: WildsFlora.Kind
var _is_low: bool


func _init(
	swept: WildsChunkContent, corner: Vector3, flora_key: int, transforms: PackedFloat32Array
) -> void:
	content = swept
	key = flora_key
	before = transforms
	_corner = corner
	_kind = WildsFlora.kind_of(key)
	_is_low = WildsFloraBreaker.sort_of(_kind) == WildsFloraBreaker.Sort.LOW


func is_low() -> bool:
	return _is_low


## Separa as plantas que hit alcança; devolve índice -> anel das que quebram uma a uma.
@warning_ignore("integer_division")
func sweep(hit: WildsFloraHit, reach: float) -> Dictionary[int, int]:
	var breaking: Dictionary[int, int] = {}
	var corner: Vector2 = Vector2(_corner.x, _corner.z)

	for index in before.size() / FLOATS:
		var offset: int = index * FLOATS
		var foot: Vector2 = Vector2(before[offset + ORIGIN_X], before[offset + ORIGIN_Z])

		if hit.reaches(corner + foot, reach):
			_sort_plant(index, hit, breaking)

	if not gone.is_empty():
		after = _without_gone(before.duplicate())

	return breaking


## buffer sem as que somem. O resultado já vem pronto; só se alguém mexeu no grupo depois da conta
## se tira planta por planta.
func taken_from(buffer: PackedFloat32Array) -> PackedFloat32Array:
	return after.duplicate() if buffer == before else _without_gone(buffer)


func _without_gone(buffer: PackedFloat32Array) -> PackedFloat32Array:
	for index in gone:
		WildsChunkContent.write_transform(buffer, index * FLOATS, WildsChunkContent.NOTHING)

	return buffer


func _sort_plant(index: int, hit: WildsFloraHit, breaking: Dictionary[int, int]) -> void:
	var placed: Transform3D = WildsChunkContent.read_transform(before, index * FLOATS)
	var foot: Vector2 = Vector2(placed.origin.x, placed.origin.z)
	var ring: int

	if placed.basis == WildsChunkContent.NOTHING.basis:
		return

	placed.origin += _corner
	ring = hit.ring_of(Vector2(placed.origin.x, placed.origin.z))

	if hit.vaporizes(placed.origin) or (_is_low and hit.takes_low(placed, _kind)):
		first_ring = ring if gone.is_empty() else mini(first_ring, ring)
		gone.append(index)
		damage[Vector2i(key, index)] = WildsBreakables.Damage.GONE

		if not _is_low:
			posts.append(foot)
	elif not _is_low and hit.touches(placed, _kind):
		breaking[index] = ring
