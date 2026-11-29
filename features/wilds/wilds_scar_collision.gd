class_name WildsScarCollision
extends RefCounted
## Colisão dos pedaços do mundo gerado debaixo dos chões de cratera (WildsScars): guarda as alturas
## de cada pedaço como ele veio e afunda COLLISION_DROP por dentro de cada chão, para quem anda
## pisar na colisão da cratera. A fileira da borda fica (igual à borda do chão de cratera), e a
## pegada das cenas fixas também (lá o chão de cratera não aparece).

## Quanto afunda (abaixo de qualquer cratera).
const COLLISION_DROP: float = 12.0

## Alturas da colisão de cada pedaço como ele veio, antes de afundar debaixo de algum chão.
var _original: Dictionary[Vector2i, PackedFloat32Array] = {}


## Refaz a colisão do pedaço: a original, afundada por dentro de cada retângulo de scar_rects.
func sink(view: WildsChunkView, scar_rects: Array[Rect2], town: WildsClearing) -> void:
	var coords: Vector2i = view.chunk.coords

	if not _original.has(coords):
		_original[coords] = view.chunk.collision_heights.duplicate()

	view.chunk.collision_heights = _original[coords].duplicate()

	for area in scar_rects:
		_sink_samples(view.chunk, area, town)

	view.refresh_collision()


## O pedaço saiu ou voltou novo da cena: a altura guardada não vale mais.
func forget(coords: Vector2i) -> void:
	_original.erase(coords)


func _sink_samples(chunk: WildsChunk, area: Rect2, town: WildsClearing) -> void:
	var samples: int = WildsChunk.COLLISION_SAMPLES
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var first: Vector2i = Vector2i((area.position - corner).floor()).clampi(0, samples - 1)
	var last: Vector2i = Vector2i((area.end - corner).ceil()).clampi(0, samples - 1)
	var span: Vector2i = last - first + Vector2i.ONE
	var inner: Rect2 = area.grow(-0.001)
	var near_town: bool = WildsTownEdge.touches(town, area)

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var sample: Vector2i = first + Vector2i(offset % span.x, offset / span.x)
		var world: Vector2 = corner + Vector2(sample)
		var is_sunk: bool = (
			inner.has_point(world) and not (near_town and WildsTownEdge.contains(town, world))
		)

		if is_sunk:
			chunk.collision_heights[sample.y * samples + sample.x] -= COLLISION_DROP
