class_name WaterStyles
extends RefCounted
## Qual estilo de água (WaterStyle) cada andar usa. Andar novo só ganha uma linha em
## STYLE_BY_FLOOR (ou um estilo novo em PRESETS); sem linha, vale o do rio claro.

const PRESETS: Dictionary[StringName, WaterStyle] = {
	&"clear": preload("res://features/water/styles/clear.tres"),
	&"swamp": preload("res://features/water/styles/swamp.tres"),
	&"glacier": preload("res://features/water/styles/glacier.tres"),
}
const DEFAULT_PRESET: StringName = &"clear"
## Andar (a partir de 0) -> nome do estilo em PRESETS.
const STYLE_BY_FLOOR: Dictionary[int, StringName] = {}


## by_floor troca o mapa dos andares (para teste).
static func for_floor(floor_index: int, by_floor: Dictionary = STYLE_BY_FLOOR) -> WaterStyle:
	var preset: StringName = by_floor.get(floor_index, DEFAULT_PRESET)

	return PRESETS[preset]
