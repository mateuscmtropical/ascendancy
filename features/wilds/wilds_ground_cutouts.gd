class_name WildsGroundCutouts
extends RefCounted
## Os furos do chão dos pedaços do mundo gerado (wilds_ground.tres, cutout_rects): onde há chão
## de cratera posto na cena o chão dos pedaços some; na pegada das cenas fixas da clareira, nunca.

## Tamanho do vetor cutout_rects em wilds_ground.gdshader.
const SHADER_CUTOUTS: int = 8
## O furo fica um tico para dentro do chão de cratera: sem fresta na emenda.
const CUTOUT_INSET: float = 0.05
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")


## Os furos (x mínimo, z mínimo, x máximo, z máximo) dos chões de cratera postos na cena.
static func of(placed: Array[WildsScar]) -> PackedVector4Array:
	var rects: PackedVector4Array = PackedVector4Array()

	for scar in placed:
		var inner: Rect2 = scar.rect.grow(-CUTOUT_INSET)

		rects.append(Vector4(inner.position.x, inner.position.y, inner.end.x, inner.end.y))

	return rects


## Passa ao shader do chão os furos dos chões de cratera postos na cena.
static func show(placed: Array[WildsScar]) -> void:
	var rects: PackedVector4Array = of(placed)

	GROUND_MATERIAL.set_shader_parameter(&"cutout_count", rects.size())
	rects.resize(SHADER_CUTOUTS)
	GROUND_MATERIAL.set_shader_parameter(&"cutout_rects", rects)


## A pegada das cenas fixas da clareira (null sem ela): lá dentro o chão não fura.
static func show_town(clearing: WildsClearing) -> void:
	var count: int = WildsTownEdge.shader_rect_count(clearing)

	GROUND_MATERIAL.set_shader_parameter(&"town_rects", WildsTownEdge.shader_rects(clearing))
	GROUND_MATERIAL.set_shader_parameter(&"town_rect_count", count)


## Nada de furo (o mundo gerado saiu da cena).
static func clear() -> void:
	GROUND_MATERIAL.set_shader_parameter(&"cutout_count", 0)
	GROUND_MATERIAL.set_shader_parameter(&"town_rect_count", 0)
