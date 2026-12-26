class_name BarrowHide
extends AnimatableBody3D
## O tronco da Old Barrow como alvo de pancada: nada nela quebra, mas ela sente (OldBarrow).

signal struck(energy: float)


func _enter_tree() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func take_world_impact(impact: Impact, _context: Node3D) -> void:
	var local: Vector3 = global_transform.affine_inverse() * impact.origin

	# Dentro da caixa do casco (metade da largura, da cernelha e do comprimento).
	if absf(local.x) < 13.0 and local.y < 18.0 and absf(local.z) < 25.0:
		struck.emit(impact.energy)
