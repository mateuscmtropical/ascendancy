class_name WildsForeseenGround
extends RefCounted
## O chão de cratera como a explosão prevista vai deixá-lo (WildsScarDraft), só em números: uma
## thread lê dele a altura e o queimado de cada ponto sem tocar em nó nenhum. As contas são as de
## BlastGround.height_at e burn_at, a partir do canto do quadrado.

var _heights: PackedFloat32Array
var _mask: PackedByteArray
var _relief: GroundRelief
## Canto do quadrado no mundo (x, z) e a altura (y) do nó do chão.
var _corner: Vector2
var _floor: float
var _samples_per_meter: float
var _samples_per_side: int


## heights e mask são o chão cavado e queimado, uma amostra a cada 1 / samples_per_meter metros a
## partir de corner; floor é o y do nó e relief o relevo fixo por baixo.
func _init(
	heights: PackedFloat32Array,
	mask: PackedByteArray,
	relief: GroundRelief,
	corner: Vector2,
	floor_height: float,
	samples_per_meter: float
) -> void:
	_heights = heights
	_mask = mask
	_relief = relief
	_corner = corner
	_floor = floor_height
	_samples_per_meter = samples_per_meter
	_samples_per_side = roundi(sqrt(heights.size()))


## Altura do chão (y do mundo) embaixo do ponto.
func height_at(world_point: Vector3) -> float:
	var limit: float = _samples_per_side - 1.001
	var clamped: Vector2 = _sample_position(world_point).clamp(Vector2.ZERO, Vector2(limit, limit))
	var corner: Vector2i = Vector2i(clamped.floor())
	var blend: Vector2 = clamped - Vector2(corner)
	var index: int = corner.y * _samples_per_side + corner.x
	var near: float = lerpf(_heights[index], _heights[index + 1], blend.x)
	var far_index: int = index + _samples_per_side
	var far: float = lerpf(_heights[far_index], _heights[far_index + 1], blend.x)

	return _floor + lerpf(near, far, blend.y) + _relief.height_at(clamped / _samples_per_meter)


## Quanto o ponto está queimado, 0 a 1 (0 também fora do chão).
func burn_at(world_point: Vector3) -> float:
	var sample: Vector2i = Vector2i(_sample_position(world_point).round())
	var index: int = sample.y * _samples_per_side + sample.x

	if not Rect2i(0, 0, _samples_per_side, _samples_per_side).has_point(sample):
		return 0.0

	return _mask[index * BlastGround.MASK_CHANNELS + BlastGround.BURN_CHANNEL] / 255.0


## O chão cavado é o mesmo de heights (o chão de agora, para saber se ainda é o previsto)?
func is_dug_as(heights: PackedFloat32Array) -> bool:
	return _heights == heights


func _sample_position(world_point: Vector3) -> Vector2:
	return (Vector2(world_point.x, world_point.z) - _corner) * _samples_per_meter
