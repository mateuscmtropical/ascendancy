class_name WildsGrassTreads
extends RefCounted
## Os chãos pisados do capim (WildsGrass.treads): onde alguém acampou ou parou (TroddenGround) os
## tufos não nascem no meio e ficam baixos na beira, até ele ir embora.

signal changed(patch: Vector3)

## Parte do raio em que não sobra tufo nenhum. Número do Claude, dono não escolheu.
const BARE: float = 0.72

## Quem pisou -> (x, z, raio).
var _patches: Dictionary[int, Vector3] = {}


func add(who: int, spot: Vector3, radius: float) -> void:
	_patches[who] = Vector3(spot.x, spot.z, radius)
	changed.emit(_patches[who])


func remove(who: int) -> void:
	var patch: Vector3 = _patches.get(who, Vector3.ZERO)

	if _patches.erase(who):
		changed.emit(patch)


## Os que tocam o ladrilho (cópia: a conta dos tufos corre numa thread).
func on_tile(coords: Vector2i) -> PackedVector3Array:
	return PackedVector3Array(_patches.values().filter(touches.bind(coords)))


static func touches(patch: Vector3, coords: Vector2i) -> bool:
	return WildsGrass.tile_distance(coords, Vector2(patch.x, patch.y)) < patch.z


## Quanto da altura sobra num tufo: nada no meio, toco ralo na beira.
static func height_at(patches: PackedVector3Array, spot: Vector2, draw: float) -> float:
	var height: float = 1.0

	for patch in patches:
		var share: float = Vector2(patch.x, patch.y).distance_to(spot) / patch.z

		if share < BARE + (1.0 - BARE) * 0.6 * draw:
			return 0.0

		height = minf(height, lerpf(0.3, 1.0, smoothstep(0.8, 1.15, share)))

	return height
