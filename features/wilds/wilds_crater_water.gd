class_name WildsCraterWater
extends RefCounted
## A água dos rios e lagos do mundo gerado (wilds_water.tres, um material para todos os pedaços)
## some dentro das crateras: o fundo delas fica abaixo do nível da água, que boiaria sobre o
## buraco. Círculos (x, z, raio) para o water.gdshader; passando de MAX_CRATERS o mais velho sai.

const WATER_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water.tres")
const MAX_CRATERS: int = 16

static var _circles: PackedVector3Array = PackedVector3Array()


static func add(center: Vector3, radius: float) -> void:
	_circles.append(Vector3(center.x, center.z, radius))

	if _circles.size() > MAX_CRATERS:
		_circles.remove_at(0)

	_show()


## O chão de cratera em area sarou: a água volta onde estavam as crateras dele.
static func remove_inside(area: Rect2) -> void:
	var kept: PackedVector3Array = PackedVector3Array()

	for circle in _circles:
		if not area.has_point(Vector2(circle.x, circle.y)):
			kept.append(circle)

	_circles = kept
	_show()


static func clear() -> void:
	_circles.clear()
	_show()


static func circles() -> PackedVector3Array:
	return _circles


static func _show() -> void:
	var padded: PackedVector3Array = _circles.duplicate()

	padded.resize(MAX_CRATERS)
	WATER_MATERIAL.set_shader_parameter(&"crater_circles", padded)
	WATER_MATERIAL.set_shader_parameter(&"crater_count", _circles.size())
