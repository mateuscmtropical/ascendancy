class_name WildsScarGround
extends BlastGround
## O chão de cratera do mundo gerado (WildsScar): o BlastGround mais o talho que o corte abre na
## encosta (CutTrench). Sara e volta com o resto (restore, cura do BlastGround).

## Terra revolvida no fundo e nas paredes do talho (as paredes íngremes mostram a rocha no shader).
const TRENCH_BURN: float = BlastGround.SOIL_BURN

## Algum trecho mudou o chão desde a última subida para a GPU e a colisão.
var _is_trench_dirty: bool = false


## Abre o talho do trecho impact do corte whole: dentro da faixa da lâmina, o chão que sobe acima
## do fio e de onde o corte saiu desce até o fundo do talho (CutTrench). slice como em dig_crater.
func cut_trench(impact: Impact, whole: Impact, slice: Vector2i = WHOLE) -> void:
	var footprint: Rect2 = CutTrench.footprint(impact)
	var center: Vector2 = _sample_position(_world_point(footprint.get_center()))
	var area: Rect2i = _slice_of(_sample_area(center, footprint.size.length() / 2.0), slice)
	var corner: Vector2 = Vector2(global_position.x, global_position.z) - Vector2.ONE * size / 2.0

	for offset in area.size.x * area.size.y:
		var sample: Vector2i = _sample_in_area(area, offset)
		var index: int = _sample_index(sample)
		var meters: Vector2 = Vector2(sample) / vertices_per_meter
		var base: float = global_position.y + relief.height_at(meters)
		var ground_height: float = base + _heights[index]
		var rough: float = CraterProfile.roughness(sample, vertices_per_meter)
		var dug: float = CutTrench.dug_height(impact, whole, corner + meters, ground_height, rough)

		if dug >= ground_height:
			continue

		_heights[index] = dug - base
		_write_mask(index, BURN_CHANNEL, TRENCH_BURN, false)
		_is_trench_dirty = true

	if not _is_trench_dirty or slice.x != slice.y - 1:
		return

	_is_trench_dirty = false
	_mark_mask_dirty()
	_record_damage(area)
	_height_texture.update(_height_image())
	_body.follow(_heights)


func _world_point(point: Vector2) -> Vector3:
	return Vector3(point.x, global_position.y, point.y)
