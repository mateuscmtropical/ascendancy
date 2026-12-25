class_name WildsObstacles
extends StaticBody3D
## Os troncos, pedras e pináculos em que se esbarra num pedaço do mundo gerado (chunk.obstacles): um
## corpo só, com uma forma por obstáculo e nenhum nó CollisionShape3D. Numa explosão dezenas de
## pedaços ligam e desligam a colisão, e cada um criava e apagava uns cem nós.

const HEIGHT: float = 4.0
const SUNK: float = 0.5

## Dono de forma (CollisionObject3D) de cada item de chunk.obstacles, na mesma ordem.
var _owners: PackedInt32Array = []


static func of(chunk: WildsChunk) -> WildsObstacles:
	var body: WildsObstacles = WildsObstacles.new()

	body.name = "Obstacles"

	for obstacle in chunk.obstacles:
		body.add(chunk, obstacle)

	return body


## obstacle: x e z no pedaço, raio em y.
func add(chunk: WildsChunk, obstacle: Vector3) -> void:
	var shape: CylinderShape3D = CylinderShape3D.new()
	var owner_id: int = create_shape_owner(self)
	var spot: Vector3 = Vector3(obstacle.x, 0.0, obstacle.z)
	var world: Vector3 = chunk.origin() + spot
	var tall: float = chunk.low_obstacles.get(Vector2(obstacle.x, obstacle.z), HEIGHT - SUNK)

	spot.y = chunk.height_at(world.x, world.z) + (tall - SUNK) * 0.5
	shape.radius = obstacle.y
	shape.height = tall + SUNK
	shape_owner_set_transform(owner_id, Transform3D(Basis.IDENTITY, spot))
	shape_owner_add_shape(owner_id, shape)
	_owners.append(owner_id)


func remove(index: int) -> void:
	remove_shape_owner(_owners[index])
	_owners.remove_at(index)
