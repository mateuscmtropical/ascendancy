class_name WildsTileCutMasks
extends RefCounted
## A máscara de cortes (WildsGrassCuts) já mandada a cada ladrilho da WildsGrass: um corte novo só
## reenvia os ladrilhos cuja máscara mudou, e só os ladrilhos embaixo dele são testados.

var _shown: Dictionary[Vector2i, Vector2i] = {}


## Os ladrilhos de tiles com a máscara dos cortes de agora; devolve quantos foram reenviados.
func show_all(
	tiles: Dictionary[Vector2i, MultiMeshInstance3D],
	lines: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int,
	tile_size: float
) -> int:
	var masks: Dictionary[Vector2i, Vector2i] = WildsGrassCuts.masks_by_tile(
		lines, half_widths, count, tile_size
	)
	var sent: int = 0

	for coords in tiles:
		var mask: Vector2i = masks.get(coords, Vector2i.ZERO)

		if _show(coords, tiles[coords], mask):
			sent += 1

	return sent


## Ladrilho novo (ou refeito) em coords: entra já com a máscara dos cortes vivos.
func show_new(
	coords: Vector2i,
	tile: MultiMeshInstance3D,
	lines: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int,
	tile_size: float
) -> void:
	var area: Rect2 = Rect2(Vector2(coords) * tile_size, Vector2.ONE * tile_size)
	var mask: Vector2i = WildsGrassCuts.mask_for_area(area, lines, half_widths, count)

	_shown.erase(coords)
	_show(coords, tile, mask)


## O ladrilho em coords saiu da cena.
func forget(coords: Vector2i) -> void:
	_shown.erase(coords)


func _show(coords: Vector2i, tile: MultiMeshInstance3D, mask: Vector2i) -> bool:
	if _shown.has(coords) and _shown[coords] == mask:
		return false

	_shown[coords] = mask
	WildsGrassCuts.show_tile_mask(tile, mask)

	return true
