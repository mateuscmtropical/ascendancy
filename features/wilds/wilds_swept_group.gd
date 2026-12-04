class_name WildsSweptGroup
extends RefCounted
## O que um golpe faz numa chave de chunk.flora de um pedaço, contado numa thread (WildsFloraSweep)
## em cima de uma cópia das plantas, com o resultado já pronto para trocar de uma vez: as que somem
## (o miúdo de chão, o que evapora no meio da explosão, a moita que queima nela) e as que o vento da
## explosão deita (a árvore tomba, a moita amassa). O resto quebra uma a uma (sweep devolve quais).

const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const ORIGIN_X: int = 3
const ORIGIN_Y: int = 7
const ORIGIN_Z: int = 11

var content: WildsChunkContent
var key: int
## As transformações do grupo antes e depois do golpe.
var before: PackedFloat32Array
var after: PackedFloat32Array
var gone: PackedInt32Array = PackedInt32Array()
## As que o vento deita: as amassadas e as tombadas.
var laid: PackedInt32Array = PackedInt32Array()
## Vector2i(chave, índice) -> WildsBreakables.Damage de cada uma de gone e de cada uma de laid.
var gone_damage: Dictionary = {}
var laid_damage: Dictionary = {}
## Vector2i(chave, índice) -> Transform3D (no pedaço) da árvore tombada.
var lying: Dictionary = {}
## Índice -> como a árvore tomba (WildsTreeFalls.path_of), com o instante contado do estouro.
var falls: Dictionary[int, Vector4] = {}
## after com a queda de cada árvore, como a placa recebe (WildsFallingGroup).
var falling: PackedFloat32Array
## O pé (x, z do pedaço) do que barrava quem anda e some, e o do que tomba.
var gone_posts: PackedVector2Array = PackedVector2Array()
var laid_posts: PackedVector2Array = PackedVector2Array()
## O anel da primeira que some ou deita.
var first_ring: int = 0

var _corner: Vector3
var _kind: WildsFlora.Kind
var _sort: WildsFloraBreaker.Sort
var _damage_before: Dictionary


## damage: o estrago que o pedaço já tem (WildsBreakables.damage_of).
func _init(
	swept: WildsChunkContent,
	corner: Vector3,
	flora_key: int,
	transforms: PackedFloat32Array,
	damage: Dictionary = {}
) -> void:
	content = swept
	key = flora_key
	before = transforms
	_corner = corner
	_kind = WildsFlora.kind_of(key)
	_sort = WildsFloraBreaker.sort_of(_kind)
	_damage_before = damage


func is_low() -> bool:
	return _sort == WildsFloraBreaker.Sort.LOW


func is_empty() -> bool:
	return gone.is_empty() and laid.is_empty()


## Separa as plantas que hit alcança; devolve índice -> anel das que quebram uma a uma.
@warning_ignore("integer_division")
func sweep(hit: WildsFloraHit, reach: float) -> Dictionary[int, int]:
	var breaking: Dictionary[int, int] = {}
	var corner: Vector2 = Vector2(_corner.x, _corner.z)

	after = before.duplicate()

	for index in before.size() / FLOATS:
		if hit.reaches(corner + _foot_of(index), reach):
			_sort_plant(index, hit, breaking)

	if not falls.is_empty():
		falling = WildsFallingGroup.interleaved(after, falls)

	return breaking


## As que o vento deita seguem como a conta as viu? Senão laid tem de ser contado de novo.
func is_current(chunk: WildsChunk) -> bool:
	var flora: PackedFloat32Array = chunk.flora[key]

	return flora == before or Array(laid).all(_is_as_before.bind(flora))


## buffer (o de verdade ou o desenhado) depois do golpe. O resultado já vem pronto; só se alguém
## mexeu no grupo depois da conta (o chão de cratera o moveu) se troca planta por planta.
func changed_from(buffer: PackedFloat32Array, lays: bool) -> PackedFloat32Array:
	if buffer == before and lays:
		return after.duplicate()

	for index in gone:
		WildsChunkContent.write_transform(buffer, index * FLOATS, WildsChunkContent.NOTHING)

	if lays:
		Array(laid).map(_lay_in.bind(buffer))

	return buffer


## O relógio das quedas (WildsTreeFalls) marcava clock no instante do estouro.
func time_falls(clock: float) -> void:
	var later: Vector4 = Vector4(0.0, 0.0, clock, 0.0)

	for index in falls:
		falls[index] += later

	falling = WildsFallingGroup.delayed(falling, falls)


## Quando, no relógio das quedas, a última árvore acaba de deitar.
func last_landing() -> float:
	var last: float = 0.0

	for fall: Vector4 in falls.values():
		last = maxf(last, fall.z + fall.w)

	return last


## Onde (no mundo) a planta index estava antes do golpe.
func placed_of(index: int) -> Transform3D:
	var placed: Transform3D = WildsChunkContent.read_transform(before, index * FLOATS)

	placed.origin += _corner

	return placed


## Um vento de antes já tinha deitado a árvore index?
func was_lying(index: int) -> bool:
	return _damage_before.get(Vector2i(key, index), -1) == WildsBreakables.Damage.FELLED


## O buffer que a placa recebe com as árvores caindo, desenhadas como transforms.
func falling_from(transforms: PackedFloat32Array) -> PackedFloat32Array:
	if transforms == after:
		return falling.duplicate()

	return WildsFallingGroup.interleaved(transforms, falls)


## A planta deitada no lugar dela em buffer, no chão em que já estava desenhada; a que o fogo
## escondeu continua escondida.
func _lay_in(index: int, buffer: PackedFloat32Array) -> void:
	var offset: int = index * FLOATS
	var drawn: Transform3D = WildsChunkContent.read_transform(buffer, offset)
	var placed: Transform3D = WildsChunkContent.read_transform(after, offset)

	if drawn.basis == WildsChunkContent.NOTHING.basis:
		return

	placed.origin.y += drawn.origin.y - before[offset + ORIGIN_Y]
	WildsChunkContent.write_transform(buffer, offset, placed)


func _sort_plant(index: int, hit: WildsFloraHit, breaking: Dictionary[int, int]) -> void:
	var placed: Transform3D = WildsChunkContent.read_transform(before, index * FLOATS)
	var ring: int

	if placed.basis == WildsChunkContent.NOTHING.basis:
		return

	placed.origin += _corner
	ring = hit.ring_of(Vector2(placed.origin.x, placed.origin.z))

	if (
		hit.vaporizes(placed.origin)
		or (is_low() and (hit.burns(placed.origin) or hit.beats(placed, _kind)))
	):
		_take(index, ring)
	elif not is_low() and _may_break(placed, hit) and not _is_swept_away(index, placed, hit, ring):
		breaking[index] = ring


## A pedra nunca sai do lugar: a que aguenta o golpe agora também aguenta na vez dela.
func _may_break(placed: Transform3D, hit: WildsFloraHit) -> bool:
	if _sort == WildsFloraBreaker.Sort.STONE:
		return hit.beats(placed, _kind)

	return hit.touches(placed, _kind)


## A moita e, depois do fogo, a árvore de uma explosão nunca viram peça solta: somem, deitam ou
## ficam como estão, e nada resta para quebrar.
func _is_swept_away(index: int, placed: Transform3D, hit: WildsFloraHit, ring: int) -> bool:
	var damage: int = _damage_before.get(Vector2i(key, index), -1)
	var is_shrub: bool = _sort == WildsFloraBreaker.Sort.SHRUB
	var is_tree_in_wind: bool = (
		_sort == WildsFloraBreaker.Sort.TREE and hit.is_beyond_fire(placed.origin)
	)

	if not hit.has_zones() or not (is_shrub or is_tree_in_wind):
		return false

	if is_shrub and hit.burns(placed.origin):
		_take(index, ring)
	elif is_shrub and damage < 0 and (hit.fells(placed.origin) or hit.beats(placed, _kind)):
		_lay(
			index,
			ring,
			WildsBreakables.Damage.FLAT,
			WildsFloraBreaker.flattened(WildsChunkContent.read_transform(before, index * FLOATS))
		)
	elif is_tree_in_wind and not was_lying(index) and hit.fells(placed.origin):
		_fell(index, ring, placed, hit)

	return true


func _take(index: int, ring: int) -> void:
	_note_ring(ring)
	gone.append(index)
	gone_damage[Vector2i(key, index)] = WildsBreakables.Damage.GONE
	WildsChunkContent.write_transform(after, index * FLOATS, WildsChunkContent.NOTHING)

	if not is_low():
		gone_posts.append(_foot_of(index))


func _is_as_before(index: int, flora: PackedFloat32Array) -> bool:
	var first: int = index * FLOATS

	return flora.slice(first, first + FLOATS) == before.slice(first, first + FLOATS)


## placed: onde a planta fica deitada, no pedaço.
func _lay(index: int, ring: int, damage: WildsBreakables.Damage, placed: Transform3D) -> void:
	_note_ring(ring)
	laid.append(index)
	laid_damage[Vector2i(key, index)] = damage
	WildsChunkContent.write_transform(after, index * FLOATS, placed)


func _fell(index: int, ring: int, placed: Transform3D, hit: WildsFloraHit) -> void:
	var size: Vector3 = WildsFloraBreaker.size_of(_kind, placed)
	var fallen: Transform3D = WildsTreeFalls.lying(
		placed, hit.fall_direction(placed.origin), size, hit.ground
	)

	falls[index] = WildsTreeFalls.path_of(
		placed, fallen, size.z, WildsTreeFalls.wind_arrival(hit, placed.origin)
	)
	fallen.origin -= _corner
	_lay(index, ring, WildsBreakables.Damage.FELLED, fallen)
	lying[Vector2i(key, index)] = fallen
	laid_posts.append(_foot_of(index))


func _note_ring(ring: int) -> void:
	first_ring = ring if is_empty() else mini(first_ring, ring)


func _foot_of(index: int) -> Vector2:
	var offset: int = index * FLOATS

	return Vector2(before[offset + ORIGIN_X], before[offset + ORIGIN_Z])
