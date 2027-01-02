class_name Shelter
extends RefCounted
## Onde não há céu aberto em cima da câmera: um lugar fechado que se declara (GloomZone e
## SunlessZone: fortaleza, castelo, caverna, cripta) ou um teto qualquer (loja, taverna, casa).

const ROOF_HEIGHT: float = 60.0


static func is_enclosed(camera: Camera3D) -> bool:
	var tree: SceneTree = camera.get_tree()

	return (
		tree.get_nodes_in_group(GloomZone.GROUP).any(
			func(zone: GloomZone) -> bool: return zone.holds_camera()
		)
		or tree.get_nodes_in_group(SunlessZone.GROUP).any(
			func(zone: SunlessZone) -> bool: return zone.contains(camera.global_position)
		)
	)


static func has_roof_over(camera: Camera3D) -> bool:
	var spot: Vector3 = camera.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot, spot + Vector3.UP * ROOF_HEIGHT, Destruction.WORLD_LAYER
	)

	return not camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
