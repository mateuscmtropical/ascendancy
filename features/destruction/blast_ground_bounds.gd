class_name BlastGroundBounds
extends RefCounted
## A malha é plana na CPU: o shader soma relevo e estrago. As duas texturas são interpoladas,
## logo a soma dos limites também contém as alturas entre as amostras. Não se varre a imagem.
const USUAL_HALF_HEIGHT: float = 35.0
const ROUNDING_MARGIN: float = 0.01

var damage: Vector2 = Vector2.ZERO
var at_heal: Vector2
var _surface: MeshInstance3D
var _side: float
var _base: Vector2


func include(height: float) -> void:
	damage.x = minf(damage.x, height)
	damage.y = maxf(damage.y, height)


func bind_surface(surface: MeshInstance3D, side: float, relief_span: Vector2) -> void:
	_surface = surface
	_side = side
	_base = relief_span
	_sync()


## Só na thread principal e na hora de apresentar as novas alturas.
func upload(texture: ImageTexture, image: Image) -> void:
	_sync()
	texture.update(image)


func _sync() -> void:
	var low: float = _base.x + minf(-USUAL_HALF_HEIGHT, damage.x - ROUNDING_MARGIN)
	var high: float = _base.y + maxf(USUAL_HALF_HEIGHT, damage.y + ROUNDING_MARGIN)
	var box: AABB = AABB(
		Vector3(-_side / 2.0, low, -_side / 2.0), Vector3(_side, high - low, _side)
	)

	if _surface.custom_aabb != box:
		_surface.custom_aabb = box
