class_name WildsGroundCutouts
extends RefCounted
## Os furos do chão dos pedaços do mundo gerado (wilds_ground.tres, cutout_rects): onde há chão
## de cratera posto na cena o chão dos pedaços some; na pegada das cenas fixas da clareira, nunca.

## Só as marcas do terreno são comuns: cada horizonte conserva seu próprio furo circular.
signal changed

## Tamanho do vetor cutout_rects em wilds_ground.gdshader.
const SHADER_CUTOUTS: int = 8
## O furo fica um tico para dentro do chão de cratera: sem fresta na emenda.
const CUTOUT_INSET: float = 0.05
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")

var _cutouts: PackedVector4Array = PackedVector4Array()
var _towns: PackedVector4Array = PackedVector4Array()
var _cutout_count: int = 0
var _town_count: int = 0
var _bounds: Vector4


func _init() -> void:
	_cutouts.resize(SHADER_CUTOUTS)
	_towns.resize(WildsTownEdge.SHADER_RECTS)


## Os furos (x mínimo, z mínimo, x máximo, z máximo) dos chões de cratera postos na cena.
static func of(placed: Array[WildsScar]) -> PackedVector4Array:
	var rects: PackedVector4Array = PackedVector4Array()

	for scar in placed:
		var inner: Rect2 = scar.rect.grow(-CUTOUT_INSET)

		rects.append(Vector4(inner.position.x, inner.position.y, inner.end.x, inner.end.y))

	return rects


## Passa ao shader do chão os furos dos chões de cratera postos na cena.
func show(placed: Array[WildsScar]) -> void:
	var rects: PackedVector4Array = of(placed)

	var bounds: Rect2 = Rect2()

	for rect in rects:
		var begin: Vector2 = Vector2(rect.x, rect.y)
		var area: Rect2 = Rect2(begin, Vector2(rect.z, rect.w) - begin)
		bounds = area if not bounds.has_area() else bounds.merge(area)

	_bounds = Vector4(bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y)
	_cutout_count = rects.size()
	rects.resize(SHADER_CUTOUTS)
	_cutouts = rects
	_publish()


## A pegada das cenas fixas da clareira (null sem ela): lá dentro o chão não fura.
func show_town(clearing: WildsClearing) -> void:
	_towns = WildsTownEdge.shader_rects(clearing)
	_town_count = WildsTownEdge.shader_rect_count(clearing)
	_publish()


## Nada de furo (o mundo gerado saiu da cena).
func clear() -> void:
	_cutout_count = 0
	_town_count = 0
	_publish()


## Na mudança de marcas (não por quadro) e quando um horizonte entra atrasado.
func apply_to(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"cutout_bounds", _bounds)
	material.set_shader_parameter(&"cutout_rects", _cutouts)
	material.set_shader_parameter(&"cutout_count", _cutout_count)
	material.set_shader_parameter(&"town_rects", _towns)
	material.set_shader_parameter(&"town_rect_count", _town_count)


func _publish() -> void:
	apply_to(GROUND_MATERIAL)
	changed.emit()
