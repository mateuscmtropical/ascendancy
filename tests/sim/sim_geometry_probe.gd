class_name SimGeometryProbe
extends RefCounted
## Perguntas à física sobre onde um ator está: enfiado em colisão sólida? há chão embaixo? Só vale
## dentro do passo de física (usa o espaço direto).

## Camada 1 do jogo: o mundo parado (paredes, chão, troncos).
const WORLD_MASK: int = 1
const PROBE_RADIUS: float = 0.25
const FLOOR_RAY_UP: float = 2.0
const FLOOR_RAY_DOWN: float = 8.0

var _sphere: SphereShape3D = SphereShape3D.new()


func _init() -> void:
	_sphere.radius = PROBE_RADIUS


## Nome do corpo parado que cruza a esfera de sondagem a `height` metros do chão do ator; vazio
## se nada cruza.
func embedded_in(space: PhysicsDirectSpaceState3D, position: Vector3, height: float) -> String:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var hits: Array[Dictionary]

	query.shape = _sphere
	query.transform = Transform3D(Basis.IDENTITY, position + Vector3.UP * height)
	query.collision_mask = WORLD_MASK
	hits = space.intersect_shape(query, 4)

	for hit in hits:
		if hit["collider"] is StaticBody3D:
			return str((hit["collider"] as Node).get_path())

	return ""


## Há colisão do mundo logo abaixo do ator?
func has_floor(space: PhysicsDirectSpaceState3D, position: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		position + Vector3.UP * FLOOR_RAY_UP, position + Vector3.DOWN * FLOOR_RAY_DOWN, WORLD_MASK
	)

	return not space.intersect_ray(ray).is_empty()
