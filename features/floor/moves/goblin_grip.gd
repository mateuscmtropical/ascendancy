class_name GoblinGrip
extends Resource
## Limites da arma no espaço do esqueleto antes da escala do peito. Só na
## montagem das poses. O braço esquerdo é resolvido depois da correção.

@export_range(0.3, 1.0, 0.01) var length: float = 0.76
@export_range(0.05, 0.5, 0.01) var edge: float = 0.18
@export_range(0.15, 0.6, 0.01) var wrist_height: float = 0.32


## Marca só os golpes da arma. A biblioteca do goblin também contém o arco.
func fit(clips: Dictionary) -> Dictionary:
	for clip: StringName in clips:
		clips[clip] = clips[clip].merged({"limits": self})

	return clips


func direction(way: Vector3, height: float) -> Vector3:
	var pitch := clampf((edge - height) / length, -1.0, 1.0)

	if way.y >= pitch:
		return way

	var flat := Vector3(way.x, 0, way.z).normalized()

	if flat.is_zero_approx():
		flat = Vector3.BACK

	return flat * sqrt(1.0 - pitch * pitch) + Vector3.UP * pitch
