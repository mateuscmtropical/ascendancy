class_name WildsForeseenGround
extends RefCounted
## O chão de cratera como a explosão prevista vai deixá-lo (WildsScarDraft), só em números: uma
## thread lê dele a altura e o queimado de cada ponto sem tocar em nó nenhum. As contas são as de
## BlastGround.height_at e burn_at, a partir do canto do quadrado.
## A explosão só reescreve o queimado em volta dela (mask_area); fora dali fica o do chão na cena,
## que o fogo dos chões juntados ainda muda até o estouro: cada pedaço de plantas leva uma cópia de
## como ele está na hora de ser contado (seen_over).

var _heights: PackedFloat32Array
var _mask: PackedByteArray
var _relief: GroundRelief
## Canto do quadrado no mundo (x, z) e a altura (y) do nó do chão.
var _corner: Vector2
var _floor: float
var _samples_per_meter: float
var _samples_per_side: int
## Amostras em que vale _mask; fora delas vale _outside (vazio: _mask em todo lugar).
var _mask_area: Rect2i
var _outside: PackedByteArray = PackedByteArray()
## O chão previsto de que este é uma cópia com outro queimado de fora (null se não é cópia: guardar
## ele mesmo seria um ciclo, e nenhum dos dois sairia da memória).
var _origin: WildsForeseenGround


## heights e mask são o chão cavado e queimado, uma amostra a cada 1 / samples_per_meter metros a
## partir do canto (x, z de corner; o y é o do nó) e relief o relevo fixo por baixo. mask vale em
## mask_area.
func _init(
	heights: PackedFloat32Array,
	mask: PackedByteArray,
	mask_area: Rect2i,
	relief: GroundRelief,
	corner: Vector3,
	samples_per_meter: float
) -> void:
	_heights = heights
	_mask = mask
	_mask_area = mask_area
	_relief = relief
	_corner = Vector2(corner.x, corner.z)
	_floor = corner.y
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


## Quanto o ponto está queimado, 0 a 1 (0 também fora do chão). Dentro de mask_area a explosão só
## sobe o queimado que o fogo já tinha deixado (WildsScarGround.show_blast).
func burn_at(world_point: Vector3) -> float:
	var sample: Vector2i = Vector2i(_sample_position(world_point).round())
	var burn: int
	var drafted: int
	var live: int

	if not Rect2i(0, 0, _samples_per_side, _samples_per_side).has_point(sample):
		return 0.0

	burn = (sample.y * _samples_per_side + sample.x) * BlastGround.MASK_CHANNELS
	burn += BlastGround.BURN_CHANNEL
	drafted = _mask[burn] if _mask_area.has_point(sample) or _outside.is_empty() else 0
	live = _outside[burn] if not _outside.is_empty() else 0

	return maxi(drafted, live) / 255.0


## O mesmo chão previsto, com o queimado de fora de mask_area tirado de live_mask (a máscara do chão
## na cena agora, já copiada: a thread lê dela).
func seen_over(live_mask: PackedByteArray) -> WildsForeseenGround:
	var copy: WildsForeseenGround = WildsForeseenGround.new(
		_heights,
		_mask,
		_mask_area,
		_relief,
		Vector3(_corner.x, _floor, _corner.y),
		_samples_per_meter
	)

	copy._outside = live_mask
	copy._origin = _root()

	return copy


## Os dois são o mesmo chão previsto (um pode ser cópia do outro com o queimado de fora de agora)?
func is_like(other: WildsForeseenGround) -> bool:
	return other != null and other._root() == _root()


## O chão cavado é o mesmo de heights (o chão de agora, para saber se ainda é o previsto)?
func is_dug_as(heights: PackedFloat32Array) -> bool:
	return _heights == heights


func _root() -> WildsForeseenGround:
	return self if _origin == null else _origin


func _sample_position(world_point: Vector3) -> Vector2:
	return (Vector2(world_point.x, world_point.z) - _corner) * _samples_per_meter
